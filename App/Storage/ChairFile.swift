import Foundation

#if os(iOS)
  import AVFoundation
#endif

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

struct RoomSong: Identifiable, Codable, Equatable, Sendable {
  enum Source: Codable, Equatable, Sendable {
    case instrumental
    case file(String)
    case library(UInt64)
  }
  static let included = RoomSong(
    id: UUID(uuidString: "E11C0A60-304A-456D-88F2-AFEE5F089277")!, title: "After the Rain",
    source: .instrumental, added: .distantPast)
  static let formats = ["mp3", "m4a", "wav", "aiff", "aif", "caf", "aac"]
  static let maxSize = 64 * 1024 * 1024
  var id = UUID()
  var title: String
  let source: Source
  var added = Date()
  var note = ""
  var photo: Data?
  var valid: Bool {
    guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, title.count <= 120,
      note.count <= 4000, (photo?.count ?? 0) <= 2_000_000,
      (id == Self.included.id) == (source == .instrumental)
    else { return false }
    switch source {
    case .file(let ext): return Self.formats.contains(ext)
    case .library(let persistentID): return persistentID != 0
    case .instrumental: return true
    }
  }
}

extension ChairFile {
  private var collection: URL { directory.appendingPathComponent("Records", isDirectory: true) }
  private func sleeve(_ id: UUID) -> URL {
    collection.appendingPathComponent(id.uuidString, isDirectory: true)
  }
  private func readSong(_ id: UUID) throws -> RoomSong {
    let url = sleeve(id).appendingPathComponent("sleeve.json")
    let song = try JSONDecoder().decode(RoomSong.self, from: Data(contentsOf: url))
    guard song.valid, song.id == id else { throw Failure.invalid }
    return song
  }
  func songs() throws -> [RoomSong] {
    let paths: [URL]
    do {
      paths = try FileManager.default.contentsOfDirectory(
        at: collection, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
    } catch CocoaError.fileReadNoSuchFile { return [] }
    return try paths.compactMap { UUID(uuidString: $0.lastPathComponent) }.map(readSong).sorted {
      $0.added > $1.added
    }
  }
  func audioURL(_ song: RoomSong) throws -> URL {
    guard song.valid, case .file(let ext) = song.source else { throw Failure.invalid }
    return sleeve(song.id).appendingPathComponent("track." + ext)
  }
  func addSong(_ song: RoomSong, audio: Data?) throws {
    guard song.valid else { throw Failure.invalid }
    _ = try protectedDirectory()
    let fm = FileManager.default
    try fm.createDirectory(at: collection, withIntermediateDirectories: true)
    let staging = collection.appendingPathComponent("." + UUID().uuidString, isDirectory: true)
    try fm.createDirectory(at: staging, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: staging) }
    if case .file(let ext) = song.source {
      guard let audio, !audio.isEmpty, audio.count <= RoomSong.maxSize else {
        throw Failure.invalid
      }
      let url = staging.appendingPathComponent("track." + ext)
      #if os(iOS)
        try audio.write(to: url, options: [.atomic, .completeFileProtection])
      #else
        try audio.write(to: url, options: .atomic)
      #endif
    } else if audio != nil {
      throw Failure.invalid
    }
    try writeProtected(song, to: staging.appendingPathComponent("sleeve.json"))
    try fm.moveItem(at: staging, to: sleeve(song.id))
  }
  func saveSleeve(_ song: RoomSong) throws {
    guard song.valid else { throw Failure.invalid }
    if song.source == .instrumental && !FileManager.default.fileExists(atPath: sleeve(song.id).path)
    {
      try addSong(song, audio: nil)
      return
    }
    guard try readSong(song.id).source == song.source else { throw Failure.invalid }
    try writeProtected(song, to: sleeve(song.id).appendingPathComponent("sleeve.json"))
  }
  func removeSong(_ song: RoomSong) throws {
    guard try readSong(song.id).source == song.source else { throw Failure.invalid }
    try FileManager.default.removeItem(at: sleeve(song.id))
  }
  #if os(iOS)
    func importRecording(_ url: URL) async throws -> RoomSong {
      let granted = url.startAccessingSecurityScopedResource()
      defer { if granted { url.stopAccessingSecurityScopedResource() } }
      let ext = url.pathExtension.lowercased()
      guard RoomSong.formats.contains(ext), url.isFileURL else { throw Failure.invalid }
      let handle = try FileHandle(forReadingFrom: url)
      defer { try? handle.close() }
      guard let bytes = try handle.read(upToCount: RoomSong.maxSize + 1),
        bytes.count <= RoomSong.maxSize
      else { throw Failure.invalid }
      let test = try AVAudioPlayer(data: bytes)
      guard test.duration.isFinite, test.duration > 0, test.numberOfChannels <= 2 else {
        throw Failure.invalid
      }
      let song = RoomSong(
        title: String(url.deletingPathExtension().lastPathComponent.prefix(120)), source: .file(ext)
      )
      try addSong(song, audio: bytes)
      return song
    }
  #endif
}

#if SWIFT_PACKAGE
  import ShareCore
#endif

struct Envelope: Identifiable, Equatable, Sendable {
  enum State: String, Codable, Sendable { case sealed, kept, drawer }
  let id: UUID
  let date: Date
  let state: State
  var name: String { "\(id.uuidString)_\(date.timeIntervalSinceReferenceDate)_\(state.rawValue)" }
}

extension ChairFile {
  func markVisited() throws {
    let url = directory.appendingPathComponent("visited")
    if !FileManager.default.fileExists(atPath: url.path) { try writeProtected(true, to: url) }
  }

  func destinations() throws -> [Destination] {
    let book = try places()
    let labels = try book.ids.enumerated().compactMap { index, id -> Destination? in
      let file = place(id)
      if id == PlaceBook.personal {
        guard
          book.last == id || book.opening == .mine
            || FileManager.default.fileExists(atPath: file.directory.path)
        else { return nil }
        return Destination(id: id, label: "Just me")
      }
      let name = try file.placeLabel()
      let fallback =
        try index == 0 ? file.loadPreferences().environmentName : "Place \(index+1)"
      return Destination(id: id, label: name.isEmpty ? fallback : name)
    }
    return labels.enumerated().map { index, item in
      guard labels.filter({ $0.label == item.label }).count > 1 else { return item }
      return Destination(id: item.id, label: "\(item.label) · Place \(index+1)")
    }
  }

  private var mail: URL { directory.appendingPathComponent("Envelopes", isDirectory: true) }
  func envelopes() throws -> [Envelope] {
    let names: [String]
    do { names = try FileManager.default.contentsOfDirectory(atPath: mail.path) } catch CocoaError
      .fileReadNoSuchFile
    { return [] }
    return names.compactMap { name -> Envelope? in
      let parts = name.split(separator: "_")
      guard parts.count == 3, let id = UUID(uuidString: String(parts[0])),
        let time = Double(parts[1]), time.isFinite,
        let state = Envelope.State(rawValue: String(parts[2]))
      else { return nil }
      return Envelope(id: id, date: Date(timeIntervalSinceReferenceDate: time), state: state)
    }.sorted { $0.date > $1.date }
  }

  // A retry after interruption must never unarchive or duplicate an imported envelope.
  func receive(_ item: Moment) throws {
    guard item.valid, try places().ids.contains(item.place) else { throw Failure.invalid }
    let target = place(item.place)
    if try target.envelopes().contains(where: { $0.id == item.id }) { return }
    _ = try target.protectedDirectory()
    let folder = ChairFile(directory: target.mail)
    let entry = Envelope(id: item.id, date: item.date, state: .sealed)
    try folder.writeProtected(item, to: target.mail.appendingPathComponent(entry.name))
  }

  private func entry(_ id: UUID) throws -> Envelope {
    guard let item = try envelopes().first(where: { $0.id == id }) else {
      throw Failure.unavailable
    }
    return item
  }
  func moment(_ id: UUID) throws -> Moment {
    let data = try Data(contentsOf: mail.appendingPathComponent(entry(id).name))
    let item = try JSONDecoder().decode(Moment.self, from: data)
    guard item.id == id, item.valid else { throw Failure.invalid }
    return item
  }
  func seal(_ item: Moment) throws {
    let old = try moment(item.id)
    guard item.valid, item.unfinished == nil, item.place == old.place,
      item.content == old.content, item.date == old.date
    else { throw Failure.invalid }
    let path = try mail.appendingPathComponent(entry(item.id).name)
    try ChairFile(directory: mail).writeProtected(item, to: path)
  }
  func move(_ id: UUID, to state: Envelope.State) throws {
    let old = try entry(id)
    if old.state == state { return }
    let next = Envelope(id: id, date: old.date, state: state)
    try FileManager.default.moveItem(
      at: mail.appendingPathComponent(old.name), to: mail.appendingPathComponent(next.name))
  }
  func removeMoment(_ id: UUID) throws {
    try FileManager.default.removeItem(at: mail.appendingPathComponent(entry(id).name))
  }
}

#if os(iOS) && !SWIFT_PACKAGE
  extension ChairFile {
    // Keychain items can outlive an installation. Clear the handoff before publishing
    // a new installation's destination list. Never share the simulator fixture directory.
    func syncShares(collect: Bool) throws {
      #if DEBUG && targetEnvironment(simulator)
        if CommandLine.arguments.contains("-chairQA") { return }
      #endif
      let marker = directory.appendingPathComponent("share-ready")
      if !FileManager.default.fileExists(atPath: marker.path) {
        try MomentHandoff.reset()
        try writeProtected(true, to: marker)
      }
      try MomentHandoff.publish(destinations())
      if collect { try MomentHandoff.collect(receive) }
    }
  }
#endif

// A read-only list of committed files. Never use archive-provided paths for restoration.
struct MemoryFile: Equatable, Sendable {
  enum Kind: String, Codable, Sendable {
    case places, room, preferences, visited, sleeve, audio, envelope
  }
  let place: UUID?
  let kind: Kind
  let url: URL
  let bytes: Int
  enum Detail: Equatable, Sendable {
    case record(UUID, String?)
    case envelope(Envelope)
  }
  var detail: Detail?
}

extension ChairFile {
  private static func children(_ folder: URL) throws -> Set<String> {
    let fm = FileManager.default
    let attributes: [FileAttributeKey: Any]
    do {
      attributes = try fm.attributesOfItem(atPath: folder.path)
    } catch CocoaError.fileReadNoSuchFile { return [] }
    guard attributes[.type] as? FileAttributeType == .typeDirectory else { throw Failure.invalid }
    return Set(try fm.contentsOfDirectory(atPath: folder.path)).subtracting([".DS_Store"])
  }

  private static func inspect(_ url: URL, _ kind: MemoryFile.Kind, _ place: UUID?) throws
    -> MemoryFile
  {
    let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
    guard attributes[.type] as? FileAttributeType == .typeRegular,
      let bytes = attributes[.size] as? Int, bytes > 0
    else { throw Failure.invalid }
    return MemoryFile(place: place, kind: kind, url: url, bytes: bytes)
  }

  // Call on the root store while writes are paused. The lake shares the root with the index.
  func memoryInventory() throws -> [MemoryFile] {
    try indexedFiles().files
  }

  func backupPlan(created: Date, appVersion: String) throws -> BackupPlan {
    let inventory = try indexedFiles()
    return try BackupPlan(
      places: inventory.places, files: inventory.files, created: created, appVersion: appVersion)
  }

  private func indexedFiles() throws -> (places: [UUID], files: [MemoryFile]) {
    var names = try Self.children(directory)
    var result = [MemoryFile]()
    if names.remove(indexURL.lastPathComponent) != nil {
      result.append(try Self.inspect(indexURL, .places, nil))
    }
    let book = try places()
    names.remove("share-ready")
    for id in book.ids where id != PlaceBook.lake { names.remove(id.uuidString) }
    for id in book.ids {
      let store = place(id)
      let files = id == PlaceBook.lake ? names : try Self.children(store.directory)
      try store.inventory(id, files, into: &result)
    }
    return (book.ids, result)
  }

  private func inventory(_ id: UUID, _ files: Set<String>, into result: inout [MemoryFile]) throws {
    var remaining = files
    remaining.remove("capture.m4a")
    if remaining.remove(file.lastPathComponent) != nil {
      result.append(try Self.inspect(file, .room, id))
      _ = try room()
    }
    if remaining.remove(atmosphere.lastPathComponent) != nil {
      result.append(try Self.inspect(atmosphere, .preferences, id))
      _ = try loadPreferences()
    }
    if id == PlaceBook.personal, remaining.remove("visited") != nil {
      let marker = directory.appendingPathComponent("visited")
      result.append(try Self.inspect(marker, .visited, id))
      guard try JSONDecoder().decode(Bool.self, from: Data(contentsOf: marker)) else {
        throw Failure.invalid
      }
    }
    if remaining.remove(collection.lastPathComponent) != nil {
      try inventoryRecords(id, into: &result)
    }
    if remaining.remove(mail.lastPathComponent) != nil {
      try inventoryEnvelopes(id, into: &result)
    }
    // An unknown or unindexed file could be a memory from another release.
    guard remaining.isEmpty else { throw Failure.invalid }
  }

  private func inventoryRecords(_ place: UUID, into result: inout [MemoryFile]) throws {
    for name in try Self.children(collection).sorted() {
      // addSong commits a sleeve by renaming a hidden UUID directory.
      if name.hasPrefix("."), UUID(uuidString: String(name.dropFirst())) != nil {
        _ = try Self.children(collection.appendingPathComponent(name))
        continue
      }
      guard let id = UUID(uuidString: name), id.uuidString == name else { throw Failure.invalid }
      let folder = sleeve(id)
      var files = try Self.children(folder)
      let metadata = folder.appendingPathComponent("sleeve.json")
      guard files.remove(metadata.lastPathComponent) != nil else { throw Failure.invalid }
      var sleeveFile = try Self.inspect(metadata, .sleeve, place)
      let song = try readSong(id)
      sleeveFile.detail = .record(id, nil)
      if case .file(let format) = song.source { sleeveFile.detail = .record(id, format) }
      result.append(sleeveFile)
      if case .file = song.source {
        let audio = try audioURL(song)
        guard files.remove(audio.lastPathComponent) != nil else { throw Failure.invalid }
        var item = try Self.inspect(audio, .audio, place)
        item.detail = .record(id, nil)
        guard item.bytes <= RoomSong.maxSize else { throw Failure.invalid }
        result.append(item)
      }
      guard files.isEmpty else { throw Failure.invalid }
    }
  }

  private func inventoryEnvelopes(_ place: UUID, into result: inout [MemoryFile]) throws {
    var names = try Self.children(mail)
    var seen = Set<UUID>()
    for entry in try envelopes().sorted(by: { $0.name < $1.name }) {
      guard names.remove(entry.name) != nil, seen.insert(entry.id).inserted else {
        throw Failure.invalid
      }
      let url = mail.appendingPathComponent(entry.name)
      var file = try Self.inspect(url, .envelope, place)
      file.detail = .envelope(entry)
      result.append(file)
      let item = try JSONDecoder().decode(Moment.self, from: Data(contentsOf: url))
      guard item.valid, item.id == entry.id, item.date == entry.date, item.place == place else {
        throw Failure.invalid
      }
    }
    guard names.isEmpty else { throw Failure.invalid }
  }
}
