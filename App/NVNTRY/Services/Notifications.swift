import Foundation
import SwiftData
import UserNotifications

/// Local reminders only. Nothing leaves the phone.
@MainActor
enum Notifications {
    static let maxPending = 60
    nonisolated static let hour = 9

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func isAllowed() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    /// When to remind: 9 am on the due date, or, if that has passed (due today or overdue), the next
    /// 9 am. Overdue work gets one reminder, not a daily nag.
    nonisolated static func reminderDate(for due: Date, now: Date = Date(), calendar: Calendar = .current) -> Date {
        var parts = calendar.dateComponents([.year, .month, .day], from: due)
        parts.hour = hour
        let onDueDay = calendar.date(from: parts) ?? due
        if onDueDay > now { return onDueDay }
        var next = calendar.dateComponents([.year, .month, .day], from: now)
        next.hour = hour
        let todayAtNine = calendar.date(from: next) ?? now
        return todayAtNine > now ? todayAtNine : (calendar.date(byAdding: .day, value: 1, to: todayAtNine) ?? now)
    }

    static func reschedule(context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Upkeep>())) ?? []
        let calendar = Calendar.current
        let now = Date()
        let upcoming = all
            .filter { $0.isActive }
            .map { ($0, reminderDate(for: $0.nextDue, now: now, calendar: calendar)) }
            .sorted { $0.1 < $1.1 }
            .prefix(maxPending)

        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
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
