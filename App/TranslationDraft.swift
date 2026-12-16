import Foundation

/// Read Aloud limits count Burmese spelling units and UTF-8 bytes.
enum TranslationDraft {
    /// Burmese spelling units for limits and model boundaries only. The editor
    /// still needs its own cursor offsets and the exact, unmodified source.
    struct Units: Sequence, IteratorProtocol {
        private var rest: Substring

        init(_ text: Substring) { rest = text }

        private func isBase(_ value: UInt32) -> Bool {
            (0x1000...0x102A).contains(value) || value == 0x103F
        }

        mutating func next() -> Substring? {
            guard let first = rest.first else { return nil }
            let start = rest.startIndex
            var end = rest.index(after: start)
            if isBase(first.unicodeScalars.first!.value) {
                var previous = first
                while end < rest.endIndex {
                    let next = rest[end]
                    let value = next.unicodeScalars.first!.value
                    if isBase(value) {
                        // A virama joins the next base. A killed final belongs
                        // to the preceding base, but kinzi starts the next stack.
                        let marks = next.unicodeScalars.dropFirst().drop(while: { $0.value == 0x1037 })
                        let final = marks.first?.value == 0x103A && marks.dropFirst().first?.value != 0x1039
                        guard final || previous.unicodeScalars.last?.value == 0x1039 else { break }
                    } else if !(0x102B...0x103E).contains(value) {
                        break
                    }
                    previous = next
                    end = rest.index(after: end)
                }
            }
            let unit = rest[start..<end]
            rest = rest[end...]
            return unit
        }
    }

    /// Return the same bounded count for preview and validation. Never slice a stack.
    static func writtenCount(_ text: String) -> Int? {
        guard text.utf8.count <= 32 * 1024 else { return nil }
        var count = 0
        for _ in Units(text[...]) {
            count += 1
            if count > 2_000 { return nil }
        }
        return count
    }

    static func oversized(_ text: String) -> Bool { writtenCount(text) == nil }
}

extension TranslationDraft {
    /// Prefer sentence/word boundaries. Never split a stacked Burmese spelling unit.
    static func sections(_ text: String, limit: Int) throws -> [String] {
        var result: [String] = []
        for line in text.split(whereSeparator: \.isNewline) {
            var rest = line
            while !rest.isEmpty {
                var end = rest.startIndex
                var preferred: String.Index?
                var bytes = 0
                for (index, unit) in Units(rest).enumerated() {
                    bytes += unit.utf8.count
                    if index == limit || bytes > 32 * 1024 { break }
                    end = unit.endIndex
                    if index >= limit / 2, let last = unit.last, last.isWhitespace || "။၊.!?".contains(last) {
                        preferred = end
                    }
                }
                guard end > rest.startIndex else { throw CocoaError(.fileReadTooLarge) }
                if end < rest.endIndex, let preferred { end = preferred }
                let part = rest[..<end].trimmingCharacters(in: .whitespacesAndNewlines)
                if !part.isEmpty { result.append(part) }
                rest = rest[end...]
            }
        }
        return result
    }
}
