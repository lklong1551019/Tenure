import Foundation

/// One self-contained HTML page for a board, a year, or every board: the same outline as
/// `MarkdownExport`, with a contents list by month, a summary, and a filter. Styles and the
/// filter script are inline and the page loads nothing (its Content-Security-Policy forbids
/// it), so it opens anywhere and prints to a clean PDF. Every piece of user text is escaped;
/// links open only when they are plain http or https addresses.
///
/// The web's `htmlExport.ts` writes the same bytes; `HTMLTemplate` and its web twin must stay
/// identical.
public enum HTMLExport {
    public static func board(
        _ board: Board,
        entries: [Entry],
        options: MarkdownOptions = MarkdownOptions(),
        exportedOn: DayDate
    ) -> String {
        write(ExportOutline.board(board, entries: entries, options: options, exportedOn: exportedOn))
    }

    public static func year(
        _ year: Int,
        boards: [Board],
        entries: [Entry],
        boardId: UUID? = nil,
        options: MarkdownOptions = MarkdownOptions(),
        exportedOn: DayDate
    ) -> String {
        let groups = MarkdownExport.yearGroups(year, boards: boards, entries: entries, boardId: boardId)
        return write(ExportOutline.year(year, groups: groups, options: options, exportedOn: exportedOn))
    }

    public static func all(
        boards: [Board],
        entries: [Entry],
        options: MarkdownOptions = MarkdownOptions(),
        exportedOn: DayDate
    ) -> String {
        write(ExportOutline.all(boards: boards, entries: entries, options: options, exportedOn: exportedOn))
    }

    /// Story text as HTML: inline Markdown kept, everything else escaped.
    public static func inlineHTML(_ text: String) -> String {
        html(InlineMarkdown.parse(text))
    }

    // MARK: Pieces

    private static func write(_ outline: ExportOutline) -> String {
        let options = outline.options
        let entries = outline.entries
        let isBoard = outline.scope == .board
        var out = [
            "<!DOCTYPE html>",
            "<html lang=\"en\">",
            "<head>",
            "<meta charset=\"utf-8\">",
            "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
            "<meta http-equiv=\"Content-Security-Policy\" content=\"\(HTMLTemplate.policy)\">",
            "<meta name=\"generator\" content=\"Tenure\">",
            "<title>\(escape(inline(outline.title)))</title>",
            "<style>",
            HTMLTemplate.style,
            "</style>",
            "</head>",
            "<body>",
            "<div class=\"page\">",
        ]
        out += contents(outline)
        out.append("<main>")
        out += header(outline)
        for (index, section) in outline.sections.enumerated() {
            out.append("<section class=\"board\">")
            if !isBoard {
                let year = outline.year.map { " in \($0)" } ?? ""
                let period = "\(section.board.period(ExportText.format)) · \(section.count.counted("task"))\(year)"
                out.append(
                    "<div class=\"board-head\"><h2>\(escape(inline(section.board.name)))</h2>"
                        + "<span>\(escape(period))</span></div>"
                )
            }
            for month in section.months {
                out.append("<div class=\"month-group\">")
                out.append(
                    "<h3 class=\"month\" id=\"\(anchor(index, month.month))\">\(ExportText.title(month.month))"
                        + " <span>\(month.entries.count.counted("task"))</span></h3>"
                )
                var rows: [String] = []
                for entry in month.entries {
                    guard ExportText.isWrittenUp(entry, options) else {
                        rows.append(row(entry, year: outline.year, options: options))
                        continue
                    }
                    if !rows.isEmpty {
                        out += ["<ul class=\"rows\">"] + rows + ["</ul>"]
                        rows = []
                    }
                    out += card(entry, year: outline.year, options: options)
                }
                if !rows.isEmpty {
                    out += ["<ul class=\"rows\">"] + rows + ["</ul>"]
                }
                out.append("</div>")
            }
            out.append("</section>")
        }
        if entries.isEmpty {
            out.append("<p class=\"empty\">No tasks.</p>")
        }
        out += [
            "<p class=\"foot\">Made with Tenure</p>",
            "</main>",
            "</div>",
            "<script>",
            HTMLTemplate.script,
            "</script>",
            "</body>",
            "</html>",
        ]
        return out.joined(separator: "\n") + "\n"
    }

    /// The side list: each board's months with their task counts.
    private static func contents(_ outline: ExportOutline) -> [String] {
        var out = ["<nav class=\"contents\">", "<h2>Contents</h2>"]
        for (index, section) in outline.sections.enumerated() where !section.months.isEmpty {
            if outline.scope != .board {
                out.append("<p>\(escape(inline(section.board.name)))</p>")
            }
            for month in section.months {
                out.append(
                    "<a href=\"#\(anchor(index, month.month))\">\(ExportText.title(month.month))"
                        + " <small>\(month.entries.count)</small></a>"
                )
            }
        }
        out.append("</nav>")
        return out
    }

    /// Title, when it was exported, counts, and the filter.
    private static func header(_ outline: ExportOutline) -> [String] {
        let options = outline.options
        let entries = outline.entries
        var sub = "Exported from Tenure on \(ExportText.format(outline.exportedOn))"
        if outline.scope == .board, let section = outline.sections.first {
            sub = "\(section.board.period(ExportText.format)) · \(sub)"
        }
        var out = [
            "<header class=\"top\">",
            "<h1>\(escape(inline(outline.title)))</h1>",
            "<p class=\"sub\">\(escape(sub))</p>",
        ]
        var stats = [stat(entries.count, "task")]
        if outline.scope != .board {
            stats.append(stat(outline.sections.count, "board"))
        }
        let stories = entries.filter { ExportText.hasStory($0, options) }.count
        if stories > 0 {
            stats.append("<div class=\"stat\"><b>\(stories)</b><span>with a story</span></div>")
        }
        let measured = options.metrics ? entries.filter { !$0.metrics.isEmpty }.count : 0
        if measured > 0 {
            stats.append("<div class=\"stat\"><b>\(measured)</b><span>with metrics</span></div>")
        }
        out.append("<div class=\"stats\">" + stats.joined() + "</div>")
        if !entries.isEmpty {
            var chips = ["<button type=\"button\" class=\"chip on\" data-filter=\"all\">All</button>"]
            for (type, count) in ExportText.kinds(of: entries) {
                chips.append(
                    "<button type=\"button\" class=\"chip\" data-filter=\"kind:\(escape(type.rawValue))\">"
                        + "\(escape(type.title)) \(count)</button>"
                )
            }
            if stories > 0 {
                chips.append("<button type=\"button\" class=\"chip\" data-filter=\"story\">With a story</button>")
            }
            out.append(
                "<div class=\"tools\"><input type=\"search\" class=\"search\""
                    + " placeholder=\"Filter by name, ticket, or tag\" aria-label=\"Filter tasks\">"
                    + chips.joined() + "</div>"
            )
        }
        out.append("</header>")
        return out
    }

    private static func stat(_ count: Int, _ noun: String) -> String {
        "<div class=\"stat\"><b>\(count)</b><span>\(count == 1 ? noun : noun + "s")</span></div>"
    }

    /// A task with nothing written up: one row.
    private static func row(_ entry: Entry, year: Int?, options: MarkdownOptions) -> String {
        var cells = [
            "<span class=\"date\">\(escape(ExportText.period(entry, year: year)))</span>",
            "<span class=\"name\">\(escape(inline(entry.displayName)))\(tags(entry, options: options))</span>",
            pill(entry.type),
        ]
        if options.linksAndTags, let link = ExportText.link(entry) {
            cells.append(self.link(link))
        }
        return "<li class=\"task row\"\(attributes(entry, options: options))>" + cells.joined() + "</li>"
    }

    /// A written-up task: heading, facts, the story beside its labels, the metrics.
    private static func card(_ entry: Entry, year: Int?, options: MarkdownOptions) -> [String] {
        var facts = [pill(entry.type), "<span>\(escape(ExportText.period(entry, year: year)))</span>"]
        if options.linksAndTags, let link = ExportText.link(entry) {
            facts.append(self.link(link))
        }
        var out = [
            "<article class=\"task card \(kindClass(entry.type))\"\(attributes(entry, options: options))>",
            "<h4>\(escape(inline(entry.displayName)))</h4>",
            "<p class=\"facts\">" + facts.joined() + tags(entry, options: options) + "</p>",
        ]
        if options.story, !entry.story.isEmpty {
            out.append("<dl class=\"story\">")
            for (part, text) in entry.story {
                let impact = part == .impact ? " class=\"impact\"" : ""
                out.append("<dt\(impact)>\(part.title)</dt>")
                out.append("<dd\(impact)>\(inlineHTML(text.trimmingCharacters(in: .whitespacesAndNewlines)))</dd>")
            }
            out.append("</dl>")
        }
        if options.metrics, !entry.metrics.isEmpty {
            out.append("<div class=\"metrics\">")
            for metric in entry.metrics {
                var values = ""
                if let before = metric.before {
                    values += "<s>\(escape(inline(metric.withUnit(before))))</s> &rarr; "
                }
                values += "<b>\(escape(inline(metric.withUnit(metric.after))))</b>"
                if let change = metric.changeText {
                    values += " <em>\(escape(change))</em>"
                }
                var cells = [
                    "<span class=\"label\">\(escape(inline(metric.label)))</span>",
                    "<span class=\"values\">\(values)</span>",
                ]
                let note = inline(metric.note ?? "")
                if !note.isEmpty {
                    cells.append("<span class=\"note\">\(escape(note))</span>")
                }
                out.append("<div class=\"metric\">" + cells.joined() + "</div>")
            }
            out.append("</div>")
        }
        out.append("</article>")
        return out
    }

    /// The kind and the words the filter searches.
    private static func attributes(_ entry: Entry, options: MarkdownOptions) -> String {
        var words = [inline(entry.displayName)]
        if options.linksAndTags {
            if let link = ExportText.link(entry) { words.append(link.text) }
            words += entry.tags.map(inline)
        }
        let story = ExportText.hasStory(entry, options) ? " data-story" : ""
        return
            " data-kind=\"\(escape(entry.type.rawValue))\"\(story) data-text=\"\(escape(words.joined(separator: " ")))\""
    }

    private static func pill(_ type: EntryType) -> String {
        "<span class=\"pill \(kindClass(type))\">\(escape(type.title))</span>"
    }

    private static func kindClass(_ type: EntryType) -> String {
        switch type {
        case .product: "k-product"
        case .dev: "k-dev"
        case .bugFix: "k-bug"
        case .findings: "k-find"
        default: "k-other"
        }
    }

    private static func link(_ link: ExportText.Link) -> String {
        guard let href = link.href else {
            return "<span class=\"link\">\(escape(inline(link.text)))</span>"
        }
        return "<a class=\"link\" href=\"\(escape(href))\">\(escape(link.key ?? href))</a>"
    }

    private static func tags(_ entry: Entry, options: MarkdownOptions) -> String {
        guard options.linksAndTags else { return "" }
        return entry.tags.map(inline).filter { !$0.isEmpty }.map { "<span class=\"tag\">\(escape($0))</span>" }.joined()
    }

    private static func anchor(_ section: Int, _ month: YearMonth) -> String {
        "m\(section)-\(month.description)"
    }

    private static func html(_ nodes: [InlineMarkdown.Node]) -> String {
        nodes.map { node in
            switch node {
            case .text(let text): escape(text)
            case .code(let text): "<code>\(escape(text))</code>"
            case .strong(let children): "<strong>\(html(children))</strong>"
            case .emphasis(let children): "<em>\(html(children))</em>"
            case .link(let target, let children):
                ExportText.href(target).map { "<a href=\"\(escape($0))\">\(html(children))</a>" } ?? html(children)
            }
        }.joined()
    }

    private static func inline(_ text: String) -> String {
        ExportText.inline(text)
    }

    static func escape(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        for scalar in text.unicodeScalars {
            switch scalar {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\"": out += "&quot;"
            case "'": out += "&#39;"
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out
    }
}
