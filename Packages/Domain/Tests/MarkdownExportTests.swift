import Foundation
import Testing

@testable import Domain

@Suite("MarkdownExport")
struct MarkdownExportTests {
    let zalo = Board(name: "Zalo", start: YearMonth(year: 2026, month: 1), createdAt: Timestamp(millis: 0))
    let older = Board(
        name: "Company A",
        start: YearMonth(year: 2017, month: 7),
        end: YearMonth(year: 2019, month: 8),
        createdAt: Timestamp(millis: 0)
    )
    let today = DayDate(year: 2026, month: 10, day: 30)

    var location: Entry {
        var entry = Entry.sample("Location", on: zalo, date: DayDate(year: 2026, month: 10, day: 24))
        entry.endDate = DayDate(year: 2026, month: 10, day: 30)
        entry.link = "https://jira.example.com/browse/ZA-1421"
        entry.tags = ["location"]
        entry.problem = "Access history was **slow**."
        entry.impact = "Users love it."
        entry.metrics = [Metric(label: "Time to execute", before: "18", after: "10", unit: "ms", note: "p50 | 7 days")]
        return entry
    }

    @Test func boardGroupsTasksByMonthOldestFirst() {
        let test = Entry.sample("Test", on: zalo, date: DayDate(year: 2026, month: 10, day: 30))
        let early = Entry.sample("Early", on: zalo, date: DayDate(year: 2026, month: 9, day: 2))
        let text = MarkdownExport.board(zalo, entries: [test, location, early], exportedOn: today)
        #expect(
            text.hasPrefix(
                "# Zalo\n\nJan 2026 - now · 3 tasks\n\nExported from Tenure on 30 Oct 2026\n\n3 Dev · 1 with a story\n"
            )
        )
        #expect(text.contains("## September 2026\n\n- **Early** · Dev · 2 Sep 2026\n\n## October 2026\n\n### Location"))
        #expect(text.range(of: "### Location")!.lowerBound < text.range(of: "- **Test**")!.lowerBound)
        #expect(text.hasSuffix("---\n\n- **Test** · Dev · 30 Oct 2026\n"))
    }

    @Test func writtenUpTaskHasFactsStoryAndMetrics() {
        let text = MarkdownExport.board(zalo, entries: [location], exportedOn: today)
        #expect(
            text.contains(
                "### Location\n\n> **Dev** · 24 - 30 Oct 2026 · [ZA-1421](https://jira.example.com/browse/ZA-1421) · `location`"
            )
        )
        #expect(text.contains("#### Problem\n\nAccess history was **slow**.\n\n#### Impact\n\nUsers love it."))
        #expect(!text.contains("Why"))
        #expect(
            text.contains(
                "| Metric | Before | After | Change |\n|---|---|---|---|\n| Time to execute | 18 ms | 10 ms | -44% |\n\n"
                    + "*Time to execute: p50 | 7 days*\n\n---\n"
            )
        )
    }

    @Test func metricTableDropsEmptyColumns() {
        var entry = location
        entry.metrics = [Metric(label: "Crash | rate", after: "0.1%")]
        let text = MarkdownExport.entry(entry, options: MarkdownOptions(story: false))
        #expect(text.hasSuffix("| Metric | After |\n|---|---|\n| Crash \\| rate | 0.1% |\n"))
    }

    @Test func entryIsATopLevelHeading() {
        let text = MarkdownExport.entry(location, options: MarkdownOptions(metrics: false))
        #expect(text.hasPrefix("# Location\n\n> **Dev** · 24 - 30 Oct 2026 · [ZA-1421]"))
        #expect(text.contains("\n\n## Problem\n\n"))
        #expect(!text.contains("---"))
    }

    @Test func optionsLeaveOutParts() {
        let options = MarkdownOptions(story: false, metrics: false, linksAndTags: false)
        #expect(MarkdownExport.entry(location, options: options) == "# Location\n\n> **Dev** · 24 - 30 Oct 2026\n")
        let text = MarkdownExport.board(zalo, entries: [location], options: options, exportedOn: today)
        #expect(text.hasSuffix("## October 2026\n\n- **Location** · Dev · 24 - 30 Oct 2026\n"))
    }

    @Test func linksWithoutAKeyStayAddresses() {
        var entry = location
        entry.link = "https://github.com/a/b/pull/12"
        #expect(
            MarkdownExport.entry(entry, options: MarkdownOptions(story: false, metrics: false)).contains(
                "· <https://github.com/a/b/pull/12> ·"
            )
        )
        entry.link = "jira/T-9"
        #expect(
            MarkdownExport.entry(entry, options: MarkdownOptions(story: false, metrics: false)).contains(
                "· jira/T-9 ·"
            )
        )
    }

    @Test func yearGroupsBoardsAndSkipsOtherYears() {
        let old = Entry.sample("Payments", on: older, date: DayDate(year: 2018, month: 3, day: 1))
        var spanning = Entry.sample("Migration", on: older, date: DayDate(year: 2017, month: 12, day: 1))
        spanning.endDate = DayDate(year: 2018, month: 2, day: 1)
        let entries = [location, old, spanning]

        let text = MarkdownExport.year(2018, boards: [zalo, older], entries: entries, exportedOn: today)
        #expect(text.hasPrefix("# 2018\n\nExported from Tenure on 30 Oct 2026 · 2 tasks · 1 board\n\n2 Dev\n"))
        #expect(text.contains("## Company A\n\nJul 2017 - Aug 2019 · 2 tasks in 2018\n\n### December 2017\n\n"))
        #expect(text.contains("- **Migration** · Dev · 1 Dec 2017 - 1 Feb 2018\n"))
        #expect(text.contains("### March 2018\n\n- **Payments** · Dev · 1 Mar\n"))
        #expect(!text.contains("Location"))

        let one = MarkdownExport.year(
            2026,
            boards: [zalo, older],
            entries: entries,
            boardId: older.id,
            exportedOn: today
        )
        #expect(one == "# 2026\n\nExported from Tenure on 30 Oct 2026 · 0 tasks · 0 boards\n")
        #expect(MarkdownExport.years(of: entries) == [2026, 2018, 2017])
    }

    @Test func allListsEveryBoardNewestFirst() {
        let old = Entry.sample("Payments", on: older, date: DayDate(year: 2018, month: 3, day: 1))
        let text = MarkdownExport.all(boards: [older, zalo], entries: [old, location], exportedOn: today)
        #expect(text.hasPrefix("# Tenure\n\nExported from Tenure on 30 Oct 2026 · 2 tasks · 2 boards\n"))
        #expect(text.range(of: "## Zalo")!.lowerBound < text.range(of: "## Company A")!.lowerBound)
        #expect(text.contains("#### Location"))
        #expect(text.contains("- **Payments** · Dev · 1 Mar 2018"))
    }

    @Test func periodsAreShortInsideTheirYear() {
        func period(_ start: DayDate, _ end: DayDate?, year: Int?) -> String {
            var entry = Entry.sample("x", on: zalo, date: start)
            entry.endDate = end
            return ExportText.period(entry, year: year)
        }
        let nov13 = DayDate(year: 2026, month: 11, day: 13)
        #expect(period(nov13, nil, year: nil) == "13 Nov 2026")
        #expect(period(nov13, nov13, year: 2026) == "13 Nov")
        #expect(period(nov13, DayDate(year: 2026, month: 11, day: 18), year: 2026) == "13 - 18 Nov")
        #expect(period(nov13, DayDate(year: 2026, month: 12, day: 2), year: nil) == "13 Nov - 2 Dec 2026")
        #expect(period(nov13, DayDate(year: 2027, month: 1, day: 2), year: 2026) == "13 Nov 2026 - 2 Jan 2027")
    }

    @Test func ticketKeys() {
        #expect(ExportText.ticketKey("https://za-jira.zalo.services/browse/ZPLA-6280") == "ZPLA-6280")
        #expect(ExportText.ticketKey("https://jira.example.com/browse/T-1?a=b&c=d") == "T-1")
        #expect(ExportText.ticketKey("https://x.example/browse/ZPLA-6280/") == "ZPLA-6280")
        #expect(ExportText.ticketKey("https://x.example/zpla-1") == nil)
        #expect(ExportText.ticketKey("https://x.example/A-1-2") == nil)
        #expect(ExportText.ticketKey("https://ZPLA-1") == nil)
    }

    @Test func hrefsArePlainWebAddresses() {
        #expect(ExportText.href("https://x.example/a?b=c") == "https://x.example/a?b=c")
        #expect(ExportText.href("HTTP://x.example") == "HTTP://x.example")
        #expect(ExportText.href("javascript:alert(1)") == nil)
        #expect(ExportText.href("https://u:p@x.example") == nil)
        #expect(ExportText.href("https:///path") == nil)
        #expect(ExportText.href("https://x.example/\"onmouseover") == nil)
        #expect(ExportText.href("https://x.example/a b") == nil)
    }

    @Test func deletedItemsStayOut() {
        var gone = location
        gone.deletedAt = Timestamp(millis: 1)
        #expect(!MarkdownExport.board(zalo, entries: [gone], exportedOn: today).contains("Location"))
        #expect(MarkdownExport.years(of: [gone]).isEmpty)
    }

    @Test func metricChange() {
        #expect(Metric(label: "", before: "18", after: "10").changeText == "-44%")
        #expect(Metric(label: "", before: "1,000", after: "1,005").changeText == "+0.5%")
        #expect(Metric(label: "", before: "4", after: "4").changeText == "0%")
        #expect(Metric(label: "", before: "0", after: "3").changeText == nil)
        #expect(Metric(label: "", before: "fast", after: "faster").changeText == nil)
        #expect(Metric(label: "", after: "10").changeText == nil)
    }

    @Test func fileNameIsSafe() {
        #expect(MarkdownExport.fileName("Zalo / VNG: 2026") == "Zalo - VNG- 2026")
        #expect(MarkdownExport.fileName("  ") == "Tenure")
    }
}
