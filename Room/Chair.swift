import Foundation

public struct Chair: Codable, Equatable, Sendable {
  var name = ""
  var photo: Data?
  public var normalized: Chair {
    Chair(name: name.trimmingCharacters(in: .whitespacesAndNewlines), photo: photo)
  }
  public var valid: Bool {
    normalized != Chair() && name.count <= 40 && name.utf8.count <= 1024
      && (photo.map { (1...1_250_000).contains($0.count) } ?? true)
  }
}
protocol ChairStore {
  func read() throws -> Chair?
  func save(_ chair: Chair) throws
  func erase() throws
}
