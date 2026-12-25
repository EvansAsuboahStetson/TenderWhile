import Foundation

// A family room is a separate, deliberately small collection. Local RoomRecord data never enters it.
enum FamilyPolicy {
  static let container = "iCloud.com.evansasuboah.tenderwhile.dev"
  static let prefix = "Family-"
  static func accepts(zone: String) -> Bool {
    zone.hasPrefix(prefix) && UUID(uuidString: String(zone.dropFirst(prefix.count))) != nil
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
