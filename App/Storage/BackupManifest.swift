import Foundation

#if SWIFT_PACKAGE
  import Room
#endif

// Keep source URLs out of the wire format. The exporter must hold a stable snapshot.
struct BackupPlan {
  let files: [MemoryFile]
  let manifest: BackupManifest

  init(places: [UUID], files: [MemoryFile], created: Date, appVersion: String) throws {
    self.files = files
    manifest = try BackupManifest(
      created: created, appVersion: appVersion, places: places,
      entries: files.map(BackupManifest.Entry.init))
  }
}

struct BackupManifest: Equatable, Sendable {
  static let limit = 16 * 1024 * 1024
  enum Failure: Error, Equatable {
    case invalid
    case unsupportedVersion(Int)
    case tooLarge
  }

  struct Entry: Codable, Equatable, Sendable {
    let kind: MemoryFile.Kind
    let place: UUID?
    let bytes: Int
    let id: UUID?
    let format: String?
    let date: Double?
    let state: Envelope.State?

    fileprivate init(_ file: MemoryFile) {
      kind = file.kind
      place = file.place
      bytes = file.bytes
      switch file.detail {
      case .record(let record, let ext):
        id = record
        format = ext
        date = nil
        state = nil
      case .envelope(let envelope):
        id = envelope.id
        format = nil
        date = envelope.date.timeIntervalSinceReferenceDate
        state = envelope.state
      case nil:
        id = nil
        format = nil
        date = nil
        state = nil
      }
    }
  }

  private struct Header: Decodable {
    let format: String
    let version: Int
  }

  private struct Document: Codable, Equatable, Sendable {
    let format: String
    let version: Int
    let created: Double
    let appVersion: String
    let places: [UUID]
    let entries: [Entry]
  }

  private let document: Document
  let payloadBytes: Int
  var entries: [Entry] { document.entries }
  var places: [UUID] { document.places }
  var created: Date { Date(timeIntervalSince1970: document.created) }
  var appVersion: String { document.appVersion }

  fileprivate init(created: Date, appVersion: String, places: [UUID], entries: [Entry]) throws {
    try self.init(
      Document(
        format: "TenderWhile", version: 1, created: created.timeIntervalSince1970,
        appVersion: appVersion, places: places, entries: entries))
  }

  func encoded() throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let data = try encoder.encode(document)
    guard data.count <= Self.limit else { throw Failure.tooLarge }
    return data
  }

  static func read(_ data: Data) throws -> Self {
    guard data.count <= limit else { throw Failure.tooLarge }
    let decoder = JSONDecoder()
    let header = try decoder.decode(Header.self, from: data)
    guard header.format == "TenderWhile" else { throw Failure.invalid }
    guard header.version == 1 else { throw Failure.unsupportedVersion(header.version) }
    return try Self(decoder.decode(Document.self, from: data))
  }

  func checkPayloadLength(_ length: Int) throws {
    guard length == payloadBytes else { throw Failure.invalid }
  }

  private struct Key: Hashable {
    let kind: MemoryFile.Kind
    let place: UUID?
    let id: UUID?
  }

  private init(_ value: Document) throws {
    let owners = Set(value.places)
    guard value.created.isFinite, !value.appVersion.isEmpty, value.appVersion.utf8.count <= 64,
      owners.count == value.places.count, value.places.first == PlaceBook.lake,
      value.places.last == PlaceBook.personal
    else { throw Failure.invalid }

    var seen = Set<Key>()
    var requiredAudio = Set<Key>()
    var actualAudio = Set<Key>()
    var total = 0
    for entry in value.entries {
      let key = Key(kind: entry.kind, place: entry.place, id: entry.id)
      let (sum, overflow) = total.addingReportingOverflow(entry.bytes)
      guard entry.bytes > 0, !overflow, seen.insert(key).inserted else { throw Failure.invalid }
      total = sum
      if entry.kind == .places {
        guard entry.place == nil else { throw Failure.invalid }
      } else {
        guard let place = entry.place, owners.contains(place) else { throw Failure.invalid }
      }
      if entry.kind != .envelope && (entry.date != nil || entry.state != nil) {
        throw Failure.invalid
      }
      if entry.kind != .sleeve && entry.format != nil { throw Failure.invalid }
      switch entry.kind {
      case .places, .room, .preferences, .visited:
        guard entry.id == nil, entry.kind != .visited || entry.place == PlaceBook.personal else {
          throw Failure.invalid
        }
      case .envelope:
        guard entry.id != nil, entry.date?.isFinite == true, entry.state != nil else {
          throw Failure.invalid
        }
      case .sleeve:
        guard let id = entry.id else { throw Failure.invalid }
        if let ext = entry.format {
          guard RoomSong.formats.contains(ext), id != RoomSong.included.id else {
            throw Failure.invalid
          }
          requiredAudio.insert(Key(kind: .audio, place: entry.place, id: id))
        }
      case .audio:
        guard entry.id != nil, entry.bytes <= RoomSong.maxSize else { throw Failure.invalid }
        actualAudio.insert(key)
      }
    }
    guard requiredAudio == actualAudio,
      value.places.count == 2 || seen.contains(Key(kind: .places, place: nil, id: nil))
    else { throw Failure.invalid }
    document = value
    payloadBytes = total
  }
}

// Inner framing only. The future encrypted container must protect both header and payload.
extension BackupManifest {
  func framedHeader() throws -> Data {
    let index = try encoded()
    var count = UInt32(index.count).bigEndian
    var header = withUnsafeBytes(of: &count) { Data($0) }
    header.append(index)
    guard payloadBytes <= Int.max - header.count else { throw Failure.tooLarge }
    return header
  }

  static func indexLength(_ prefix: Data) throws -> Int {
    guard prefix.count == 4 else { throw Failure.invalid }
    let length = prefix.reduce(0) { ($0 << 8) | Int($1) }
    guard length > 0 else { throw Failure.invalid }
    guard length <= limit else { throw Failure.tooLarge }
    return length
  }

  static func readHeader(_ header: Data, archiveBytes: Int) throws -> Self {
    let count = try indexLength(header.prefix(4))
    guard header.count == 4 + count, archiveBytes >= header.count else { throw Failure.invalid }
    let result = try read(header.dropFirst(4))
    try result.checkPayloadLength(archiveBytes - header.count)
    return result
  }
}

// Compare identities only. No place names or memory contents enter the review.
extension BackupManifest {
  func placesMissingFromBackup(current: [UUID]) -> Int {
    Set(current).subtracting(places).count
  }
}
