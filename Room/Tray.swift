import Foundation

enum StoneNote: Codable, Equatable, Sendable {
  case writing(String)
  case voice(Data)
  var valid: Bool {
    switch self {
    case .writing(let text): return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    case .voice(let bytes): return (1...1_000_000).contains(bytes.count)
    }
  }
}
struct Tray: Codable, Equatable, Sendable {
  private(set) var empty = false
  private(set) var entries: [UnsentWords] = []
  var draft: StoneNote?
  init() {}
  mutating func discardDraft() { draft = nil }
  mutating func throwAway() {
    self = Tray()
    empty = true
  }
  mutating func bringStone() {
    guard empty else { return }
    // Only a v3 draft may still be present. The UI explicitly asks to recover
    // that previous stone. A confirmed removal always clears the draft.
    empty = false
  }
  func deletionWarning() -> String {
    let audio = entries.filter { $0.voice != nil }.count
    let notes = entries.count - audio
    var items = [String]()
    if notes > 0 { items.append(notes == 1 ? "1 note" : "\(notes) notes") }
    if audio > 0 { items.append(audio == 1 ? "1 recording" : "\(audio) recordings") }
    if draft != nil { items.append("the draft") }
    guard !items.isEmpty else {
      return "The tray will stay empty. Everything on the chair will stay."
    }
    return "This moves "
      + items.formatted(.list(type: .and))
      + " to Recently Deleted. Everything on the chair will stay."
  }
  var valid: Bool {
    (!empty || entries.isEmpty) && (draft?.valid ?? true) && entries.allSatisfy(\.valid)
      && Set(entries.map(\.id)).count == entries.count
  }
  mutating func remove(_ id: UUID) { entries.removeAll { $0.id == id } }
  private enum Failure: Error { case invalidEntry }
  fileprivate mutating func keep(_ entry: UnsentWords) throws {
    guard !empty, entry.valid, !entries.contains(where: { $0.id == entry.id }) else {
      throw Failure.invalidEntry
    }
    entries.insert(entry, at: 0)
    draft = nil
  }
}

public struct RoomRecord: Codable, Equatable, Sendable {
  private(set) var version = 8
  var belongings: [Belonging]?
  public func upgraded() -> Self {
    var result = self
    if (4...7).contains(version) { result.version = 8 }
    return result
  }
  public var chair: Chair
  var tray = Tray()
  public init(chair: Chair = Chair()) { self.chair = chair }
  // A previous release allowed a draft to remain after throwing. Only an
  // explicit recovery can reconnect it to a stone.
  public static func previous(_ data: Data) throws -> Self {
    struct Legacy: Decodable {
      struct OldTray: Decodable {
        let empty: Bool
        let draft: StoneNote?
      }
      let chair: Chair
      let tray: OldTray
    }
    let old = try JSONDecoder().decode(Legacy.self, from: data)
    var result = Self(chair: old.chair)
    if old.tray.empty { result.tray.throwAway() }
    result.tray.draft = old.tray.draft
    return result
  }
  public var valid: Bool {
    version == 8 && validThings && (chair == Chair() || chair.valid) && tray.valid
  }
  mutating func keep(_ note: StoneNote, id: UUID, at date: Date) throws {
    switch note {
    case .writing(let text): try tray.keep(UnsentWords(id: id, date: date, text: text))
    case .voice(let bytes): try tray.keep(UnsentWords(id: id, date: date, text: "", voice: bytes))
    }
  }
}

enum TrayMotion {
  static let duration = 1.65
  // Fast departure, momentary standstill at the lip, easing into the hollow.
  static func travel(_ fraction: Double) -> Double {
    let t = min(1, max(0, fraction))
    if t < 0.38 { return sin(.pi * 0.5 * t / 0.38) }
    return 0.5 + 0.5 * cos(.pi * (t - 0.38) / 0.62)
  }
}

public struct RemovedMemories: Codable, Sendable {
  let chair: Chair
  let writing: [UUID: [Int: String]]
  let entries: [UnsentWords]
  let draft: StoneNote?
  let belongings: [Belonging]?
  public var label: String {
    if belongings?.isEmpty == false { return "Belonging" }
    if chair != Chair() {
      if chair.hasChosenSeat { return "Chair details and memories" }
      if !chair.sheets.isEmpty { return "Photographs" }
      if chair.day != nil { return "Meaningful date" }
      return chair.words.first?.voice == nil ? "Letter" : "Voice note"
    }
    if !writing.isEmpty { return "Writing on a print" }
    return entries.isEmpty ? "Stone draft" : "Stone entries"
  }
  public init?(before: RoomRecord, after: RoomRecord) {
    guard before.valid, after.valid else { return nil }
    let kept = Set(after.things.map(\.id))
    belongings = before.things.filter { !kept.contains($0.id) }
    chair = after.chair.removed(from: before.chair)
    writing = after.chair.removedWriting(from: before.chair)
    let ids = Set(after.tray.entries.map(\.id))
    entries = before.tray.entries.filter { !ids.contains($0.id) }
    // Keeping a draft converts it into a saved entry.
    draft =
      after.tray.draft == nil && after.tray.entries.count <= before.tray.entries.count
      ? before.tray.draft : nil
    if belongings?.isEmpty != false && chair == Chair() && writing.isEmpty && entries.isEmpty
      && draft == nil
    {
      return nil
    }
  }

  public func restoring(into original: RoomRecord) throws -> RoomRecord {
    var result = original
    result.belongings = (result.belongings ?? []) + (belongings ?? [])
    if result.things.isEmpty { result.belongings = nil }
    try result.chair.restore(chair, writing: writing)
    try result.tray.restore(entries, draft: draft)
    guard result.valid else { throw CocoaError(.fileWriteFileExists) }
    return result
  }
}

extension Tray {
  fileprivate mutating func restore(_ saved: [UnsentWords], draft previous: StoneNote?) throws {
    guard !saved.isEmpty || previous != nil else { return }
    guard previous == nil || draft == nil else { throw Failure.invalidEntry }
    empty = false
    entries += saved
    if let previous { draft = previous }
  }
}
