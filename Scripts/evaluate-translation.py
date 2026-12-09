"""Run one local English translation baseline per process. See CONTRIBUTING.md."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import resource
import sys
import time
import soundfile

import numpy as np
import onnxruntime as ort
import sentencepiece as spm

ROOT = Path(__file__).resolve().parents[1]
EXAMPLES = [
    "မင်္ဂလာပါ။ နေကောင်းလား။",
    "မနက်ဖြန် မနက်ကိုးနာရီမှာ တွေ့ကြမယ်။",
    "ဒီနေ့ ရုံးမသွားဘူး။",
    "ဒီစာအုပ်က ကျပ်နှစ်သောင်းခွဲပါ။",
    "ရန်ကုန်ကနေ မန္တလေးကို သွားချင်ပါတယ်။",
    "ကိုအောင်ကို ဖုန်းဆက်ပေးပါလား။",
    "Zoom meeting ကို Friday မှာ လုပ်မယ်။",
    "ဒီဇင်ဘာလ ဆယ်ရက်နေ့မှာ ပြန်လာမယ်။",
    "ထမင်းစားပြီးပြီလား",
    "မနက်ဖြန်မနက်ကိုးနာရီမှာတွေ့ကြမယ်",
]


def checked(path, expected):
    with path.open("rb") as f:
        if hashlib.file_digest(f, "sha256").hexdigest() != expected:
            raise ValueError(f"Unexpected file: {path}")
    return str(path)


def session(path):
    options = ort.SessionOptions()
    options.intra_op_num_threads = 2
    return ort.InferenceSession(str(path), options, providers=["CPUExecutionProvider"])


def actual_transcript():
    # Same mono 16 kHz clip and bundled ASR graph used by SpeechTests.
    audio, rate = soundfile.read(ROOT / "Tests/example.mp3", dtype="float32")
    assert rate == 16000 and audio.ndim == 1
    vocab = {v: k for k, v in json.loads((ROOT / "Resources/vocab.json").read_text()).items()}
    frames = session(ROOT / "Resources/freococo.onnx").run(["ids"], {"audio": audio[None]})[0].flatten()
    return "".join(vocab[t] for i, t in enumerate(frames) if t and (not i or t != frames[i-1]))


def freococo(root):
    import torch
    from safetensors.torch import load_file
    torch.set_num_threads(2)
    # Import only these two reviewed upstream modules, never a remote repository's __init__.
    for name, digest in [
        ("configuration_myanmartranslator", "24b0f653c1b37769d442a0e3758c7e062f15f287fdfd60f79efb3abab8cfaa75"),
        ("modeling_myanmartranslator", "9ba9de046ffba5b3df3ca79e34c4f9e1839e000783d2b8a706ff17d2a13cf294"),
    ]:
        spec = importlib.util.spec_from_file_location("reference." + name, checked(root / (name + ".py"), digest))
        module = importlib.util.module_from_spec(spec)
        sys.modules[spec.name] = module
        spec.loader.exec_module(module)
    weights = load_file(checked(root / "model.safetensors", "b5792cccff854efe02b92ee77817de84786ddcadb022a26bdfe9ee6c594a2349"))
    config = module.MyanmarTranslatorConfig(d_model=768, n_heads=12, enc_layers=8, dec_layers=8, ffn_dim=2816)
    model = module.MyanmarTranslatorForConditionalGeneration(config)
    weights["lm_head.weight"] = weights["embed_tokens.weight"]
    model.load_state_dict(weights)
    model.sp = spm.SentencePieceProcessor(model_file=checked(root / "tokenizer.model",
        "abb0486c9edaaf32ee5b10074db0077263407d1fe4006c74ad2c6261285b6403"))
    return lambda text: model.translate(text, direction="my2en", num_beams=1)


def small100(root):
    # Use the original SentencePiece model and vocabulary, shared byte-for-byte with alirezamsh/small100.
    tokenizer = spm.SentencePieceProcessor(model_file=checked(root / "sentencepiece.bpe.model",
        "d8f7c76ed2a5e0822be39f0a4f95a55eb19c78f4593ce609e2edbc2aea4d380a"))
    vocab = json.loads(Path(checked(root / "vocab.json", "b6e77e474aeea8f441363aca7614317c06381f3eacfe10fb9856d5081d1074cc")).read_text())
    pieces = {v: k for k, v in vocab.items()}
    encoder = session(checked(root / "encoder_model.onnx", "a130f553106646e56c1908094074f354353c45d86b3e8d222b037784035e6dcd"))
    decoder = session(checked(root / "decoder_model_merged.onnx", "f966ce4f1f484c2307dc007ef0beadc3a1651220c1ff9b33ea8dddbce468a4b0"))
    names = [v.name for v in decoder.get_outputs()]

    def translate(text):
        ids = [128022] + [vocab.get(p, 3) for p in tokenizer.encode_as_pieces(text)] + [2]
        mask = np.ones((1, len(ids)), np.int64)
        hidden = encoder.run(None, {"input_ids": np.array([ids], np.int64), "attention_mask": mask})[0]
        feeds = {"encoder_hidden_states": hidden, "encoder_attention_mask": mask}
        for v in decoder.get_inputs():
            if v.name.startswith("past_key_values."):
                feeds[v.name] = np.empty((1, 16, 0, 64), np.float32)
        result = []
        token = 2
        for i in range(192):
            feeds["input_ids"] = np.array([[token]], np.int64)
            feeds["use_cache_branch"] = np.array([i > 0])
            outputs = dict(zip(names, decoder.run(None, feeds)))
            token = int(outputs["logits"][0, -1].argmax())
            if token == 2:
                return "".join(result).replace("▁", " ").strip()
            result.append(pieces.get(token, "�"))
            for name, value in outputs.items():
                if name.startswith("present.") and (not i or ".decoder." in name):
                    feeds[name.replace("present.", "past_key_values.")] = value
        raise ValueError("Decoder did not finish")
    return translate


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", choices=["freococo", "small100"])
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    examples = EXAMPLES + [actual_transcript()]
    start = time.perf_counter()
    translate = (freococo if args.engine == "freococo" else small100)(args.directory)
    print(f"Setup including verification: {time.perf_counter()-start:.2f}s", file=sys.stderr)
    for text in examples:
        start = time.perf_counter()
        result = translate(text)
        print(json.dumps(dict(source=text, english=result, seconds=round(time.perf_counter()-start, 3)),
                         ensure_ascii=False), flush=True)
    print("Peak RSS (bytes on macOS):", resource.getrusage(resource.RUSAGE_SELF).ru_maxrss, file=sys.stderr)
