import Foundation
import UserNotifications

@MainActor enum DayReminder {
  static let message = "Your room is here whenever you’re ready."
  private static var id: String {
    #if DEBUG && targetEnvironment(simulator)
      if CommandLine.arguments.contains("-chairQA") { return "day.study" }
    #endif
    return "day.once"
  }
  private static var center: UNUserNotificationCenter { .current() }

  static func cancel() {
    center.removePendingNotificationRequests(withIdentifiers: [id])
    center.removeDeliveredNotifications(withIdentifiers: [id])
  }

  static func authorize() async throws -> Bool {
    try await center.requestAuthorization(options: [.alert])
  }

  static func schedule(_ date: Date) async throws {
    guard date > Date() else { throw CocoaError(.fileWriteUnknown) }
    let content = UNMutableNotificationContent()
    content.body = message
    content.sound = nil
    content.interruptionLevel = .passive
    var parts = MeaningfulDay.local.dateComponents(
      [.year, .month, .day, .hour, .minute], from: date)
    parts.calendar = MeaningfulDay.local
    let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
    guard trigger.nextTriggerDate() != nil else { throw CocoaError(.fileWriteUnknown) }
    try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
  }

  static func pending() async -> Date? {
    let requests = await center.pendingNotificationRequests()
    return (requests.first { $0.identifier == id }?.trigger as? UNCalendarNotificationTrigger)?
      .nextTriggerDate()
  }
}
