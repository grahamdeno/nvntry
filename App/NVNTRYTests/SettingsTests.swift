import XCTest
@testable import NVNTRY

final class SettingsTests: XCTestCase {
    func testAppearancePreferenceMapping() {
        XCTAssertNil(AppearancePreference.system.colorScheme)
        XCTAssertEqual(AppearancePreference.light.colorScheme, .light)
        XCTAssertEqual(AppearancePreference.dark.colorScheme, .dark)
        XCTAssertEqual(AppearancePreference.resolved(nil), .system)
        XCTAssertEqual(AppearancePreference.resolved("light"), .light)
        XCTAssertEqual(AppearancePreference.resolved("dark"), .dark)
        XCTAssertEqual(AppearancePreference.resolved("nope"), .system)
        XCTAssertEqual(AppearancePreference.system.label, "System")
        XCTAssertEqual(AppearancePreference.light.label, "Light")
        XCTAssertEqual(AppearancePreference.dark.label, "Dark")
    }

    func testDistanceUnitDefaultsToMiles() {
        XCTAssertEqual(DistanceUnit.resolved(nil), .miles)
        XCTAssertEqual(DistanceUnit.resolved("miles"), .miles)
        XCTAssertEqual(DistanceUnit.resolved("kilometers"), .kilometers)
        XCTAssertEqual(DistanceUnit.resolved("furlongs"), .miles)
    }

    func testDistanceUnitLeavesMilesUnchanged() {
        XCTAssertEqual(DistanceUnit.miles.displayValue(fromMiles: 5_000), 5_000)
        XCTAssertEqual(DistanceUnit.miles.miles(fromDisplay: 5_000), 5_000)
        XCTAssertEqual(DistanceUnit.miles.format(miles: 12_000), "\(12_000.formatted()) mi")
    }

    func testDistanceUnitConvertsKilometersAndBack() {
        let km = DistanceUnit.kilometers.displayValue(fromMiles: 1)
        XCTAssertEqual(km, DistanceUnit.kilometersPerMile, accuracy: 0.000_001)
        let miles = DistanceUnit.kilometers.miles(fromDisplay: km)
        XCTAssertEqual(miles, 1, accuracy: 0.000_001)
        XCTAssertEqual(DistanceUnit.kilometers.format(miles: 5_000), "\(Int((5_000 * DistanceUnit.kilometersPerMile).rounded()).formatted()) km")
        XCTAssertTrue(DistanceUnit.kilometers.formatPerYear(milesPerDay: 35).contains("km"))
        XCTAssertTrue(DistanceUnit.miles.formatPerYear(milesPerDay: 35).contains("mi"))
    }

    func testReminderPreferenceDefaultsAndClamps() {
        XCTAssertTrue(ReminderPreferences.defaultEnabled)
        XCTAssertEqual(ReminderPreferences.defaultSoonDays, 14)
        XCTAssertEqual(ReminderPreferences.defaultHour, 9)
        XCTAssertEqual(ReminderPreferences.defaultMinute, 0)
        XCTAssertEqual(ReminderPreferences.soonDayChoices, [7, 14, 30])
        XCTAssertEqual(ReminderPreferences.clampedSoonDays(0), 1)
        XCTAssertEqual(ReminderPreferences.clampedSoonDays(14), 14)
        XCTAssertEqual(ReminderPreferences.clampedSoonDays(200), 90)
        XCTAssertEqual(ReminderPreferences.clampedHour(-2), 0)
        XCTAssertEqual(ReminderPreferences.clampedHour(9), 9)
        XCTAssertEqual(ReminderPreferences.clampedHour(30), 23)
        XCTAssertEqual(ReminderPreferences.clampedMinute(-1), 0)
        XCTAssertEqual(ReminderPreferences.clampedMinute(45), 45)
        XCTAssertEqual(ReminderPreferences.clampedMinute(90), 59)
    }

    func testSoonWindowUsesLeadDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
        let inTenDays = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 12))!
        XCTAssertEqual(Schedule.state(nextDue: inTenDays, now: now, calendar: calendar, soonDays: 7), .ok)
        XCTAssertEqual(Schedule.state(nextDue: inTenDays, now: now, calendar: calendar, soonDays: 14), .soon)
        XCTAssertEqual(Schedule.dueText(nextDue: inTenDays, now: now, calendar: calendar, soonDays: 7).hasPrefix("Due "), true)
        XCTAssertEqual(Schedule.dueText(nextDue: inTenDays, now: now, calendar: calendar, soonDays: 14), "In 10 days")
    }

    func testReminderDateUsesChosenTime() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 17))!
        let due = calendar.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 12))!
        let when = Notifications.reminderDate(for: due, now: now, calendar: calendar, hour: 18, minute: 30)
        XCTAssertEqual(calendar.dateComponents([.month, .day, .hour, .minute], from: when),
                       DateComponents(month: 12, day: 12, hour: 18, minute: 30))
    }

    func testReminderAfterChosenTimeGoesToNextDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 19))!
        let due = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
        let when = Notifications.reminderDate(for: due, now: now, calendar: calendar, hour: 18, minute: 30)
        XCTAssertEqual(calendar.dateComponents([.month, .day, .hour, .minute], from: when),
                       DateComponents(month: 12, day: 11, hour: 18, minute: 30))
    }
}
