import Foundation

// A family room is a separate, deliberately small collection. Local RoomRecord data never enters it.
enum FamilyPolicy {
  static let container = "iCloud.com.evansasuboah.tenderwhile.dev"
  static let prefix = "Family-"
  static func accepts(zone: String) -> Bool {
    zone.hasPrefix(prefix) && UUID(uuidString: String(zone.dropFirst(prefix.count))) != nil
  }
  // A signature is a label chosen by the writer, never proof of ownership.
  static func signature(_ value: String?) -> String? {
    guard let value else { return nil }
    let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, name.count <= 32, name.utf8.count <= 160,
      name.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil,
      name.caseInsensitiveCompare("you") != .orderedSame,
      !name.contains("@")
    else { return nil }
    return name
  }

  static func credit(mine: Bool, signature value: String?, givenName: String?) -> String {
    if mine { return "Added by you" }
    let author = signature(value) ?? signature(givenName) ?? "a family member"
    return "Added by " + author
  }

  static func valid(text: String, photo: Data?) -> Bool {
    let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return (!words.isEmpty || photo != nil) && text.count <= 1500 && text.utf8.count <= 12000
      && (photo.map { (1...750000).contains($0.count) } ?? true)
  }
}

// Only these two shared choices travel over SharePlay, never a local place or a memory.
struct SharedSeat: Codable, Equatable, Sendable {
  var view: Habitat = .lake
  var candle = false
}
