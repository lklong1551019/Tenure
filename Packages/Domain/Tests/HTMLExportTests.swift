import Foundation
import Testing

@testable import Domain

@Suite("HTMLExport")
struct HTMLExportTests {
    let zalo = Board(name: "Zalo", start: YearMonth(year: 2026, month: 1), createdAt: Timestamp(millis: 0))
    let today = DayDate(year: 2026, month: 10, day: 30)

    var location: Entry {
        var entry = Entry.sample("Location <b>", on: zalo, date: DayDate(year: 2026, month: 10, day: 24))
        entry.endDate = DayDate(year: 2026, month: 10, day: 30)
        entry.link = "https://jira.example.com/browse/ZA-1421"
        entry.tags = ["loc\"ation"]
        entry.problem = "Access was **slow** <script>alert(1)</script>"
        entry.impact = "See [the doc](javascript:alert(1)) and [this](https://x.example/d)."
        entry.metrics = [Metric(label: "Time", before: "18", after: "10", unit: "ms", note: "p50")]
        return entry
    }

    @Test func pageIsSelfContained() {
        let page = HTMLExport.board(zalo, entries: [location], exportedOn: today)
        #expect(page.hasPrefix("<!DOCTYPE html>\n<html lang=\"en\">"))
        #expect(page.contains("content=\"default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'\""))
        #expect(!page.contains("src=\""))
        #expect(!page.contains("<link"))
        #expect(page.hasSuffix("</html>\n"))
    }

    @Test func userTextIsEscaped() {
        let page = HTMLExport.board(zalo, entries: [location], exportedOn: today)
        #expect(page.contains("<h4>Location &lt;b&gt;</h4>"))
        #expect(page.contains("<span class=\"tag\">loc&quot;ation</span>"))
        #expect(page.contains("Access was <strong>slow</strong> &lt;script&gt;alert(1)&lt;/script&gt;"))
        #expect(!page.contains("<script>alert"))
        #expect(!page.contains("javascript:"))
        #expect(page.contains("See the doc) and <a href=\"https://x.example/d\">this</a>."))
    }

    @Test func writtenUpTasksAreCardsAndOthersRows() {
        let plain = Entry.sample("Plain", on: zalo, date: DayDate(year: 2026, month: 9, day: 2))
        let page = HTMLExport.board(zalo, entries: [location, plain], exportedOn: today)
        #expect(page.contains("<h3 class=\"month\" id=\"m0-2026-09\">September 2026 <span>1 task</span></h3>"))
        #expect(
            page.contains(
                "<li class=\"task row\" data-kind=\"dev\" data-text=\"Plain\"><span class=\"date\">2 Sep 2026</span>"
            )
        )
        #expect(page.contains("<article class=\"task card k-dev\" data-kind=\"dev\" data-story"))
        #expect(page.contains("<a class=\"link\" href=\"https://jira.example.com/browse/ZA-1421\">ZA-1421</a>"))
        #expect(page.contains("<dt class=\"impact\">Impact</dt>"))
        #expect(page.contains("<s>18 ms</s> &rarr; <b>10 ms</b> <em>-44%</em>"))
        #expect(page.contains("<a href=\"#m0-2026-10\">October 2026 <small>1</small></a>"))
        #expect(page.contains("data-filter=\"kind:dev\">Dev 2</button>"))
    }

    @Test func yearExportShortensDatesAndNamesBoards() {
        let page = HTMLExport.year(2026, boards: [zalo], entries: [location], exportedOn: today)
        #expect(page.contains("<title>2026</title>"))
        #expect(
            page.contains("<div class=\"board-head\"><h2>Zalo</h2><span>Jan 2026 - now · 1 task in 2026</span></div>")
        )
        #expect(page.contains("<span>24 - 30 Oct</span>"))
    }

    @Test func emptyExportSaysSo() {
        let page = HTMLExport.all(boards: [], entries: [], exportedOn: today)
        #expect(page.contains("<p class=\"empty\">No tasks.</p>"))
        #expect(!page.contains("class=\"tools\""))
    }
}

@Suite("InlineMarkdown")
struct InlineMarkdownTests {
    typealias Node = InlineMarkdown.Node

    @Test func readsBoldItalicCodeAndLinks() {
        #expect(
            InlineMarkdown.parse("a **b** *c* `d` [e](https://x.example/e)") == [
                .text("a "), .strong([.text("b")]), .text(" "), .emphasis([.text("c")]), .text(" "),
                .code("d"), .text(" "), .link(target: "https://x.example/e", children: [.text("e")]),
            ]
        )
    }

    @Test func readsTheHTMLTagsPeopleType() {
        #expect(InlineMarkdown.parse("<B>x</B><br>y") == [.strong([.text("x")]), .text("\ny")])
        #expect(InlineMarkdown.parse("<img src=x>") == [.text("<img src=x>")])
    }

    @Test func leavesStrayMarkersAlone() {
        #expect(
            InlineMarkdown.parse("a * b, 2*3, snake_case_name, **open") == [
                .text("a * b, 2*3, snake_case_name, **open")
            ]
        )
        #expect(InlineMarkdown.parse("\\*x\\*") == [.text("*x*")])
        #expect(InlineMarkdown.parse("``") == [.text("``")])
    }

    @Test func htmlEscapesWhatIsNotMarkup() {
        #expect(HTMLExport.inlineHTML("1 < 2 & **\"b\"**") == "1 &lt; 2 &amp; <strong>&quot;b&quot;</strong>")
    }
}
