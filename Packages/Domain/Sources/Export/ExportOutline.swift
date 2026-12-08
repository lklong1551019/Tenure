import Foundation

/// What an export, Markdown or HTML, includes besides each task's name, kind, and date.
public struct MarkdownOptions: Sendable, Hashable {
    /// Problem, why, solution, impact, difficulties.
    public var story: Bool
    public var metrics: Bool
    public var linksAndTags: Bool

    public init(story: Bool = true, metrics: Bool = true, linksAndTags: Bool = true) {
        self.story = story
        self.metrics = metrics
        self.linksAndTags = linksAndTags
    }
}

/// What an export holds before it is written as Markdown or HTML: boards, each board's months,
/// each month's tasks. Boards come newest first, as in the sidebar; tasks oldest first, so
/// they read as a story. A task sits in the month it starts.
struct ExportOutline {
    enum Scope: Equatable {
        /// One board: its name is the title, and there is no board heading.
        case board
        /// Tasks dated in one year: dates inside it leave the year out.
        case year(Int)
        case all
    }

    struct Section {
        let board: Board
        let months: [Month]

        var count: Int { months.reduce(0) { $0 + $1.entries.count } }
    }

    struct Month {
        let month: YearMonth
        let entries: [Entry]
    }

    let title: String
    let scope: Scope
    let sections: [Section]
    let options: MarkdownOptions
    let exportedOn: DayDate

    var entries: [Entry] { sections.flatMap { $0.months.flatMap(\.entries) } }

    /// The year dates are written in, if the export is one year.
    var year: Int? {
        if case .year(let year) = scope { return year }
        return nil
    }

    static func board(
        _ board: Board,
        entries: [Entry],
        options: MarkdownOptions,
        exportedOn: DayDate
    ) -> ExportOutline {
        let tasks = entries.filter { $0.boardId == board.id && !$0.isDeleted }
        return ExportOutline(
            title: board.name,
            scope: .board,
            sections: [Section(board: board, months: months(of: tasks))],
            options: options,
            exportedOn: exportedOn
        )
    }

    static func year(
        _ year: Int,
        groups: [(board: Board, entries: [Entry])],
        options: MarkdownOptions,
        exportedOn: DayDate
    ) -> ExportOutline {
        ExportOutline(
            title: String(year),
            scope: .year(year),
            sections: groups.map { Section(board: $0.board, months: months(of: $0.entries)) },
            options: options,
            exportedOn: exportedOn
        )
    }

    static func all(
        boards: [Board],
        entries: [Entry],
        options: MarkdownOptions,
        exportedOn: DayDate
    ) -> ExportOutline {
        let sections = boards.filter { !$0.isDeleted }.sorted(by: Board.timelineOrder).map { board in
            Section(board: board, months: months(of: entries.filter { $0.boardId == board.id && !$0.isDeleted }))
        }
        return ExportOutline(title: "Tenure", scope: .all, sections: sections, options: options, exportedOn: exportedOn)
    }

    static func months(of entries: [Entry]) -> [Month] {
        var months: [Month] = []
        for entry in chronological(entries) {
            let month = YearMonth(year: entry.date.year, month: entry.date.month)
            if let last = months.last, last.month == month {
                months[months.count - 1] = Month(month: month, entries: last.entries + [entry])
            } else {
                months.append(Month(month: month, entries: [entry]))
            }
        }
        return months
    }

    static func chronological(_ entries: [Entry]) -> [Entry] {
        entries.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date < rhs.date }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }
}

/// Words and rules both exports share, so Markdown and HTML say the same thing.
enum ExportText {
    static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    static let monthNames = [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December",
    ]

    /// "12 Mar 2026".
    static func format(_ day: DayDate) -> String {
        "\(day.day) \(months[day.month - 1]) \(day.year)"
    }

    /// "Mar 2026".
    static func format(_ month: YearMonth) -> String {
        "\(months[month.month - 1]) \(month.year)"
    }

    /// "March 2026", for a month heading.
    static func title(_ month: YearMonth) -> String {
        "\(monthNames[month.month - 1]) \(month.year)"
    }

    /// "6 Jan 2026", "13 - 18 Nov 2026", "25 Nov - 2 Dec 2026", "28 Dec 2025 - 3 Jan 2026".
    /// Inside `year`, a span that stays in it leaves the year out: "13 - 18 Nov".
    static func period(_ entry: Entry, year: Int?) -> String {
        let start = entry.date
        let end = entry.endDate.flatMap { $0 == start ? nil : $0 } ?? start
        let suffix = start.year == year && end.year == year ? "" : " \(end.year)"
        if start == end {
            return "\(start.day) \(months[start.month - 1])\(suffix)"
        }
        if start.year != end.year {
            return "\(format(start)) - \(format(end))"
        }
        if start.month == end.month {
            return "\(start.day) - \(end.day) \(months[end.month - 1])\(suffix)"
        }
        return "\(start.day) \(months[start.month - 1]) - \(end.day) \(months[end.month - 1])\(suffix)"
    }

    /// Whether a task is written out in full: it has a story or metrics the options include.
    /// Any other task is one line.
    static func isWrittenUp(_ entry: Entry, _ options: MarkdownOptions) -> Bool {
        (options.story && !entry.story.isEmpty) || (options.metrics && !entry.metrics.isEmpty)
    }

    static func hasStory(_ entry: Entry, _ options: MarkdownOptions) -> Bool {
        options.story && !entry.story.isEmpty
    }

    /// Kinds in the order of `EntryType.known`, then any other kind by its raw value.
    static func kinds(of entries: [Entry]) -> [(type: EntryType, count: Int)] {
        var counts: [EntryType: Int] = [:]
        for entry in entries { counts[entry.type, default: 0] += 1 }
        let known = EntryType.known.filter { counts[$0] != nil }
        let others = counts.keys.filter { !EntryType.known.contains($0) }.sorted { $0.rawValue < $1.rawValue }
        return (known + others).map { ($0, counts[$0] ?? 0) }
    }

    /// "58 Dev · 2 Bug fix · 8 with a story"; nil when there are no tasks.
    static func kindLine(_ entries: [Entry], _ options: MarkdownOptions) -> String? {
        guard !entries.isEmpty else { return nil }
        var parts = kinds(of: entries).map { "\($0.count) \($0.type.title)" }
        let stories = entries.filter { hasStory($0, options) }.count
        if stories > 0 { parts.append("\(stories) with a story") }
        return parts.joined(separator: " · ")
    }

    /// A task's link: the text, the address it may open, and its ticket key.
    struct Link {
        let text: String
        /// Set only for a plain http or https address.
        let href: String?
        /// "ZPLA-6280" when the address ends in one.
        let key: String?
    }

    static func link(_ entry: Entry) -> Link? {
        let text = (entry.link ?? "").trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        let href = text.contains("://") ? self.href(text) : nil
        return Link(text: text, href: href, key: href.flatMap(ticketKey))
    }

    /// `text` when it is an http or https address with a host, no user name, and nothing that
    /// could end an attribute or a Markdown link: whitespace, control characters, quotes, `<>`.
    /// The text itself, never a normalized form, so the web writes the same file.
    static func href(_ text: String) -> String? {
        let lower = text.lowercased()
        guard let scheme = ["http://", "https://"].first(where: lower.hasPrefix) else { return nil }
        let unsafe = text.unicodeScalars.contains { scalar in
            isSpace(scalar) || scalar.value < 0x20 || scalar.value == 0x7F || "\"'<>`".unicodeScalars.contains(scalar)
        }
        guard !unsafe else { return nil }
        let rest = text.dropFirst(scheme.count)
        let authority = rest.prefix { !"/?#".contains($0) }
        guard !authority.isEmpty, !authority.contains("@") else { return nil }
        return text
    }

    /// The last path segment when it reads like a ticket: capitals, a hyphen, digits ("T-1",
    /// "ZPLA-6280"). Query and fragment are ignored.
    static func ticketKey(_ href: String) -> String? {
        guard let range = href.range(of: "://") else { return nil }
        let rest = href[range.upperBound...].prefix { !"?#".contains($0) }
        let segments = rest.split(separator: "/", omittingEmptySubsequences: true).dropFirst()
        guard let last = segments.last else { return nil }
        let parts = last.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, let first = parts[0].first, isUpper(first),
            parts[0].allSatisfy({ isUpper($0) || isDigit($0) || $0 == "_" }),
            !parts[1].isEmpty, parts[1].allSatisfy(isDigit)
        else { return nil }
        return String(last)
    }

    /// JavaScript's `\s`, so both platforms split and test text the same way.
    static func isSpace(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x09...0x0D, 0x20, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF:
            true
        default:
            false
        }
    }

    private static func isUpper(_ character: Character) -> Bool {
        character.isASCII && character.isUppercase
    }

    private static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    /// One line of text: newlines would break a heading or a list.
    static func inline(_ text: String) -> String {
        text.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }
}
