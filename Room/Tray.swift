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
  var empty = false
  var draft: StoneNote?
}

// The draft and archive move together in a single protected write.
public struct RoomRecord: Codable, Equatable, Sendable {
  private(set) var version = 3
  public var chair: Chair
  var tray = Tray()
  public init(chair: Chair = Chair()) { self.chair = chair }
  public var valid: Bool {
    version == 3 && (chair == Chair() || chair.valid) && (tray.draft?.valid ?? true)
  }
  mutating func keep(_ note: StoneNote, id: UUID, at date: Date) throws {
    switch note {
    case .writing(let text): try chair.leave(text, id: id, at: date)
    case .voice(let data): try chair.leave("", id: id, at: date, voice: data)
    }
    tray.draft = nil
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
