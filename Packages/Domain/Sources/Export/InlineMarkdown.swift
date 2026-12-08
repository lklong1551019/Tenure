import Foundation

/// Story text as the apps show it: inline Markdown (**bold**, *italic*, `code`,
/// [links](https://...)), whitespace and line breaks kept. The HTML tags people type by habit
/// (<b>, <i>, <code>, <br>) are read as their Markdown twins; any other tag stays text.
///
/// The web's `parseInline` (web/src/domain/inlineMarkdown.ts) follows the same rules, and the
/// HTML export relies on both reading a story the same way. A link keeps its target as typed:
/// whoever shows it decides whether it may open.
public enum InlineMarkdown {
    public indirect enum Node: Equatable, Sendable {
        case text(String)
        case strong([Node])
        case emphasis([Node])
        case code(String)
        case link(target: String, children: [Node])
    }

    private static let twins: [(pattern: String, markdown: String)] = [
        ("</?(b|strong)>", "**"),
        ("</?(i|em)>", "*"),
        ("</?code>", "`"),
        ("<br\\s*/?>", "\n"),
    ]

    public static func parse(_ source: String) -> [Node] {
        let text = twins.reduce(source) { text, twin in
            text.replacingOccurrences(
                of: twin.pattern,
                with: twin.markdown,
                options: [.regularExpression, .caseInsensitive]
            )
        }
        return parse(Array(text.unicodeScalars)[...])
    }

    private static func parse(_ text: ArraySlice<Unicode.Scalar>) -> [Node] {
        let text = Array(text)
        var nodes: [Node] = []
        var plain = String.UnicodeScalarView()
        func flush() {
            if !plain.isEmpty { nodes.append(.text(String(plain))) }
            plain = String.UnicodeScalarView()
        }
        var index = 0
        while index < text.count {
            let char = text[index]

            // A backslash escapes the punctuation Markdown would read.
            if char == "\\", index + 1 < text.count, "\\`*_[]()".unicodeScalars.contains(text[index + 1]) {
                plain.append(text[index + 1])
                index += 2
                continue
            }
            if char == "`", let end = text[(index + 1)...].firstIndex(of: "`"), end > index + 1 {
                flush()
                nodes.append(.code(String(String.UnicodeScalarView(text[(index + 1)..<end]))))
                index = end + 1
                continue
            }
            if char == "[", let link = link(in: text, at: index) {
                flush()
                nodes.append(.link(target: link.target, children: parse(text[link.label])))
                index = link.end
                continue
            }
            if char == "*" || char == "_" {
                let double = index + 1 < text.count && text[index + 1] == char
                let length = double ? 2 : 1
                let end = closing(text, from: index + length, marker: char, length: length)
                if end != -1 {
                    flush()
                    let children = parse(text[(index + length)..<end])
                    nodes.append(double ? .strong(children) : .emphasis(children))
                    index = end + length
                    continue
                }
            }
            plain.append(char)
            index += 1
        }
        flush()
        return nodes
    }

    /// `[label](target)` at `start`: a label of anything but `]`, a target of anything but `)`
    /// and whitespace.
    private static func link(
        in text: [Unicode.Scalar],
        at start: Int
    ) -> (label: Range<Int>, target: String, end: Int)? {
        var index = start + 1
        while index < text.count, text[index] != "]" { index += 1 }
        let label = (start + 1)..<index
        guard !label.isEmpty, index + 1 < text.count, text[index + 1] == "(" else { return nil }
        let targetStart = index + 2
        index = targetStart
        while index < text.count, text[index] != ")", !ExportText.isSpace(text[index]) { index += 1 }
        guard index > targetStart, index < text.count, text[index] == ")" else { return nil }
        return (label, String(String.UnicodeScalarView(text[targetStart..<index])), index + 1)
    }

    /// Where a run of `length` `marker`s closes a span opened just before `from`; -1 when it
    /// never does.
    private static func closing(_ text: [Unicode.Scalar], from: Int, marker: Unicode.Scalar, length: Int) -> Int {
        // An opening marker must touch its text: "a * b" is not emphasis.
        if from >= text.count || ExportText.isSpace(text[from]) { return -1 }
        var index = from + 1
        while index <= text.count - length {
            let before = text[index - 1]
            if text[index..<(index + length)].allSatisfy({ $0 == marker }), !ExportText.isSpace(before) {
                let next = index + 1 < text.count ? text[index + 1] : nil
                // A marker inside a run such as `**` does not end a single `*` span, and a `_`
                // inside a word is a letter.
                if length == 1 && (next == marker || before == marker) {
                    index += 2
                    continue
                }
                if marker == "_" && length == 1, let next, isWordCharacter(next) {
                    index += 1
                    continue
                }
                return index
            }
            index += 1
        }
        return -1
    }

    /// JavaScript's `\w`: ASCII letters, digits, and `_`.
    private static func isWordCharacter(_ scalar: Unicode.Scalar) -> Bool {
        scalar.isASCII && (scalar.properties.isAlphabetic || ("0"..."9").contains(scalar) || scalar == "_")
    }
}
