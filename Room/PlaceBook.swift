import Foundation

public struct PlaceBook: Codable, Equatable, Sendable {
  public enum Opening: String, Codable, CaseIterable, Sendable {
    case resume = "Continue where I left off"
    case ask = "Ask me who I want to sit with"
    case mine = "Always open my space"
  }
  public static let lake = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
  public static let personal = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
  public var additional: [UUID] = []
  public var last = lake
  public var opening = Opening.resume
  public init() {}
  public var ids: [UUID] { [Self.lake] + additional + [Self.personal] }
  public var valid: Bool { ids.contains(last) && Set(ids).count == ids.count }
  public var start: UUID? {
    switch opening {
    case .resume: last
    case .ask: nil
    case .mine: Self.personal
    }
  }
  public static func reminderID(_ id: UUID) -> String {
    id == lake ? "day.once" : "day.once." + id.uuidString
  }
}

/// Used only until the first room opens. The reason for visiting stays in memory.
enum VisitIntention: String, CaseIterable {
  case someone, memory, myself, explore

  var destination: UUID { self == .myself ? PlaceBook.personal : PlaceBook.lake }
}
