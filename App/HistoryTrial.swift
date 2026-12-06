#if DEBUG && MSPEECH_HISTORY_TRIAL
import Foundation

enum HistoryTrial {
    // Keep these IDs stable. A follow-up build can remove exactly this set.
    static func sampleID(_ index: Int) -> UUID {
        UUID(uuidString: String(format: "CCB733A6-6988-4574-B982-%012X", index))!
    }

    static func install(in store: TranscriptStore, alongside existing: [SavedTranscript],
                        now: Date = Date(), calendar: Calendar = .current) throws -> [SavedTranscript] {
        let marker = store.file.deletingLastPathComponent().appendingPathComponent("history-trial-v1.installed")
        if FileManager.default.fileExists(atPath: marker.path) { return existing }

        // Keep the user's latest dictation first, even if they last used the app weeks ago.
        let anchor = calendar.startOfDay(for: min(now, existing.first?.created ?? now))
        let existingIDs = Set(existing.map(\.id))
        var combined = existing
        var index = 0
        for daysAgo in 1...30 {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: anchor)!
            let count = daysAgo == 7 ? 68 : 8
            for slot in 0..<count {
                let id = sampleID(index)
                defer { index += 1 }
                guard !existingIDs.contains(id) else { continue }
                let minute = 8 * 60 + (slot * 12 * 60 / count) + (index * 7 % 9)
                let date = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day)!
                combined.append(SavedTranscript(id: id, created: date, text: phrase(index)))
            }
        }
        combined.sort { $0.created > $1.created }
        try store.save(combined)
        // Write after the atomic save. Stable IDs also cover interruption between writes.
        try Data().write(to: marker, options: .atomic)
        return combined
    }

    private static let times = [
        "မနက်ဖြန်မနက်", "နေ့လယ်ကျရင်", "အလုပ်ဆင်းရင်", "စနေနေ့ကျရင်",
        "ညနေငါးနာရီလောက်မှာ", "အစည်းအဝေးပြီးရင်", "ထမင်းစားပြီးရင်", "လာမယ့်အပတ်ထဲမှာ"
    ]
    private static let errands = [
        "စာတိုက်မှာ ပါဆယ်သွားယူမယ်။", "ဈေးမှာ အသီးအရွက်သွားဝယ်မယ်။", "အမေ့ဆီ ဖုန်းဆက်လိုက်မယ်။",
        "စာအုပ်ဆိုင်မှာ မှာထားတဲ့စာအုပ် သွားယူမယ်။", "ဘူတာရုံမှာ သူငယ်ချင်းကို သွားကြိုမယ်။",
        "လက်ဖက်ရည်ဆိုင်မှာ အတူတူထိုင်ကြမယ်။", "စာကြည့်တိုက်မှာ စာအုပ်သွားအပ်မယ်။",
        "မုန့်ဆိုင်မှာ မွေးနေ့ကိတ် သွားမှာမယ်။", "ပန်းခြံထဲမှာ လမ်းလျှောက်မယ်။"
    ]
    private static let notes = [
        "အဆင်ပြေရင် စောစောလာခဲ့ပါ။", "အချိန်ပြောင်းရင် ကြိုပြောပေးပါ။",
        "အဲဒီနေ့အတွက် တခြားအလုပ်တွေ ရှိသေးလို့ ပြီးတာနဲ့ အိမ်ကို တန်းပြန်မယ်။",
        "မိုးရွာနေရင်တော့ အပြင်မထွက်ခင် ဖုန်းအရင်ဆက်လိုက်မယ်။ ဖုန်းသံကြားအောင် ဖွင့်ထားပေးပါ။"
    ]

    private static func phrase(_ index: Int) -> String {
        if index == 81 { return "အပြာရောင်ထီးကို ဘူတာရုံက လက်မှတ်ကောင်တာမှာ မေ့ခဲ့တယ်။" }
        let errand = errands[index % errands.count]
        let time = times[(index / errands.count) % times.count]
        if index.isMultiple(of: 11) { return errand }
        let sentence = time + " " + errand
        if index.isMultiple(of: 4) { return sentence }
        return sentence + " " + notes[(index / (errands.count * times.count) + index) % notes.count]
    }
}
#endif
