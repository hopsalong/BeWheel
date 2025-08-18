import Foundation
import UserNotifications

final class NotificationManager: NSObject {
    static let shared = NotificationManager()
    private override init() {}

    // Ask permission if needed (unchanged)
    func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            do { return try await center.requestAuthorization(options: [.alert, .sound, .badge]) }
            catch { return false }
        case .denied: return false
        default: return true
        }
    }

    /// Schedule one random reminder per day for `daysAhead` days,
    /// within [startMinute, endMinute) window (minutes since midnight, local time).
    /// Example: 17:00 → 1020, 21:00 → 1260.
    func scheduleRandomDailyReminders(startMinute: Int,
                                      endMinute: Int,
                                      daysAhead: Int = 14) async {
        let center = UNUserNotificationCenter.current()

        // Clear previous spin reminders
        let pending = await center.pendingNotificationRequests()
        let idsToRemove = pending.filter { $0.identifier.hasPrefix("spin-reminder-") }.map { $0.identifier }
        if !idsToRemove.isEmpty { center.removePendingNotificationRequests(withIdentifiers: idsToRemove) }

        // Guard the window
        guard endMinute > startMinute else { return }                // invalid window
        guard endMinute - startMinute >= 5 else { return }           // require at least 5 minutes

        let cal = Calendar.current
        let now = Date()

        for offset in 0..<daysAhead {
            guard let day = cal.date(byAdding: .day, value: offset, to: now) else { continue }
            let ymd = cal.dateComponents([.year, .month, .day], from: day)

            // Pick a random minute in [start, end)
            let chosen = Int.random(in: startMinute..<endMinute)
            let hour = chosen / 60
            let minute = chosen % 60

            var dateComps = DateComponents()
            dateComps.year = ymd.year
            dateComps.month = ymd.month
            dateComps.day = ymd.day
            dateComps.hour = hour
            dateComps.minute = minute

            if let fireDate = cal.date(from: dateComps), fireDate > now {
                let content = UNMutableNotificationContent()
                content.title = "Spin the Wheel 🎡"
                content.body  = "Time to pick tonight’s activity!"
                content.sound = .default

                let trigger = UNCalendarNotificationTrigger(dateMatching: dateComps, repeats: false)
                let id = "spin-reminder-\(formattedID(from: fireDate))"
                let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)

                if #available(iOS 17.0, *) {
                    do { try await center.add(request) }
                    catch { print("Failed to schedule \(id): \(error)") }
                } else {
                    center.add(request) { error in
                        if let error { print("Failed to schedule \(id): \(error)") }
                    }
                }
            }
        }
    }

    func cancelAllSpinReminders() {
        Task {
            let center = UNUserNotificationCenter.current()
            let pending = await center.pendingNotificationRequests()
            let ids = pending.filter { $0.identifier.hasPrefix("spin-reminder-") }.map { $0.identifier }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    private func formattedID(from date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyyMMdd-HHmm"
        return f.string(from: date)
    }
}
