import Foundation

/// What an export is written as: `MarkdownExport` or `HTMLExport`, which take the same
/// choices and differ only in the text they write.
public enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case markdown
    case html

    public var id: Self { self }

    public var title: String {
        switch self {
        case .markdown: "Markdown"
        case .html: "HTML"
        }
    }

    public func board(
        _ board: Board,
        entries: [Entry],
        options: MarkdownOptions = MarkdownOptions(),
        exportedOn: DayDate
    ) -> String {
        switch self {
        case .markdown: MarkdownExport.board(board, entries: entries, options: options, exportedOn: exportedOn)
        case .html: HTMLExport.board(board, entries: entries, options: options, exportedOn: exportedOn)
        }
    }

    public func year(
        _ year: Int,
        boards: [Board],
        entries: [Entry],
        boardId: UUID? = nil,
        options: MarkdownOptions = MarkdownOptions(),
        exportedOn: DayDate
    ) -> String {
        switch self {
        case .markdown:
            MarkdownExport.year(
                year,
                boards: boards,
                entries: entries,
                boardId: boardId,
                options: options,
                exportedOn: exportedOn
            )
        case .html:
            HTMLExport.year(
                year,
                boards: boards,
                entries: entries,
                boardId: boardId,
                options: options,
                exportedOn: exportedOn
            )
        }
    }

    public func all(
        boards: [Board],
        entries: [Entry],
        options: MarkdownOptions = MarkdownOptions(),
        exportedOn: DayDate
    ) -> String {
        switch self {
        case .markdown: MarkdownExport.all(boards: boards, entries: entries, options: options, exportedOn: exportedOn)
        case .html: HTMLExport.all(boards: boards, entries: entries, options: options, exportedOn: exportedOn)
        }
    }
}
