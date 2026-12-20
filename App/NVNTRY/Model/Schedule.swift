import Foundation

/// How urgent an upkeep is. Ordered so the worst state wins.
enum DueState: Int, Comparable {
    case ok = 0
    case soon = 1
    case due = 2
    case overdue = 3

    static func < (lhs: DueState, rhs: DueState) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// Pure date math for upkeep schedules. No SwiftData here, so it is easy to test.
enum Schedule {
    /// Default due-soon window. Settings can change the live value through `ReminderPreferences`.
    static let defaultSoonDays = 14
    static var soonDays: Int { ReminderPreferences.soonDays }

    static func nextDue(lastDone: Date, months: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .month, value: max(months, 1), to: lastDone) ?? lastDone
    }

    static func daysUntil(_ date: Date, from now: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    static func state(nextDue: Date, now: Date = Date(), calendar: Calendar = .current, soonDays: Int = Schedule.soonDays) -> DueState {
        let days = daysUntil(nextDue, from: now, calendar: calendar)
        if days < 0 { return .overdue }
        if days == 0 { return .due }
        if days <= soonDays { return .soon }
        return .ok
    }

    static func dueText(nextDue: Date, now: Date = Date(), calendar: Calendar = .current, soonDays: Int = Schedule.soonDays) -> String {
        let days = daysUntil(nextDue, from: now, calendar: calendar)
        if days < -1 { return "\(-days) days overdue" }
        if days == -1 { return "1 day overdue" }
        if days == 0 { return "Due today" }
        if days == 1 { return "Due tomorrow" }
        if days <= soonDays { return "In \(days) days" }
        var style = Date.FormatStyle.dateTime.month(.wide).day()
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return "Due " + nextDue.formatted(style)
    }

    /// Natural house-walk question for an upkeep title.
    static func lastDoneQuestion(for title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "When did you last look after this?" }
        let first = trimmed.split(separator: " ").first.map { $0.lowercased() } ?? ""
        let verbs: Set<String> = [
            "replace", "clean", "test", "flush", "check", "run", "lubricate",
            "rotate", "inspect", "change", "service", "descale", "bleed",
        ]
        let lowered = trimmed.prefix(1).lowercased() + trimmed.dropFirst()
        if verbs.contains(first) {
            return "When did you last \(lowered)?"
        }
        return "When did you last do the \(lowered)?"
    }
}

/// Answers from the house walk: roughly when an upkeep was last done.
enum LastDoneAnswer: CaseIterable {
    case thisMonth, fewMonthsAgo, overAYearAgo, dontKnow

    var label: String {
        switch self {
        case .thisMonth: return "This month"
        case .fewMonthsAgo: return "A few months ago"
        case .overAYearAgo: return "Over a year ago"
        case .dontKnow: return "I don't know"
        }
    }

    /// "Don't know" means it should be checked now, so it lands on today's list.
    func lastDone(intervalMonths: Int, now: Date = Date(), calendar: Calendar = .current) -> Date {
        let months: Int
        switch self {
        case .thisMonth: months = 0
        case .fewMonthsAgo: months = 3
        case .overAYearAgo: months = 13
        case .dontKnow: months = max(intervalMonths, 1)
        }
        return calendar.date(byAdding: .month, value: -months, to: now) ?? now
    }
}

/// Pure mileage math for vehicles.
enum Mileage {
    /// Used until there are two readings at least a week apart: about 12,800 miles a year.
    static let defaultMilesPerDay = 35.0
}

extension Schedule {
    static func milesPerDay(first: Double, firstDate: Date?, latest: Double, latestDate: Date?) -> Double? {
        guard let firstDate, let latestDate, latest > first else { return nil }
        let days = latestDate.timeIntervalSince(firstDate) / 86_400
        guard days >= 7 else { return nil }
        return (latest - first) / days
    }

    /// When the odometer is expected to reach the next service, from the last reading and the rate of driving.
    static func mileDue(lastDoneMiles: Double, intervalMiles: Double, odometer: Double, odometerDate: Date?,
                        milesPerDay: Double?, now: Date = Date()) -> Date? {
        guard intervalMiles > 0, odometer > 0 else { return nil }
        let from = odometerDate ?? now
        let remaining = lastDoneMiles + intervalMiles - odometer
        if remaining <= 0 { return from }
        let rate = (milesPerDay ?? 0) > 0 ? milesPerDay! : Mileage.defaultMilesPerDay
        return from.addingTimeInterval(remaining / rate * 86_400)
    }
}

/// Pure cost and lifespan math.
enum Cost {
    static let secondsPerYear = 365.25 * 86_400

    static func total(purchase: Double, spends: [Double]) -> Double {
        purchase + spends.reduce(0, +)
    }

    static func ageYears(since date: Date?, now: Date = Date()) -> Double? {
        guard let date else { return nil }
        return max(0, now.timeIntervalSince(date) / secondsPerYear)
    }

    /// Spread over at least one year, so a new thing doesn't show a huge yearly cost.
    static func perYear(total: Double, ageYears: Double?) -> Double? {
        guard let ageYears else { return nil }
        return total / max(ageYears, 1)
    }

    static func lifeFraction(ageYears: Double?, expectedYears: Double) -> Double? {
        guard let ageYears, expectedYears > 0 else { return nil }
        return min(ageYears / expectedYears, 1.5)
    }
}
