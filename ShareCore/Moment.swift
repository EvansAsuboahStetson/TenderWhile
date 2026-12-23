import Foundation

public struct Destination: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public let label: String
  public init(id: UUID, label: String) {
    self.id = id
    self.label = label
  }
}

public struct Moment: Identifiable, Codable, Equatable, Sendable {
  public static let maxBytes = 512 * 1024
  public enum Content: Codable, Equatable, Sendable {
    case thought(String)
    case photo(Data)
    public var valid: Bool {
      switch self {
      case .thought(let text):
        return text.utf8.count <= 16000 && text.count <= 1000
          && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      case .photo(let bytes): return !bytes.isEmpty && bytes.count <= Moment.maxBytes
      }
    }
  }
  public let id: UUID
  public let place: UUID
  public let date: Date
  public let content: Content
  // Optional fields keep envelopes from the first release readable.
  public var unfinished: Bool?
  public var words: String?
  public var voice: Data?
  public static let voiceLimit = 800_000
  public var valid: Bool {
    content.valid && (words.map { Content.thought($0).valid } ?? true)
      && (voice.map { !$0.isEmpty && $0.count <= Self.voiceLimit } ?? true)
  }
  public init(id: UUID, place: UUID, date: Date, content: Content) {
    self.id = id
    self.place = place
    self.date = date
    self.content = content
  }
}
