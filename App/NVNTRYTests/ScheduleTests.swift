import XCTest
@testable import NVNTRY

final class ScheduleTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        return cal
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    func testNextDueAddsMonths() {
        let next = Schedule.nextDue(lastDone: date(2026, 1, 15), months: 3, calendar: calendar)
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: next), DateComponents(year: 2026, month: 4, day: 15))
    }

    func testNextDueNeverLessThanOneMonth() {
        let next = Schedule.nextDue(lastDone: date(2026, 1, 15), months: 0, calendar: calendar)
        XCTAssertEqual(calendar.component(.month, from: next), 2)
    }

    func testStates() {
        let now = date(2026, 12, 10)
        XCTAssertEqual(Schedule.state(nextDue: date(2026, 12, 9), now: now, calendar: calendar), .overdue)
        XCTAssertEqual(Schedule.state(nextDue: date(2026, 12, 10), now: now, calendar: calendar), .due)
        XCTAssertEqual(Schedule.state(nextDue: date(2026, 12, 24), now: now, calendar: calendar), .soon)
        XCTAssertEqual(Schedule.state(nextDue: date(2026, 12, 25), now: now, calendar: calendar), .ok)
    }

    func testWorstStateWins() {
        XCTAssertEqual([DueState.ok, .overdue, .soon].max(), .overdue)
    }

    func testDueText() {
        let now = date(2026, 12, 10)
        XCTAssertEqual(Schedule.dueText(nextDue: date(2026, 12, 7), now: now, calendar: calendar), "3 days overdue")
        XCTAssertEqual(Schedule.dueText(nextDue: date(2026, 12, 9), now: now, calendar: calendar), "1 day overdue")
        XCTAssertEqual(Schedule.dueText(nextDue: date(2026, 12, 10), now: now, calendar: calendar), "Due today")
        XCTAssertEqual(Schedule.dueText(nextDue: date(2026, 12, 11), now: now, calendar: calendar), "Due tomorrow")
        XCTAssertEqual(Schedule.dueText(nextDue: date(2026, 12, 15), now: now, calendar: calendar), "In 5 days")
    }

    func testCostMath() {
        XCTAssertEqual(Cost.total(purchase: 900, spends: [18, 182]), 1100)
        XCTAssertEqual(Cost.perYear(total: 1100, ageYears: 0.2), 1100)
        XCTAssertEqual(Cost.perYear(total: 1100, ageYears: 2), 550)
        XCTAssertNil(Cost.perYear(total: 1100, ageYears: nil))
        XCTAssertEqual(Cost.lifeFraction(ageYears: 9, expectedYears: 12), 0.75)
        XCTAssertNil(Cost.lifeFraction(ageYears: 9, expectedYears: 0))
        XCTAssertEqual(Cost.lifeFraction(ageYears: 30, expectedYears: 12), 1.5)
    }

    func testCSVEscaping() {
        XCTAssertEqual(CSVExport.escape("Filter, 16x25"), "\"Filter, 16x25\"")
        XCTAssertEqual(CSVExport.escape("Say \"hi\""), "\"Say \"\"hi\"\"\"")
        XCTAssertEqual(CSVExport.escape("Plain"), "Plain")
        let csv = CSVExport.make(rows: [["Kitchen"]])
        XCTAssertTrue(csv.hasPrefix("Space,Level,Name"))
        XCTAssertTrue(csv.hasSuffix("Kitchen\n"))
    }

    func testDefaultsAreSane() {
        XCTAssertFalse(Defaults.catalog.isEmpty)
        for category in Defaults.catalog {
            XCTAssertFalse(category.upkeeps.isEmpty, category.name)
            XCTAssertTrue(category.upkeeps.allSatisfy { $0.months >= 1 && $0.months <= 120 }, category.name)
            XCTAssertNotNil(Defaults.spaces.first { $0.name == category.space }, category.name)
        }
    }
}
