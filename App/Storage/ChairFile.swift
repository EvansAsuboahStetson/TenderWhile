import Foundation

#if SWIFT_PACKAGE
  import Room
#endif

struct ChairFile {
  let directory: URL
  private var file: URL { directory.appendingPathComponent("chair.json") }
  private struct Header: Decodable { let version: Int }
  private struct Original: Decodable {
    struct Details: Decodable {
      let name: String
      let photo: Data?
    }
    let chair: Details
  }
  private struct Record: Codable {
    let version: Int
    let chair: Chair
  }
  private enum Failure: Error { case invalid, unavailable }

  private var atmosphere: URL { directory.appendingPathComponent("atmosphere.json") }

  func loadPreferences() throws -> RoomPreferences {
    let data: Data
    do { data = try Data(contentsOf: atmosphere) } catch CocoaError.fileReadNoSuchFile {
      return RoomPreferences()
    }
    let value = try JSONDecoder().decode(RoomPreferences.self, from: data)
    guard value.valid else { throw Failure.invalid }
    return value
  }

  func savePreferences(_ value: RoomPreferences) throws {
    guard value.valid else { throw Failure.invalid }
    guard try loadPreferences() != value else { return }
    if value == RoomPreferences() {
      try FileManager.default.removeItem(at: atmosphere)
      return
    }
    try writeProtected(value, to: atmosphere)
  }

  func read() throws -> Chair? {
    let chair = try room().chair
    return chair == Chair() ? nil : chair
  }
  func room() throws -> RoomRecord {
    let data: Data
    do { data = try Data(contentsOf: file) } catch CocoaError.fileReadNoSuchFile {
      return RoomRecord()
    }
    let decoder = JSONDecoder()
    let chair: Chair
    switch try decoder.decode(Header.self, from: data).version {
    case 1:
      let details = try decoder.decode(Original.self, from: data).chair
      chair = Chair(name: details.name, photo: details.photo)
    case let version where (3...7).contains(version):
      let room =
        try version == 3
        ? RoomRecord.previous(data) : decoder.decode(RoomRecord.self, from: data).upgraded()
      guard room.valid else { throw Failure.invalid }
      return room
    case 2: chair = try decoder.decode(Record.self, from: data).chair
    default: throw Failure.invalid
    }
    guard chair.valid else { throw Failure.invalid }
    return RoomRecord(chair: chair)
  }

  func save(_ chair: Chair) throws {
    guard chair.valid else { throw Failure.invalid }
    var value = try room()
    value.chair = chair.normalized
    try write(value)
  }
  func write(_ value: RoomRecord) throws {
    guard value.valid else { throw Failure.invalid }
    _ = try room()
    if value == RoomRecord() {
      try erase()
      return
    }
    try writeProtected(value, to: file)
  }
  private func writeProtected(_ value: some Encodable, to file: URL) throws {
    _ = try protectedDirectory()
    let data = try JSONEncoder().encode(value)
    #if os(iOS)
      try data.write(to: file, options: [.atomic, .completeFileProtection])
    #else
      try data.write(to: file, options: .atomic)
    #endif
  }
  func protectedDirectory() throws -> URL {
    var folder = directory
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    var flags = URLResourceValues()
    flags.isExcludedFromBackup = true
    try folder.setResourceValues(flags)

    #if os(iOS)
      guard
        try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true
      else { throw Failure.unavailable }
    #endif
    return folder
  }

  func erase() throws {
    do { try FileManager.default.removeItem(at: file) } catch CocoaError.fileNoSuchFile { return }
  }
}

#if !SWIFT_PACKAGE
  extension ChairFile: ChairStore {
    static var live: ChairFile {
      #if DEBUG && targetEnvironment(simulator)
        if CommandLine.arguments.contains("-chairQA") {
          if let index = CommandLine.arguments.firstIndex(of: "-placesQA") {
            let suffix =
              CommandLine.arguments.dropFirst(index + 1).first.flatMap(UUID.init(uuidString:))?
              .uuidString ?? ""
            return ChairFile(
              directory: URL.applicationSupportDirectory.appendingPathComponent(
                "PlacesQA" + suffix, isDirectory: true))
          }
          if CommandLine.arguments.contains("-dayQA") {
            return ChairFile(
              directory: URL.applicationSupportDirectory.appendingPathComponent(
                "DayQA", isDirectory: true))
          }
          if CommandLine.arguments.contains("-settingsQA") {
            return ChairFile(
              directory: URL.applicationSupportDirectory.appendingPathComponent(
                "SettingsQA", isDirectory: true))
          }
          if CommandLine.arguments.contains("-memoryQA") {
            return ChairFile(
              directory: URL.applicationSupportDirectory.appendingPathComponent(
                "MemoryQA", isDirectory: true))
          }
          return ChairFile(
            directory: URL.applicationSupportDirectory.appendingPathComponent(
              CommandLine.arguments.contains("-paperQA") ? "PaperQA" : "ChairQA", isDirectory: true)
          )
        }
      #endif
      return ChairFile(
        directory: URL.applicationSupportDirectory.appendingPathComponent(
          "Chair", isDirectory: true))
    }
  }
#endif

#if os(iOS)
  extension ChairFile {
    // One recording at a time. Purge any interrupted recording on next launch.
    private var capture: URL { directory.appendingPathComponent("capture.m4a") }
    func clearCapture() throws {
      do { try FileManager.default.removeItem(at: capture) } catch CocoaError.fileNoSuchFile {}
    }
    func beginCapture() throws -> URL {
      _ = try protectedDirectory()
      try clearCapture()
      return capture
    }
    func protectCapture() throws {
      try FileManager.default.setAttributes(
        [.protectionKey: FileProtectionType.complete], ofItemAtPath: capture.path)
    }
    func finishCapture() throws -> Data {
      let bytes = try Data(contentsOf: capture)
      try clearCapture()
      return bytes
    }
  }
#endif

// The original files stay at the root. The index contains only identifiers and opening policy.
extension ChairFile {
  private var indexURL: URL { directory.appendingPathComponent("places.json") }

  func places() throws -> PlaceBook {
    let data: Data
    do { data = try Data(contentsOf: indexURL) } catch CocoaError.fileReadNoSuchFile {
      return PlaceBook()
    }
    let book = try JSONDecoder().decode(PlaceBook.self, from: data)
    guard book.valid else { throw Failure.invalid }
    return book
  }

  func savePlaces(_ book: PlaceBook) throws {
    guard book.valid else { throw Failure.invalid }
    if try places() != book { try writeProtected(book, to: indexURL) }
  }

  func place(_ id: UUID) -> ChairFile {
    id == PlaceBook.lake
      ? self
      : ChairFile(directory: directory.appendingPathComponent(id.uuidString, isDirectory: true))
  }

  func createPlace(_ id: UUID, chair: Chair, preferences: RoomPreferences) throws {
    var book = try places()
    let destination = place(id)
    guard !book.ids.contains(id),
      !FileManager.default.fileExists(atPath: destination.directory.path)
    else { throw Failure.invalid }
    _ = try protectedDirectory()
    do {
      try destination.write(RoomRecord(chair: chair.normalized))
      try destination.savePreferences(preferences)
      book.additional.append(id)
      book.last = id
      try savePlaces(book)
    } catch {
      try? FileManager.default.removeItem(at: destination.directory)
      throw error
    }
  }

  // Never decode the photographs, recordings or letters for the picker.
  func placeLabel() throws -> String {
    struct LabelRecord: Decodable {
      struct Details: Decodable { let name: String }
      let chair: Details
    }
    do {
      return try JSONDecoder().decode(LabelRecord.self, from: Data(contentsOf: file)).chair.name
    } catch CocoaError.fileReadNoSuchFile { return "" }
  }
}
