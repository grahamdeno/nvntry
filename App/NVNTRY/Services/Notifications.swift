import Foundation
import SwiftData
import UserNotifications

/// Local reminders only. Nothing leaves the phone.
@MainActor
enum Notifications {
    static let maxPending = 60

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func reschedule(context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Upkeep>())) ?? []
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let upcoming = all
            .filter { $0.item != nil && $0.item?.archivedAt == nil && $0.nextDue >= today }
            .sorted { $0.nextDue < $1.nextDue }
            .prefix(maxPending)

        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        for upkeep in upcoming {
            var when = calendar.dateComponents([.year, .month, .day], from: upkeep.nextDue)
            when.hour = 9
            let content = UNMutableNotificationContent()
            content.title = upkeep.title
            content.body = [upkeep.item?.name, upkeep.item?.homeSpace?.name]
                .compactMap { $0 }
                .joined(separator: " · ")
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            let request = UNNotificationRequest(identifier: upkeep.uid, content: content, trigger: trigger)
            center.add(request, withCompletionHandler: nil)
        }
    }
}
