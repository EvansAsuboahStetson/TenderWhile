import Foundation

struct UnsentWords: Codable, Equatable, Identifiable, Sendable {
  let id: UUID
  let date: Date
  let text: String
  var voice: Data?
  var valid: Bool {
    if let voice { return text.isEmpty && StoneNote.voice(voice).valid }
    return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }
}

struct MemorySheet: Codable, Hashable, Identifiable, Sendable {
  let id: UUID
  let date: Date
  let prints: [Data]
  // Print order is immutable. Older sheets have no backs.
  fileprivate var backs: [Int: String]?
  func back(_ index: Int) -> String { backs?[index] ?? "" }
  var valid: Bool {
    if let backs {
      guard
        backs.allSatisfy({
          prints.indices.contains($0.key) && !$0.value.isEmpty && $0.value.count <= 500
            && $0.value.utf8.count <= 8192
        })
      else { return false }
    }
    return (1...4).contains(prints.count)
      && prints.allSatisfy { (1...1_250_000).contains($0.count) }
  }
}

public struct Chair: Codable, Equatable, Sendable {
  // Absent on existing records. This choice has no visual representation.
  private enum Choice: String, Codable, Sendable { case unnamed }
  private var choice: Choice?
  var hasChosenSeat: Bool { isUnnamed || !name.isEmpty || photo != nil }
  var isUnnamed: Bool { choice == .unnamed }
  static var unnamed: Chair {
    var value = Chair()
    value.choice = .unnamed
    return value
  }
  var day: MeaningfulDay?
  var name = ""
  var photo: Data?
  private(set) var words: [UnsentWords] = []
  // Only a reference. Legacy entries stay in the drawer until explicitly opened.
  private(set) var paperID: UUID?
  private var collection: [MemorySheet]?
  private var sheetID: UUID?
  var sheets: [MemorySheet] { collection ?? [] }
  var tableSheet: MemorySheet? {
    guard let sheetID else { return nil }
    return sheets.first { $0.id == sheetID }
  }
  var hasKeepsakes: Bool { !words.isEmpty || !sheets.isEmpty }
  func deletionWarning() -> String {
    var items = [String]()
    func add(_ count: Int, _ noun: String) {
      if count > 0 { items.append(count == 1 ? "1 \(noun)" : "\(count) \(noun)s") }
    }
    if !name.isEmpty { items.append("the name") }
    if photo != nil { items.append("the portrait") }
    if let day {
      items.append("the date")
      if day.timing != .none { items.append("the reminder") }
    }
    let recordings = words.filter { $0.voice != nil }.count
    add(words.count - recordings, "letter")
    add(recordings, "recording")
    add(sheets.reduce(0) { $0 + $1.prints.count }, "print")
    add(sheets.reduce(0) { $0 + ($1.backs?.count ?? 0) }, "inscription")
    return "This moves " + items.formatted(.list(type: .and))
      + " to Recently Deleted. Everything with the stone will stay."
  }
  mutating func putAway() {
    paperID = nil
    sheetID = nil
  }
  mutating func bring(_ prints: [Data], id: UUID, at date: Date, onTable: Bool) throws {
    let sheet = MemorySheet(id: id, date: date, prints: prints)
    guard sheet.valid, !sheets.contains(where: { $0.id == id }) else { throw Failure.invalid }
    collection = [sheet] + sheets
    if onTable { try display(id) }
  }
  mutating func inscribe(_ text: String, sheet id: UUID, index: Int) throws {
    guard let i = sheets.firstIndex(where: { $0.id == id }),
      sheets[i].prints.indices.contains(index)
    else { throw Failure.invalid }
    var sheet = sheets[i]
    var backs = sheet.backs ?? [:]
    let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
    backs[index] = clean.isEmpty ? nil : clean
    sheet.backs = backs.isEmpty ? nil : backs
    guard sheet.valid else { throw Failure.invalid }
    collection?[i] = sheet
  }
  mutating func display(_ id: UUID) throws {
    guard sheets.contains(where: { $0.id == id }) else { throw Failure.invalid }
    paperID = nil
    sheetID = id
  }
  mutating func removeSheet(_ id: UUID) {
    if sheetID == id { putAway() }
    collection?.removeAll { $0.id == id }
    if collection?.isEmpty == true { collection = nil }
  }
  public init(name: String = "", photo: Data? = nil) {
    self.name = name
    self.photo = photo
  }
  var details: Chair { Chair(name: name, photo: photo) }
  func withDetails(_ details: Chair) -> Chair {
    var copy = self
    copy.choice = details.choice
    copy.name = details.name
    copy.photo = details.photo
    return copy
  }
  private enum Failure: Error { case invalid }
  mutating func leave(
    _ text: String, id: UUID, at date: Date, voice: Data? = nil, onTable: Bool = false
  ) throws {
    let entry = UnsentWords(id: id, date: date, text: text, voice: voice)
    guard entry.valid, !onTable || voice == nil, !words.contains(where: { $0.id == id }) else {
      throw Failure.invalid
    }
    words.insert(entry, at: 0)
    if onTable {
      sheetID = nil
      paperID = id
    }
  }
  mutating func remove(_ id: UUID) {
    if paperID == id { putAway() }
    words.removeAll { $0.id == id }
  }
  public var normalized: Chair {
    var copy = self
    copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    return copy
  }
  public var valid: Bool {
    guard day?.valid != false, sheets.allSatisfy(\.valid),
      Set(sheets.map(\.id)).count == sheets.count,
      collection?.isEmpty != true
    else { return false }
    if sheetID != nil && (tableSheet == nil || paperID != nil) { return false }
    if let paperID, !words.contains(where: { $0.id == paperID && $0.voice == nil }) { return false }
    return normalized != Chair() && words.allSatisfy(\.valid)
      && Set(words.map(\.id)).count == words.count
      && name.count <= 40 && name.utf8.count <= 1024
      && (photo.map { (1...1_250_000).contains($0.count) } ?? true)
  }
}
protocol ChairStore {
  func room() throws -> RoomRecord
  func write(_ value: RoomRecord) throws
  func erase() throws
}

extension Chair {
  // Keep only removed material. A deletion must not retain copies of unrelated memories.
  func removed(from old: Chair) -> Chair {
    var delta = Chair()
    if name.isEmpty { delta.name = old.name }
    if photo == nil { delta.photo = old.photo }
    if day == nil { delta.day = old.day }
    if !hasChosenSeat && old.isUnnamed { delta.choice = old.choice }
    let ids = Set(words.map(\.id))
    delta.words = old.words.filter { !ids.contains($0.id) }
    let current = Dictionary(uniqueKeysWithValues: sheets.map { ($0.id, $0) })
    let removed = old.sheets.filter { current[$0.id] == nil }
    delta.collection = removed.isEmpty ? nil : removed
    return delta
  }

  func removedWriting(from old: Chair) -> [UUID: [Int: String]] {
    var removed = [UUID: [Int: String]]()
    let current = Dictionary(uniqueKeysWithValues: sheets.map { ($0.id, $0) })
    for sheet in old.sheets {
      guard let next = current[sheet.id], let backs = sheet.backs else { continue }
      for (index, text) in backs where next.back(index).isEmpty {
        removed[sheet.id, default: [:]][index] = text
      }
    }
    return removed
  }

  mutating func restore(_ delta: Chair, writing: [UUID: [Int: String]]) throws {
    guard delta.name.isEmpty || name.isEmpty, delta.photo == nil || photo == nil,
      delta.day == nil || day == nil, !delta.isUnnamed || !hasChosenSeat
    else { throw Failure.invalid }
    if !delta.name.isEmpty { name = delta.name }
    if let image = delta.photo { photo = image }
    if let date = delta.day { day = date }
    if delta.isUnnamed { choice = delta.choice }
    if !name.isEmpty || photo != nil { choice = nil }
    words += delta.words
    if !delta.sheets.isEmpty { collection = sheets + delta.sheets }
    for (id, backs) in writing {
      for (index, text) in backs {
        guard let sheet = sheets.first(where: { $0.id == id }), sheet.back(index).isEmpty else {
          throw Failure.invalid
        }
        try inscribe(text, sheet: id, index: index)
      }
    }
  }
}
