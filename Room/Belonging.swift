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
    guard (0.65...1.2).contains(scale), (-1...1).contains(offset),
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
