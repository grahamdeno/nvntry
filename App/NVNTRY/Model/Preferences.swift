import Foundation
import SwiftUI

/// Light, dark, or follow the iPhone. Stored in UserDefaults, not in the home's records.
enum AppearancePreference: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let key = "appearanceMode"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    /// `nil` means follow the iPhone, which is what `.preferredColorScheme` expects.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    static func resolved(_ raw: String?) -> AppearancePreference {
        AppearancePreference(rawValue: raw ?? "") ?? .system
    }

    static var current: AppearancePreference {
        resolved(UserDefaults.standard.string(forKey: key))
    }
}

/// Miles or kilometers for display and entry. Stored odometer and interval numbers stay in miles.
enum DistanceUnit: String, CaseIterable, Identifiable {
    case miles
    case kilometers

    static let key = "distanceUnit"
    /// Exact international mile, so a round-trip stays stable.
    static let kilometersPerMile = 1.609344

    var id: String { rawValue }

    var label: String {
        switch self {
        case .miles: return "Miles"
        case .kilometers: return "Kilometers"
        }
    }

    var shortLabel: String {
        switch self {
        case .miles: return "mi"
        case .kilometers: return "km"
        }
    }

    var entryPrompt: String {
        switch self {
        case .miles: return "Miles"
        case .kilometers: return "Kilometers"
        }
    }

    static func resolved(_ raw: String?) -> DistanceUnit {
        DistanceUnit(rawValue: raw ?? "") ?? .miles
    }

    static var current: DistanceUnit {
        resolved(UserDefaults.standard.string(forKey: key))
    }

    func displayValue(fromMiles miles: Double) -> Double {
        switch self {
        case .miles: return miles
        case .kilometers: return miles * Self.kilometersPerMile
        }
    }

    func miles(fromDisplay value: Double) -> Double {
        switch self {
        case .miles: return value
        case .kilometers: return value / Self.kilometersPerMile
        }
    }

    /// Whole units, matching the existing "12,000 mi" style.
    func format(miles: Double) -> String {
        "\(Int(displayValue(fromMiles: miles).rounded()).formatted()) \(shortLabel)"
    }

    func formatPerYear(milesPerDay: Double) -> String {
        "About \(Int((displayValue(fromMiles: milesPerDay) * 365).rounded()).formatted()) \(shortLabel) a year"
    }
}

/// Reminder timing the app already uses: a due-soon window, a time of day, and whether to schedule.
enum ReminderPreferences {
    static let enabledKey = "remindersEnabled"
    static let soonDaysKey = "dueSoonLeadDays"
    static let hourKey = "reminderHour"
    static let minuteKey = "reminderMinute"

    static let defaultEnabled = true
    static let defaultSoonDays = 14
    static let defaultHour = 9
    static let defaultMinute = 0
    static let soonDayChoices = [7, 14, 30]

    static func clampedSoonDays(_ value: Int) -> Int {
        min(max(value, 1), 90)
    }

    static func clampedHour(_ value: Int) -> Int {
        min(max(value, 0), 23)
    }

    static func clampedMinute(_ value: Int) -> Int {
        min(max(value, 0), 59)
    }

    static var enabled: Bool {
        if UserDefaults.standard.object(forKey: enabledKey) == nil { return defaultEnabled }
        return UserDefaults.standard.bool(forKey: enabledKey)
    }

    static var soonDays: Int {
        let stored = UserDefaults.standard.object(forKey: soonDaysKey) as? Int
        return clampedSoonDays(stored ?? defaultSoonDays)
    }

    static var hour: Int {
        let stored = UserDefaults.standard.object(forKey: hourKey) as? Int
        return clampedHour(stored ?? defaultHour)
    }

    static var minute: Int {
        let stored = UserDefaults.standard.object(forKey: minuteKey) as? Int
        return clampedMinute(stored ?? defaultMinute)
    }

    /// A Date whose hour and minute match the saved reminder time, for a wheel picker.
    static func timeOfDay(hour: Int = hour, minute: Int = minute, calendar: Calendar = .current) -> Date {
        var parts = calendar.dateComponents([.year, .month, .day], from: Date())
        parts.hour = clampedHour(hour)
        parts.minute = clampedMinute(minute)
        return calendar.date(from: parts) ?? Date()
    }
}

enum AppVersion {
    static var marketing: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    }
}
