import Foundation

/// Plain Markdown for a CV or a review: one board, one year, or one task. Boards come newest
/// first, as in the sidebar; within a board, tasks are grouped by the month they start, oldest
/// first, so they read as a story. A task with a story or metrics is written out under its own
/// heading and ends with a rule; any other task is one list line. Dates use English month
/// names, whatever the Mac's language, so the file is the same everywhere.
public enum MarkdownExport {
    /// `# Board`, then each month as `##`, its written-up tasks as `###`.
    public static func board(
        _ board: Board,
        entries: [Entry],
        options: MarkdownOptions = MarkdownOptions(),
        exportedOn: DayDate
    ) -> String {
        write(ExportOutline.board(board, entries: entries, options: options, exportedOn: exportedOn))
    }

    /// `# Year`, then each board with tasks dated in that year as `##`, its months as `###`,
    /// its written-up tasks as `####`. A task counts when any day from its date to its end date
    /// falls in the year. `boardId` limits it to one board.
    public static func year(
        _ year: Int,
        boards: [Board],
        entries: [Entry],
        boardId: UUID? = nil,
        options: MarkdownOptions = MarkdownOptions(),
        exportedOn: DayDate
    ) -> String {
        let groups = yearGroups(year, boards: boards, entries: entries, boardId: boardId)
        return write(ExportOutline.year(year, groups: groups, options: options, exportedOn: exportedOn))
    }

    /// Every board, newest first, as `##` under `# Tenure`, its months as `###`.
    public static func all(
        boards: [Board],
        entries: [Entry],
        options: MarkdownOptions = MarkdownOptions(),
        exportedOn: DayDate
    ) -> String {
        write(ExportOutline.all(boards: boards, entries: entries, options: options, exportedOn: exportedOn))
    }

    /// One task as `#`, its story parts as `##`, for the clipboard.
    public static func entry(_ entry: Entry, options: MarkdownOptions = MarkdownOptions()) -> String {
        entryBlocks(entry, level: 1, year: nil, options: options).joined(separator: "\n\n") + "\n"
    }

    /// Tasks that `year(_:...)` would export, per board; boards with none are left out.
    public static func yearGroups(
        _ year: Int,
        boards: [Board],
        entries: [Entry],
        boardId: UUID? = nil
    ) -> [(board: Board, entries: [Entry])] {
        boards
            .filter { !$0.isDeleted && (boardId == nil || $0.id == boardId) }
            .sorted(by: Board.timelineOrder)
            .compactMap { board in
                let tasks = entries.filter { $0.boardId == board.id && !$0.isDeleted && $0.touches(year) }
                return tasks.isEmpty ? nil : (board, ExportOutline.chronological(tasks))
            }
    }

    /// Years with at least one task, newest first.
    public static func years(of entries: [Entry]) -> [Int] {
        let years = entries.filter { !$0.isDeleted }.flatMap(\.years)
        return Set(years).sorted(by: >)
    }

    /// "Zalo", "Tenure 2026": a file name, without the extension, safe on any file system.
    public static func fileName(_ title: String) -> String {
        let unsafe = CharacterSet(charactersIn: "/\\:?*\"<>|").union(.newlines).union(.controlCharacters)
        let cleaned = title.unicodeScalars.map { unsafe.contains($0) ? "-" : String($0) }.joined()
            .trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? "Tenure" : cleaned
    }

    // MARK: Pieces

    /// Blocks of Markdown, joined by blank lines; list lines in a row stay one list.
    private static func write(_ outline: ExportOutline) -> String {
        let options = outline.options
        let entries = outline.entries
        var blocks = ["# \(inline(outline.title))"]
        let exported = "Exported from Tenure on \(ExportText.format(outline.exportedOn))"
        if outline.scope == .board, let section = outline.sections.first {
            blocks.append("\(section.board.period(ExportText.format)) · \(section.count.counted("task"))")
            blocks.append(exported)
        } else {
            blocks.append(
                "\(exported) · \(entries.count.counted("task")) · \(outline.sections.count.counted("board"))"
            )
        }
        if let kinds = ExportText.kindLine(entries, options) {
            blocks.append(kinds)
        }
        let monthLevel = outline.scope == .board ? 2 : 3
        for section in outline.sections {
            if outline.scope != .board {
                let year = outline.year.map { " in \($0)" } ?? ""
                blocks.append("## \(inline(section.board.name))")
                blocks.append("\(section.board.period(ExportText.format)) · \(section.count.counted("task"))\(year)")
            }
            for month in section.months {
                blocks.append("\(String(repeating: "#", count: monthLevel)) \(ExportText.title(month.month))")
                var list: [String] = []
                for entry in month.entries {
                    guard ExportText.isWrittenUp(entry, options) else {
                        list.append(listLine(entry, year: outline.year, options: options))
                        continue
                    }
                    if !list.isEmpty {
                        blocks.append(list.joined(separator: "\n"))
                        list = []
                    }
                    blocks += entryBlocks(entry, level: monthLevel + 1, year: outline.year, options: options)
                    blocks.append("---")
                }
                if !list.isEmpty {
                    blocks.append(list.joined(separator: "\n"))
                }
            }
        }
        return blocks.joined(separator: "\n\n") + "\n"
    }

    /// `- **Name** · Dev · 6 Jan · [ZPLA-4926](https://...)`
    private static func listLine(_ entry: Entry, year: Int?, options: MarkdownOptions) -> String {
        let facts =
            ["**\(inline(entry.displayName))**", entry.type.title] + details(entry, year: year, options: options)
        return "- " + facts.joined(separator: " · ")
    }

    /// The date, then the link and tags when the options include them.
    private static func details(_ entry: Entry, year: Int?, options: MarkdownOptions) -> [String] {
        var facts = [ExportText.period(entry, year: year)]
        guard options.linksAndTags else { return facts }
        if let link = ExportText.link(entry) {
            if let href = link.href, let key = link.key, !href.contains("("), !href.contains(")") {
                facts.append("[\(key)](\(href))")
            } else if link.text.contains("://") {
                facts.append("<\(link.text)>")
            } else {
                facts.append(inline(link.text))
            }
        }
        let tags = entry.tags.map { inline($0).replacingOccurrences(of: "`", with: "'") }.filter { !$0.isEmpty }
        if !tags.isEmpty {
            facts.append(tags.map { "`\($0)`" }.joined(separator: " "))
        }
        return facts
    }

    /// A written-up task: heading, a quoted line of facts, the story, the metrics.
    private static func entryBlocks(_ entry: Entry, level: Int, year: Int?, options: MarkdownOptions) -> [String] {
        var blocks = [
            "\(String(repeating: "#", count: level)) \(inline(entry.displayName))",
            "> "
                + (["**\(entry.type.title)**"] + details(entry, year: year, options: options)).joined(separator: " · "),
        ]
        if options.story {
            for (part, text) in entry.story {
                blocks.append("\(String(repeating: "#", count: level + 1)) \(part.title)")
                blocks.append(text.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        }
        if options.metrics, !entry.metrics.isEmpty {
            blocks += metricBlocks(entry.metrics)
        }
        return blocks
    }

    /// A table without the columns no metric fills, then each note in italics.
    private static func metricBlocks(_ metrics: [Metric]) -> [String] {
        let hasBefore = metrics.contains { $0.before != nil }
        let hasChange = metrics.contains { $0.changeText != nil }
        var header = ["Metric"]
        if hasBefore { header.append("Before") }
        header.append("After")
        if hasChange { header.append("Change") }
        var rows = [row(header), "|" + String(repeating: "---|", count: header.count)]
        for metric in metrics {
            var cells = [metric.label]
            if hasBefore { cells.append(metric.before.map { metric.withUnit($0) } ?? "") }
            cells.append(metric.withUnit(metric.after))
            if hasChange { cells.append(metric.changeText ?? "") }
            rows.append(row(cells.map(cell)))
        }
        var blocks = [rows.joined(separator: "\n")]
        for metric in metrics {
            let note = inline(metric.note ?? "")
            guard !note.isEmpty else { continue }
            let label = inline(metric.label)
            blocks.append(label.isEmpty ? "*\(note)*" : "*\(label): \(note)*")
        }
        return blocks
    }

    private static func row(_ cells: [String]) -> String {
        "| " + cells.joined(separator: " | ") + " |"
    }

    /// One line of text: newlines would break a heading or a list.
    private static func inline(_ text: String) -> String {
        ExportText.inline(text)
    }

    /// A table cell: one line, pipes escaped.
    private static func cell(_ text: String) -> String {
        inline(text).replacingOccurrences(of: "|", with: "\\|")
    }
}
