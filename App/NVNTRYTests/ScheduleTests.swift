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
        XCTAssertTrue(csv.hasPrefix("Home,Space,Level,Name"))
        XCTAssertTrue(csv.hasSuffix("Kitchen\n"))
        XCTAssertEqual(CSVExport.historyHeader.first, "Home")
    }

    func testHouseWalkQuestionReadsNaturally() {
        XCTAssertEqual(Schedule.lastDoneQuestion(for: "Clean the dishwasher filter"),
                       "When did you last clean the dishwasher filter?")
        XCTAssertEqual(Schedule.lastDoneQuestion(for: "Replace the HVAC filter"),
                       "When did you last replace the HVAC filter?")
        XCTAssertEqual(Schedule.lastDoneQuestion(for: "Oil change"),
                       "When did you last do the oil change?")
        XCTAssertEqual(Schedule.lastDoneQuestion(for: "Test smoke and CO alarms"),
                       "When did you last test smoke and CO alarms?")
    }

    func testMoneyUsesTwoDecimals() {
        let whole = Money.text(189)
        XCTAssertTrue(whole.contains("189.00") || whole.contains("189,00"), whole)
        XCTAssertTrue(Money.text(54.99).contains("54.99") || Money.text(54.99).contains("54,99"))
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

final class WalkAndLabelTests: XCTestCase {
    func testDontKnowPutsItOnTodaysList() {
        let now = Date()
        let last = LastDoneAnswer.dontKnow.lastDone(intervalMonths: 3, now: now)
        let due = Schedule.nextDue(lastDone: last, months: 3)
        XCTAssertGreaterThanOrEqual(Schedule.state(nextDue: due, now: now).rawValue, DueState.due.rawValue)
    }

    func testThisMonthIsNotDue() {
        let now = Date()
        let last = LastDoneAnswer.thisMonth.lastDone(intervalMonths: 6, now: now)
        XCTAssertEqual(Schedule.state(nextDue: Schedule.nextDue(lastDone: last, months: 6), now: now), .ok)
    }

    func testOverAYearMakesYearlyTaskOverdue() {
        let now = Date()
        let last = LastDoneAnswer.overAYearAgo.lastDone(intervalMonths: 12, now: now)
        XCTAssertEqual(Schedule.state(nextDue: Schedule.nextDue(lastDone: last, months: 12), now: now), .overdue)
    }

    func testFarDatesSayDue() {
        let now = Date()
        let far = Calendar.current.date(byAdding: .month, value: 3, to: now)!
        XCTAssertTrue(Schedule.dueText(nextDue: far, now: now).hasPrefix("Due "))
    }

    func testLabelCleaning() {
        XCTAssertEqual(LabelScanner.cleanValue("Model No. WRF555SDFZ"), "WRF555SDFZ")
        XCTAssertEqual(LabelScanner.cleanValue("Serial: K12345678"), "K12345678")
        XCTAssertEqual(LabelScanner.cleanValue("S/N 9XY77"), "9XY77")
        XCTAssertEqual(LabelScanner.guessField(for: "SERIAL NO K1"), .serial)
        XCTAssertEqual(LabelScanner.guessField(for: "Model WRF"), .model)
        XCTAssertNil(LabelScanner.guessField(for: "Whirlpool"))
    }

    func testReminderForOverdueIsNextNineAM() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 17))!
        let due = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12))!
        let when = Notifications.reminderDate(for: due, now: now, calendar: cal)
        XCTAssertEqual(cal.dateComponents([.month, .day, .hour], from: when), DateComponents(month: 12, day: 11, hour: 9))
    }
}

final class LabelBrandTests: XCTestCase {
    func testBrandNamesSurvive() {
        XCTAssertEqual(LabelScanner.cleanValue("Noritz"), "Noritz")
        XCTAssertEqual(LabelScanner.cleanValue("Modine"), "Modine")
        XCTAssertNil(LabelScanner.guessField(for: "Snap-on"))
    }
}

final class MileageTests: XCTestCase {
    func testRateNeedsAWeekOfReadings() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(Schedule.milesPerDay(first: 1000, firstDate: start, latest: 1100, latestDate: start.addingTimeInterval(3 * 86_400)))
        XCTAssertEqual(Schedule.milesPerDay(first: 1000, firstDate: start, latest: 1400, latestDate: start.addingTimeInterval(10 * 86_400))!, 40, accuracy: 0.001)
    }

    func testMileDueProjectsFromRate() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        // 1,000 miles left at 50 a day: 20 days out.
        let due = Schedule.mileDue(lastDoneMiles: 50_000, intervalMiles: 5_000, odometer: 54_000, odometerDate: now, milesPerDay: 50, now: now)!
        XCTAssertEqual(due.timeIntervalSince(now) / 86_400, 20, accuracy: 0.001)
    }

    func testPastTheMilesIsDueNow() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let due = Schedule.mileDue(lastDoneMiles: 50_000, intervalMiles: 5_000, odometer: 56_000, odometerDate: now, milesPerDay: 30, now: now)
        XCTAssertEqual(due, now)
    }

    func testNoOdometerMeansTimeOnly() {
        XCTAssertNil(Schedule.mileDue(lastDoneMiles: 0, intervalMiles: 5_000, odometer: 0, odometerDate: nil, milesPerDay: nil))
    }

    func testVehicleDefaults() {
        XCTAssertNil(Defaults.category(named: "Vehicle"))
        XCTAssertTrue(Defaults.vehicleUpkeeps.contains { $0.title == "Oil change" && $0.miles == 5_000 })
    }
}
