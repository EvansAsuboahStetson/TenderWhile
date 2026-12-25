import Foundation
import ImageIO

struct Belonging: Codable, Equatable, Identifiable, Sendable {
  enum Spot: String, Codable, CaseIterable, Sendable {
    case table = "Side table"
    case sill = "Windowsill"
    case chair = "Chair"
    case rug = "Beside the chair"
    case wall = "Wall"
    case shelf = "Bookshelf"
  }
  enum Keepsake: String, Codable, CaseIterable, Sendable {
    case tea = "Cup of tea"
    case book = "Book"
    case flower = "Flower"
    case candle = "Candle"
    case glasses = "Glasses"
    case blanket = "Folded blanket"
    case card = "Handwritten card"
    case rosary = "Rosary"
  }
  enum Tint: String, Codable, CaseIterable, Sendable {
    case clay = "Clay"
    case sage = "Sage"
    case blue = "Blue"
    case honey = "Honey"
  }
  enum Source: Codable, Equatable, Sendable {
    case photo(Data)
    case keepsake(Keepsake)
  }
  let id: UUID
  var spot: Spot
  var source: Source
  var name = ""
  var story = ""
  var tint = Tint.clay
  var scale = 1.0
  var offset = 0.0
  // Missing in earlier saves. Preserve the original spot and offset for reset.
  var position: Position?
  var attachment: Spot?
  var rotation: Double?

  struct Position: Codable, Equatable, Sendable {
    let x: Double
    let y: Double

    // Leave room for the largest item at the edges of the seated view.
    static let horizontal = 270.0...1330.0
    static let vertical = 360.0...1880.0
    var valid: Bool { Self.horizontal.contains(x) && Self.vertical.contains(y) }
  }

  mutating func move(to point: CGPoint) {
    guard point.x.isFinite, point.y.isFinite else { return }
    attachment = nil
    position = Position(
      x: min(Position.horizontal.upperBound, max(Position.horizontal.lowerBound, point.x)),
      y: min(Position.vertical.upperBound, max(Position.vertical.lowerBound, point.y)))
  }

  func translated(by delta: CGSize, in size: CGSize) -> Self {
    guard size.width > 0, size.height > 0 else { return self }
    var result = self
    result.move(
      to: CGPoint(
        x: restingPoint.x + delta.width * 1344 / size.width,
        y: restingPoint.y + delta.height * 2688 / size.height))
    return result
  }

  // Bottom-centred coordinates in the chair texture. The hit area moves with the artwork.
  var anchor: CGPoint {
    if let position { return CGPoint(x: position.x, y: position.y) }
    let base: CGPoint
    switch spot {
    case .table: base = CGPoint(x: 1010, y: 1590)
    case .chair: base = CGPoint(x: 542, y: 1480)
    case .rug: base = CGPoint(x: 380, y: 1830)
    case .sill: base = CGPoint(x: 936, y: 1444)
    case .shelf: base = CGPoint(x: 270, y: 972)
    case .wall: base = CGPoint(x: 280, y: 656)
    }
    return CGPoint(x: base.x + offset * (spot == .chair ? 75 : 26), y: base.y)
  }

  var span: CGFloat {
    switch spot {
    case .table, .shelf, .sill: 138 * scale
    case .chair, .rug: 210 * scale
    case .wall: 168 * scale
    }
  }

  init(spot: Spot, source: Source) {
    id = UUID()
    self.spot = spot
    self.source = source
  }

  var title: String {
    let text = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if !text.isEmpty { return text }
    if case .keepsake(let kind) = source { return kind.rawValue }
    return "My belonging"
  }

  var valid: Bool {
    guard (-180...180).contains(rotation ?? 0), position?.valid != false,
      (0.65...1.2).contains(scale), (-1...1).contains(offset),
      name.count <= 60, name.utf8.count <= 512, story.count <= 2000, story.utf8.count <= 16000
    else { return false }
    if case .photo(let bytes) = source {
      guard (1...1_250_000).contains(bytes.count),
        let image = CGImageSourceCreateWithData(bytes as CFData, nil),
        CGImageSourceGetCount(image) == 1,
        let info = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any],
        let width = info[kCGImagePropertyPixelWidth] as? Int,
        let height = info[kCGImagePropertyPixelHeight] as? Int,
        (1...512).contains(width), (1...512).contains(height)
      else { return false }
    }
    return true
  }
}

extension RoomRecord {
  enum PlacementError: Error { case invalidOrOccupied }
  var things: [Belonging] { belongings ?? [] }
  var validThings: Bool {
    things.count <= Belonging.Spot.allCases.count
      && Set(things.map(\.spot)).count == things.count
      && Set(things.map(\.id)).count == things.count && things.allSatisfy(\.valid)
  }
  mutating func place(_ thing: Belonging) throws {
    guard thing.valid, !things.contains(where: { $0.spot == thing.spot && $0.id != thing.id })
    else { throw PlacementError.invalidOrOccupied }
    if let index = things.firstIndex(where: { $0.id == thing.id }) {
      belongings?[index] = thing
    } else {
      belongings = things + [thing]
    }
  }
  mutating func removeThing(_ id: UUID) {
    let remaining = things.filter { $0.id != id }
    belongings = remaining.isEmpty ? nil : remaining
  }
}
