import Foundation
import UserNotifications

@MainActor struct DayReminder {
  static let message = "Your room is here whenever you’re ready."
  let place: UUID
  private var id: String {
    #if DEBUG && targetEnvironment(simulator)
      if CommandLine.arguments.contains("-chairQA") {
        return place == PlaceBook.lake ? "day.study" : "day.study." + place.uuidString
      }
    #endif
    return PlaceBook.reminderID(place)
  }
  private var center: UNUserNotificationCenter { .current() }

  func cancel() {
    center.removePendingNotificationRequests(withIdentifiers: [id])
    center.removeDeliveredNotifications(withIdentifiers: [id])
  }

  func authorize() async throws -> Bool {
    try await center.requestAuthorization(options: [.alert])
  }

  func schedule(_ date: Date) async throws {
    guard date > Date() else { throw CocoaError(.fileWriteUnknown) }
    let content = UNMutableNotificationContent()
    content.body = Self.message
    content.sound = nil
    content.interruptionLevel = .passive
    var parts = MeaningfulDay.local.dateComponents(
      [.year, .month, .day, .hour, .minute], from: date)
    parts.calendar = MeaningfulDay.local
    let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
    guard trigger.nextTriggerDate() != nil else { throw CocoaError(.fileWriteUnknown) }
    try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
  }

  func pending() async -> Date? {
    let requests = await center.pendingNotificationRequests()
    return (requests.first { $0.identifier == id }?.trigger as? UNCalendarNotificationTrigger)?
      .nextTriggerDate()
  }
}
