import Foundation

/// Offline spellings of borrowed terms. A match always offers a choice.
enum EnglishMix {
    private struct Alias {
        let burmese: String
        let english: String

        func matches(_ input: Substring) -> Bool {
            guard input.starts(with: burmese) else { return false }
            guard let next = input.dropFirst(burmese.count).first else { return true }
            // Swift can treat a Burmese tone mark or final consonant as a separate Character.
            // Leave the whole syllable alone if a match would strand its ending.
            let scalars = next.unicodeScalars
            if let first = scalars.first, CharacterSet.nonBaseCharacters.contains(first) { return false }
            let second = scalars.dropFirst().first?.value
            return second != 0x103A && second != 0x1039
        }
    }

    private static let byInitial: [Character: [Alias]] = {
        let terms: [(String, [String])] = [
            ("Zoom meeting", ["ဇူးမ်မီတင်", "ဇူးမ်မီးတင်း", "ဇူးမ်မီတင်း", "ဇုမ်းမီတင်",
                              "ဇူးမီတင်", "ဇူးမီးတင်း", "ဇွတ်မေးတိုင်", "ဇင်မီးတိန်"]),
            ("Facebook", ["ဖေ့စ်ဘွတ်ခ်", "ဖေ့စ်ဘွတ်", "ဖေ့စ်ဘုတ်", "ဖေ့ဘုတ်", "ဖေ့ဘွတ်", "ဖေ့စဘွတ်", "ဖေ့စဘုတ်"]),
            ("Messenger", ["မက်ဆင်ဂျာ", "မက်စင်ဂျာ"]),
            ("YouTube", ["ယူကျုဘ်", "ယူကျု့ဘ်", "ယူကျု"]),
            ("Google", ["ဂူဂဲလ်", "ဂူးဂဲလ်", "ဂူဂယ်", "ဂူးဂဲ", "ဂူဂဲ"]),
            ("Gmail", ["ဂျီမေးလ်", "ဂျီမေးလ"]),
            ("Telegram", ["တယ်လီဂရမ်", "တယ်လီဂရမ်း"]),
            ("Instagram", ["အင်စတာဂရမ်", "အင်စတာဂရမ်း"]),
            ("Viber", ["ဗိုက်ဘာ"]),
            ("Wi-Fi", ["ဝိုင်ဖိုင်"]),
            ("Bluetooth", ["ဘလူးတုသ်", "ဘလူးတုစ်", "ဘလူးတု"]),
            ("email", ["အီးမေးလ်", "အီးမေးလ", "အီးမေး"]),
            ("computer", ["ကွန်ပျူတာ"]),
            ("iPhone", ["အိုင်ဖုန်း"]),
            ("internet", ["အင်တာနက်"]),
            ("keyboard", ["ကီးဘုတ်"]),
            ("offline", ["အော့ဖ်လိုင်း", "အော့ဖလိုင်း"]),
            ("video", ["ဗီဒီယို"]),
            ("software", ["ဆော့ဖ်ဝဲ", "ဆော့ဖ်ဝဲလ်", "ဆော့ဝဲ"]),
            ("website", ["ဝက်ဘ်ဆိုက်", "ဝက်ဘ်ဆိုဒ်", "ဝက်ဆိုက်"]),
            ("microphone", ["မိုက်ခရိုဖုန်း"]),
            ("download", ["ဒေါင်းလုဒ်", "ဒေါင်းလုပ်"]),
            ("update", ["အပ်ဒိတ်", "အပ်ဒေ့တ်"])
        ]
        let aliases = terms.flatMap { english, forms in forms.map { Alias(burmese: $0, english: english) } }
        return Dictionary(grouping: aliases, by: { $0.burmese.first! })
            .mapValues { $0.sorted { $0.burmese.count > $1.burmese.count } }
    }()

    static func suggestion(for text: String) -> String? {
        var rest = text[...]
        var result = ""
        var found = false
        while let first = rest.first {
            guard let alias = byInitial[first]?.first(where: { $0.matches(rest) }) else {
                result.append(first)
                rest = rest.dropFirst()
                continue
            }
            if needsSpace(result.last) { result.append(" ") }
            result += alias.english
            rest = rest.dropFirst(alias.burmese.count)
            if needsSpace(rest.first) { result.append(" ") }
            found = true
        }
        return found ? result : nil
    }

    private static func needsSpace(_ character: Character?) -> Bool {
        guard let character else { return false }
        return !character.isWhitespace && !character.isPunctuation && !character.isSymbol
    }
}
