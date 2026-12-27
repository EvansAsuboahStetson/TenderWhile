import Foundation
import Observation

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

  static func canDelete(owned: Bool, writable: Bool, mine: Bool) -> Bool {
    owned || (writable && mine)
  }

  static func needsDiscardConfirmation(words: String, hasPhoto: Bool, hasClip: Bool) -> Bool {
    hasPhoto || hasClip || !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  static func matchesRevision(expected: String?, current: String?) -> Bool {
    guard let expected, !expected.isEmpty else { return false }
    return expected == current
  }

  static func valid(text: String, photo: Data?, hasClip: Bool = false) -> Bool {
    let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return (!words.isEmpty || photo != nil || hasClip) && !(hasClip && photo != nil)
      && text.count <= 1500 && text.utf8.count <= 12000
      && (photo.map { (1...750000).contains($0.count) } ?? true)
  }
}

// Only these two shared choices travel over SharePlay, never a local place or a memory.
struct SharedSeat: Codable, Equatable, Sendable {
  var view: Habitat = .lake
  var candle = false
}

enum FamilyShelf: String, CaseIterable {
  case recent = "Recently added"
  case all = "Bookshelf"
  case photo = "Album"
  case note = "Desk"
  case audio = "Radio"
  case video = "Cinema"
  case stars = "Favourites"
  case anniversary = "On this day"
  static let destinations: [FamilyShelf] = [.photo, .note, .audio, .video, .all]
  var contents: String {
    switch self {
    case .photo: "Photos"
    case .note: "Notes"
    case .audio: "Audio"
    case .video: "Videos"
    case .all: "All memories"
    default: rawValue
    }
  }
  var contribution: String {
    switch self {
    case .photo: "Add a photo"
    case .note: "Write a note"
    case .audio: "Add a recording"
    case .video: "Add a video"
    default: "Leave a memory"
    }
  }
  var key: String { String(describing: self) }
  var icon: String {
    switch self {
    case .recent: "clock"
    case .all: "books.vertical.fill"
    case .photo: "photo.on.rectangle.angled"
    case .note: "envelope.fill"
    case .audio: "radio.fill"
    case .video: "movieclapper.fill"
    case .stars: "heart.fill"
    case .anniversary: "calendar"
    }
  }
}

struct FamilyIndexItem: Identifiable, Sendable {
  let id: String
  let author: String
  let date: Date?
  let kind: String

  func matches(_ shelf: FamilyShelf, favourites: Set<String>, today: Date, calendar: Calendar)
    -> Bool
  {
    switch shelf {
    case .all, .recent: return true
    case .stars: return favourites.contains(id)
    case .anniversary:
      guard let date, date < today else { return false }
      let past = calendar.dateComponents([.year, .month, .day], from: date)
      let now = calendar.dateComponents([.year, .month, .day], from: today)
      return past.year != now.year && past.month == now.month && past.day == now.day
    default: return kind == shelf.key
    }
  }
}

struct FamilyVolumes {
  static let size = 20
  let items: [FamilyIndexItem]
  var count: Int { (items.count + Self.size - 1) / Self.size }
  // The newest volume is shown first. Older volumes stay put as entries arrive.
  func volume(_ number: Int) -> ArraySlice<FamilyIndexItem> {
    guard number > 0, number <= count else { return [] }
    let end = items.count - (number - 1) * Self.size
    return items[max(0, end - Self.size)..<end]
  }
  init(
    _ newestFirst: [FamilyIndexItem], shelf: FamilyShelf, author: String? = nil,
    year: Int? = nil, favourites: Set<String> = [], today: Date = Date(),
    calendar: Calendar = .current
  ) {
    let filtered = newestFirst.lazy.filter { item in
      if let author, item.author != author { return false }
      if let year, item.date.map({ calendar.component(.year, from: $0) }) != year { return false }
      return item.matches(shelf, favourites: favourites, today: today, calendar: calendar)
    }
    items = Array(filtered.prefix(shelf == .recent ? 5 : newestFirst.count))
  }
}

// Keep the requested page and its volume together from the first presentation.
@Observable final class FamilyAlbumSelection: Identifiable {
  private(set) var ids: [String]
  var page: Int

  init?(_ ids: [String], at page: Int) {
    guard ids.indices.contains(page) else { return nil }
    self.ids = ids
    self.page = page
  }

  var current: String? { ids.indices.contains(page) ? ids[page] : nil }

  func reconcile(available: Set<String>) {
    let selected = current
    ids.removeAll { !available.contains($0) }
    page = selected.flatMap { ids.firstIndex(of: $0) } ?? 0
  }
}
