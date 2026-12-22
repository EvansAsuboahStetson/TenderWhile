import Foundation

struct MeaningfulDay: Codable, Equatable, Sendable {
  enum Kind: String, Codable, CaseIterable {
    case birthday = "Birthday"
    case anniversary = "Anniversary"
    case special = "A special day"
    case custom = "Choose your own"
  }
  enum Timing: String, Codable, CaseIterable {
    case before = "The evening before"
    case onDay = "On the day"
    case custom = "Choose a time"
    case none = "Just remember the date"
  }
  var kind = Kind.birthday
  var title = ""
  var timing = Timing.none
  var minute = 19 * 60
  private(set) var year, month, day: Int

  static var local: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .autoupdatingCurrent
    return calendar
  }

  init(_ date: Date, calendar: Calendar) {
    year = calendar.component(.year, from: date)
    month = calendar.component(.month, from: date)
    day = calendar.component(.day, from: date)
  }

  func date(_ calendar: Calendar) -> Date? {
    let parts = DateComponents(year: year, month: month, day: day, hour: 12)
    guard parts.isValidDate(in: calendar) else { return nil }
    return calendar.date(from: parts)
  }

  var valid: Bool {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0)!
    return (1...9999).contains(year) && (1...12).contains(month) && (1...31).contains(day)
      && date(utc) != nil && (0..<1440).contains(minute) && title.count <= 60
      && title.utf8.count <= 1024
      && (kind != .custom || !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
  }

  func delivery(_ calendar: Calendar) -> Date? {
    guard timing != .none, let noon = date(calendar),
      let target = calendar.date(byAdding: .day, value: timing == .before ? -1 : 0, to: noon)
    else { return nil }
    var parts = calendar.dateComponents([.year, .month, .day], from: target)
    let time = timing == .custom ? minute : 19 * 60
    parts.hour = time / 60
    parts.minute = time % 60
    guard parts.isValidDate(in: calendar), let result = calendar.date(from: parts)
    else { return nil }
    return result
  }
}
