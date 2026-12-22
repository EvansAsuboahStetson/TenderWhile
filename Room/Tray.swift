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
  func deletionWarning(includingDraft: Bool = false) -> String {
    let audio = entries.filter { $0.voice != nil }.count
    let notes = entries.count - audio
    var items = [String]()
    if notes > 0 { items.append(notes == 1 ? "1 note" : "\(notes) notes") }
    if audio > 0 { items.append(audio == 1 ? "1 recording" : "\(audio) recordings") }
    if draft != nil || includingDraft { items.append("the draft") }
    guard !items.isEmpty else {
      return "The tray will stay empty. Everything on the chair will stay."
    }
    return "This will permanently delete "
      + items.formatted(.list(type: .and))
      + " from this phone. This can’t be undone. Everything on the chair will stay."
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
  private(set) var version = 6
  public func upgraded() -> Self {
    var result = self
    if version == 4 || version == 5 { result.version = 6 }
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
    version == 6 && (chair == Chair() || chair.valid) && tray.valid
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
