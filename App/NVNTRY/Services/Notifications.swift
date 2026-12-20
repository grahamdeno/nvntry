import Foundation
import SwiftData
import UserNotifications

/// Local reminders only. Nothing leaves the phone.
@MainActor
enum Notifications {
    static let maxPending = 60
    nonisolated static var hour: Int { ReminderPreferences.hour }
    nonisolated static var minute: Int { ReminderPreferences.minute }

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    static func isAllowed() async -> Bool {
        let status = await authorizationStatus()
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    /// When to remind: the chosen time on the due date, or, if that has passed (due today or overdue),
    /// the next occurrence of that time. Overdue work gets one reminder, not a daily nag.
    nonisolated static func reminderDate(for due: Date, now: Date = Date(), calendar: Calendar = .current,
                                         hour: Int = Notifications.hour, minute: Int = Notifications.minute) -> Date {
        var parts = calendar.dateComponents([.year, .month, .day], from: due)
        parts.hour = ReminderPreferences.clampedHour(hour)
        parts.minute = ReminderPreferences.clampedMinute(minute)
        let onDueDay = calendar.date(from: parts) ?? due
        if onDueDay > now { return onDueDay }
        var next = calendar.dateComponents([.year, .month, .day], from: now)
        next.hour = ReminderPreferences.clampedHour(hour)
        next.minute = ReminderPreferences.clampedMinute(minute)
        let todayAtTime = calendar.date(from: next) ?? now
        return todayAtTime > now ? todayAtTime : (calendar.date(byAdding: .day, value: 1, to: todayAtTime) ?? now)
    }

    static func reschedule(context: ModelContext) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard ReminderPreferences.enabled else { return }

        let all = (try? context.fetch(FetchDescriptor<Upkeep>())) ?? []
        let calendar = Calendar.current
        let now = Date()
        let upcoming = all
            .filter { $0.isActive }
            .map { ($0, reminderDate(for: $0.nextDue, now: now, calendar: calendar)) }
            .sorted { $0.1 < $1.1 }
            .prefix(maxPending)

        for (upkeep, when) in upcoming {
            let content = UNMutableNotificationContent()
            content.title = upkeep.title
            content.body = [upkeep.item?.name, upkeep.item?.homeSpace?.name]
                .compactMap { $0 }
                .joined(separator: " · ")
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: when)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let request = UNNotificationRequest(identifier: upkeep.uid, content: content, trigger: trigger)
            center.add(request, withCompletionHandler: nil)
        }
    }
}
