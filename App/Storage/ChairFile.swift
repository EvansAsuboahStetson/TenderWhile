import Foundation

#if os(iOS)
  import AVFoundation
#endif

#if SWIFT_PACKAGE
  import Room
#endif

struct ChairFile: Sendable {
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
    case let version where (3...8).contains(version):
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

  // Older installs publish a share marker even when they have never saved a memory.
  func needsWelcome(resuming: Bool) throws -> Bool {
    let names = try Self.children(directory)
    return names.isEmpty || (resuming && names == ["share-ready"])
  }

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
    return names.compactMap(Self.envelope).sorted { $0.date > $1.date }
  }

  private static func envelope(_ name: String) -> Envelope? {
    let parts = name.split(separator: "_")
    guard parts.count == 3, let id = UUID(uuidString: String(parts[0])),
      let time = Double(parts[1]), time.isFinite,
      let state = Envelope.State(rawValue: String(parts[2]))
    else { return nil }
    return Envelope(id: id, date: Date(timeIntervalSinceReferenceDate: time), state: state)
  }

  // A retry after interruption must never unarchive or duplicate an imported envelope.
  func receive(_ item: Moment) throws {
    try withDeliveryBatch { receive in try receive(item) }
  }

  // Collection is synchronous. Keep the index only for this pass so a later
  // collection sees moves, removals and restores. Only index successful writes.
  func withDeliveryBatch(_ collect: ((Moment) throws -> Void) throws -> Void) throws {
    var delivered: [UUID: Set<UUID>] = [:]
    try collect { item in
      guard item.valid else { throw Failure.invalid }
      let target = place(item.place)
      if delivered[item.place] == nil {
        guard try places().ids.contains(item.place) else { throw Failure.invalid }
        delivered[item.place] = Set(try target.envelopes().map(\.id))
      }
      if delivered[item.place]?.contains(item.id) == true { return }
      _ = try target.protectedDirectory()
      let folder = ChairFile(directory: target.mail)
      let entry = Envelope(id: item.id, date: item.date, state: .sealed)
      try folder.writeProtected(item, to: target.mail.appendingPathComponent(entry.name))
      delivered[item.place, default: []].insert(item.id)
    }
  }

  private func entry(_ id: UUID) throws -> Envelope {
    guard let item = try envelopes().first(where: { $0.id == id }) else {
      throw Failure.unavailable
    }
    return item
  }
  func moment(_ id: UUID) throws -> Moment {
    try moment(entry(id))
  }

  fileprivate func moment(_ envelope: Envelope) throws -> Moment {
    let id = envelope.id
    let data = try Data(contentsOf: mail.appendingPathComponent(envelope.name))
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
    func pauseAndCollectShares() throws {
      #if DEBUG && targetEnvironment(simulator)
        if CommandLine.arguments.contains("-chairQA") { return }
      #endif
      try MomentHandoff.publish([])
      try withDeliveryBatch(MomentHandoff.collect)
    }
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
      if collect { try withDeliveryBatch(MomentHandoff.collect) }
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
    if names.remove(".removed") != nil { _ = try Self.children(removed.directory) }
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
    if remaining.remove(".deleted") != nil { _ = try Self.children(deleted.directory) }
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
    let names = try Self.children(mail)
    var seen = Set<UUID>()
    for name in names.sorted() {
      try Task.checkCancellation()
      guard let entry = Self.envelope(name), entry.name == name, seen.insert(entry.id).inserted
      else {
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
  }
}

// MARK: - Encrypted backup operations
// Call on a quiescent root. All scratch data stays in a protected sibling on the same volume.
extension ChairFile {
  private static let recoveryLock = NSRecursiveLock()
  private var workspace: ChairFile {
    ChairFile(
      directory: directory.deletingLastPathComponent().appendingPathComponent(
        ".\(directory.lastPathComponent).recovery", isDirectory: true))
  }
  private var staging: ChairFile {
    ChairFile(directory: workspace.directory.appendingPathComponent("incoming", isDirectory: true))
  }

  private static func readExactly(_ count: Int, from handle: FileHandle) throws -> Data {
    var result = Data()
    while result.count < count {
      guard let next = try handle.read(upToCount: count - result.count), !next.isEmpty else {
        throw BackupError.damaged
      }
      if next.count == count { return next }
      result.append(next)
    }
    return result
  }

  private static func stream(_ count: Int, _ body: (Int) throws -> Void) throws {
    var remaining = count
    while remaining > 0 {
      try Task.checkCancellation()
      let size = min(remaining, BackupCipher.chunk)
      try body(size)
      remaining -= size
    }
  }

  private static func writeNew(_ url: URL, _ body: (FileHandle) throws -> Void) throws {
    #if os(iOS)
      try Data().write(to: url, options: [.withoutOverwriting, .completeFileProtection])
    #else
      try Data().write(to: url, options: .withoutOverwriting)
    #endif
    let output = try FileHandle(forWritingTo: url)
    defer { try? output.close() }
    try body(output)
    try output.synchronize()
  }

  private func writeArchive(_ plan: BackupPlan, to url: URL, password: String) throws -> Data {
    try plan.manifest.checkRecoveryLimits()
    var cipher = try BackupCipher(password: password)
    let header = try plan.manifest.framedHeader()
    try Self.writeNew(url) { output in
      try output.write(contentsOf: cipher.prefix)
      try output.write(contentsOf: cipher.seal(header.prefix(4)))
      try output.write(contentsOf: cipher.seal(header.dropFirst(4)))
      for file in plan.files {
        let input = try FileHandle(forReadingFrom: file.url)
        defer { try? input.close() }
        try Self.stream(file.bytes) { count in
          let bytes = try Self.readExactly(count, from: input)
          try output.write(contentsOf: cipher.seal(bytes))
        }
        guard try input.read(upToCount: 1)?.isEmpty != false else { throw BackupError.changed }
      }
    }
    return cipher.fingerprint
  }

  // A path is always derived locally. The manifest supplies only validated IDs and enums.
  private func destination(_ entry: BackupManifest.Entry) throws -> URL {
    guard let owner = entry.place else {
      guard entry.kind == .places else { throw BackupError.damaged }
      return indexURL
    }
    let store = place(owner)
    switch entry.kind {
    case .places: throw BackupError.damaged
    case .room: return store.file
    case .preferences: return store.atmosphere
    case .visited: return store.directory.appendingPathComponent("visited")
    case .envelope:
      guard let id = entry.id, let date = entry.date, let state = entry.state else {
        throw BackupError.damaged
      }
      let item = Envelope(id: id, date: Date(timeIntervalSinceReferenceDate: date), state: state)
      return store.mail.appendingPathComponent(item.name)
    case .sleeve:
      guard let id = entry.id else { throw BackupError.damaged }
      return store.sleeve(id).appendingPathComponent("sleeve.json")
    case .audio:
      guard let id = entry.id else { throw BackupError.damaged }
      return try store.audioURL(store.readSong(id))
    }
  }

  private func decodeArchive(_ url: URL, password: String) throws -> BackupPreview {
    let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
    guard attributes[.type] as? FileAttributeType == .typeRegular else { throw BackupError.damaged }
    let input = try FileHandle(forReadingFrom: url)
    defer { try? input.close() }
    let prefix = try Self.readExactly(
      BackupCipher.magic.count + BackupCipher.saltBytes, from: input)
    var cipher = try BackupCipher(password: password, reading: prefix)
    func readBox(_ length: Int) throws -> Data {
      try cipher.open(Self.readExactly(length + BackupCipher.overhead, from: input))
    }
    let indexSize = try BackupManifest.indexLength(readBox(4))
    let manifest = try BackupManifest.read(readBox(indexSize))
    try manifest.checkRecoveryLimits()
    let frames = manifest.entries.reduce(2) { $0 + 1 + ($1.bytes - 1) / BackupCipher.chunk }
    let expected =
      prefix.count + 4 + indexSize + frames * BackupCipher.overhead + manifest.payloadBytes
    guard attributes[.size] as? Int == expected else { throw BackupError.damaged }
    _ = try protectedDirectory()
    for entry in manifest.entries {
      let file = try destination(entry)
      _ = try ChairFile(directory: file.deletingLastPathComponent()).protectedDirectory()
      try Self.writeNew(file) { handle in
        try Self.stream(entry.bytes) { count in
          try handle.write(contentsOf: readBox(count))
        }
      }
    }
    guard try input.read(upToCount: 1)?.isEmpty != false else { throw BackupError.damaged }
    try verifyStore(manifest)
    return BackupPreview(manifest: manifest, fingerprint: cipher.fingerprint)
  }

  private func verifyStore(_ manifest: BackupManifest) throws {
    let rebuilt = try backupPlan(created: manifest.created, appVersion: manifest.appVersion)
    guard rebuilt.manifest == manifest else { throw BackupError.damaged }
  }

  private func withWorkspace<T>(_ operation: () throws -> T) throws -> T {
    Self.recoveryLock.lock()
    defer { Self.recoveryLock.unlock() }
    try recoverInterruptedRestore()
    _ = try workspace.protectedDirectory()
    defer { try? cleanupWorkspace() }
    return try operation()
  }

  // Use an app-owned, new output URL outside the live and recovery directories.
  func exportBackup(to url: URL, password: String, appVersion: String) throws -> BackupManifest {
    let fm = FileManager.default
    let path =
      url.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL.path + "/"
    guard url.isFileURL, !fm.fileExists(atPath: url.path),
      !path.hasPrefix(directory.resolvingSymlinksInPath().standardizedFileURL.path + "/"),
      !path.hasPrefix(workspace.directory.resolvingSymlinksInPath().standardizedFileURL.path + "/")
        || path == transfer.directory.resolvingSymlinksInPath().standardizedFileURL.path + "/"
    else { throw BackupError.invalidDestination }
    return try withWorkspace {
      #if os(iOS) && !SWIFT_PACKAGE
        try syncShares(collect: true)
      #endif
      let plan = try backupPlan(created: .now, appVersion: appVersion)
      let partial = workspace.directory.appendingPathComponent("partial")
      let fingerprint = try writeArchive(plan, to: partial, password: password)
      let check = try staging.decodeArchive(partial, password: password)
      guard check.manifest == plan.manifest, check.fingerprint == fingerprint else {
        throw BackupError.damaged
      }
      try Task.checkCancellation()
      try fm.moveItem(at: partial, to: url)
      return plan.manifest
    }
  }

  func validateBackup(at url: URL, password: String) throws -> BackupPreview {
    try withWorkspace { try staging.decodeArchive(url, password: password) }
  }
}

// MARK: - Recoverable directory replacement
extension ChairFile {
  private var previous: URL {
    workspace.directory.appendingPathComponent("previous", isDirectory: true)
  }

  private func cleanupWorkspace() throws {
    let fm = FileManager.default
    let names = try Self.children(workspace.directory)
    guard !names.contains("previous") else { return }
    for name in ["partial", "incoming", "discarded", "retired"] where names.contains(name) {
      try fm.removeItem(at: workspace.directory.appendingPathComponent(name))
    }
  }

  // The existence of previous is the rollback journal. Never delete it during cleanup.
  func recoverInterruptedRestore() throws {
    Self.recoveryLock.lock()
    defer { Self.recoveryLock.unlock() }
    let fm = FileManager.default
    let names = try Self.children(workspace.directory)
    if names.contains("previous") {
      _ = try Self.children(previous)
      if fm.fileExists(atPath: directory.path) {
        try fm.moveItem(at: directory, to: workspace.directory.appendingPathComponent("discarded"))
      }
      try fm.moveItem(at: previous, to: directory)
    }
    if !names.isEmpty { try cleanupWorkspace() }
  }

  func restoreBackup(
    at url: URL, password: String, confirming preview: BackupPreview,
    afterReplacement: () throws -> Void = {}
  ) throws {
    try withWorkspace {
      let verified = try staging.decodeArchive(url, password: password)
      guard verified == preview else { throw BackupError.changed }
      let fm = FileManager.default
      // Carry forward this installation's marker only. Resetting it would erase queued shares.
      if fm.fileExists(atPath: directory.appendingPathComponent("share-ready").path) {
        try staging.writeProtected(
          true, to: staging.directory.appendingPathComponent("share-ready"))
      }
      try Task.checkCancellation()
      _ = try protectedDirectory()
      try fm.moveItem(at: directory, to: previous)
      do {
        try fm.moveItem(at: staging.directory, to: directory)
        try afterReplacement()
        try verifyStore(verified.manifest)
        try fm.moveItem(at: previous, to: workspace.directory.appendingPathComponent("retired"))
      } catch {
        try recoverInterruptedRestore()
        throw error
      }
    }
  }
}

// Only the save date persists here. Never include picker URLs or passwords in the store.
extension ChairFile {
  private var transfer: ChairFile {
    ChairFile(directory: workspace.directory.appendingPathComponent("transfer", isDirectory: true))
  }

  func clearTransfer() throws {
    do { try FileManager.default.removeItem(at: transfer.directory) } catch CocoaError
      .fileNoSuchFile
    {}
  }

  func newExportURL() throws -> URL {
    try clearTransfer()
    let stamp = Date.now.formatted(.iso8601).replacingOccurrences(of: ":", with: "-")
    _ = try workspace.protectedDirectory()
    let folder = try transfer.protectedDirectory()
    return folder.appendingPathComponent("TenderWhile-\(stamp).tenderwhile")
  }

  func recordExport(_ date: Date) throws {
    try workspace.writeProtected(
      date, to: workspace.directory.appendingPathComponent("last-export"))
  }

  func lastExport() -> Date? {
    let url = workspace.directory.appendingPathComponent("last-export")
    return try? JSONDecoder().decode(Date.self, from: Data(contentsOf: url))
  }

  #if os(iOS)
    func importForPreview(_ source: URL) throws -> URL {
      let scoped = source.startAccessingSecurityScopedResource()
      defer { if scoped { source.stopAccessingSecurityScopedResource() } }
      try clearTransfer()
      _ = try workspace.protectedDirectory()
      let target = try transfer.protectedDirectory().appendingPathComponent("selected.tenderwhile")
      var failure: NSError?
      var result: Result<Void, Error>?
      NSFileCoordinator().coordinate(readingItemAt: source, options: [], error: &failure) { url in
        result = Result {
          let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
          guard attrs[.type] as? FileAttributeType == .typeRegular,
            let count = attrs[.size] as? Int, count <= 33 * 1024 * 1024 * 1024
          else { throw BackupError.invalidDestination }
          let input = try FileHandle(forReadingFrom: url)
          defer { try? input.close() }
          let prefix = try Self.readExactly(BackupCipher.magic.count, from: input)
          guard prefix == BackupCipher.magic else { throw BackupError.damaged }
          try Self.writeNew(target) { output in
            try output.write(contentsOf: prefix)
            try Self.stream(count - prefix.count) { length in
              try output.write(contentsOf: Self.readExactly(length, from: input))
            }
          }
        }
      }
      if let failure { throw failure }
      guard let result else { throw BackupError.unavailable }
      try result.get()
      return target
    }
  #endif
}

// MARK: - Recently Deleted

struct DeletedItem: Identifiable, Equatable, Sendable {
  struct Info: Codable, Equatable, Sendable {
    enum Kind: Codable, Equatable, Sendable {
      case memories
      case envelope(UUID)
      case song(UUID)
      case place(UUID)
    }
    let id: UUID
    let date: Date
    let label: String
    let kind: Kind
  }
  let owner: UUID
  let info: Info
  var id: UUID { info.id }
  var isPlace: Bool {
    if case .place = info.kind { return true }
    return false
  }
}

extension ChairFile {
  private func folder(_ name: String) -> ChairFile {
    ChairFile(directory: directory.appendingPathComponent(name, isDirectory: true))
  }
  private var deleted: ChairFile { folder(".deleted") }
  private var removed: ChairFile { folder(".removed") }
  private var infoURL: URL { directory.appendingPathComponent("info.json") }
  private var deltaURL: URL { directory.appendingPathComponent("removed.json") }

  private func prepare(_ kind: DeletedItem.Info.Kind, label: String) throws -> ChairFile {
    _ = try protectedDirectory()
    let info = DeletedItem.Info(id: UUID(), date: Date(), label: label, kind: kind)
    let entry = folder(info.id.uuidString)
    try entry.writeProtected(info, to: entry.infoURL)
    return entry
  }

  func writeRecoverably(_ value: RoomRecord) throws {
    guard value.valid else { throw Failure.invalid }
    guard let delta = try RemovedMemories(before: room(), after: value) else {
      return try write(value)
    }
    let entry = try deleted.prepare(.memories, label: delta.label)
    do {
      try entry.writeProtected(delta, to: entry.deltaURL)
      try write(value)
    } catch {
      try? FileManager.default.removeItem(at: entry.directory)
      throw error
    }
  }

  func recycleSong(_ song: RoomSong) throws {
    guard try readSong(song.id) == song else { throw Failure.invalid }
    let target = try deleted.prepare(.song(song.id), label: "Record")
    _ = try target.folder("Records").protectedDirectory()
    try FileManager.default.moveItem(at: sleeve(song.id), to: target.sleeve(song.id))
  }

  func recycleMoment(_ id: UUID) throws {
    _ = try moment(id)
    let name = try entry(id).name
    let target = try deleted.prepare(.envelope(id), label: "Envelope")
    _ = try target.folder("Envelopes").protectedDirectory()
    try FileManager.default.moveItem(
      at: mail.appendingPathComponent(name), to: target.mail.appendingPathComponent(name))
  }

  private func listBin(owner: UUID?) throws -> [DeletedItem] {
    try Self.children(directory).compactMap { name in
      guard let id = UUID(uuidString: name), id.uuidString == name else { throw Failure.invalid }
      let entry = folder(name)
      let files = try Self.children(entry.directory)
      guard files.contains("info.json") else { return nil }
      _ = try Self.inspect(entry.infoURL, .room, nil)
      let info = try JSONDecoder().decode(
        DeletedItem.Info.self, from: Data(contentsOf: entry.infoURL))
      guard info.id == id else { throw Failure.invalid }
      if case .place(let place) = info.kind {
        guard owner == nil, files.contains("contents") else { throw Failure.invalid }
        return DeletedItem(owner: place, info: info)
      }
      guard let owner else { throw Failure.invalid }
      // Interrupted moves with metadata alone never removed a live item.
      switch info.kind {
      case .memories: guard files.contains("removed.json") else { return nil }
      case .envelope(let key):
        guard try entry.envelopes().contains(where: { $0.id == key }) else { return nil }
      case .song(let key):
        guard try Self.children(entry.collection).contains(key.uuidString) else { return nil }
      case .place: throw Failure.invalid
      }
      return DeletedItem(owner: owner, info: info)
    }
  }

  func deletedItems() throws -> [DeletedItem] {
    var items = try removed.listBin(owner: nil)
    for id in try places().ids {
      items += try place(id).deleted.listBin(owner: id)
    }
    return items.sorted { $0.info.date > $1.info.date }
  }

  private func checkedEntry(_ item: DeletedItem) throws -> ChairFile {
    guard try deletedItems().contains(item) else { throw Failure.invalid }
    let bin = item.isPlace ? removed : place(item.owner).deleted
    return bin.folder(item.id.uuidString)
  }

  func purge(_ item: DeletedItem) throws {
    try FileManager.default.removeItem(at: checkedEntry(item).directory)
  }

  // Leave the index, installation marker, other places and removed places at the root.
  private static let localNames = [
    "chair.json", "atmosphere.json", "visited", "Envelopes", "Records", ".deleted",
  ]
  private func moveContents(to target: ChairFile) throws {
    let files = try Self.children(directory)
    _ = try target.protectedDirectory()
    for name in Self.localNames where files.contains(name) {
      try FileManager.default.moveItem(
        at: directory.appendingPathComponent(name),
        to: target.directory.appendingPathComponent(name))
    }
  }

  func removePlace(_ id: UUID) throws {
    try editingLibrary { root in
      var book = try root.places()
      guard book.ids.contains(id) else { throw Failure.invalid }
      let source = root.place(id)
      let name = try source.placeLabel()
      let label = id == PlaceBook.personal ? "Just me" : (name.isEmpty ? "Place" : name)
      let entry = try root.removed.prepare(.place(id), label: label)
      try source.moveContents(to: entry.folder("contents"))
      try source.clearTemporaryCapture()
      if id != PlaceBook.lake && FileManager.default.fileExists(atPath: source.directory.path) {
        guard try Self.children(source.directory).isEmpty else { throw Failure.invalid }
        try FileManager.default.removeItem(at: source.directory)
      }
      book.additional.removeAll { $0 == id }
      if book.last == id { book.last = PlaceBook.lake }
      try root.savePlaces(book)
    }
  }

  private func clearTemporaryCapture() throws {
    do {
      try FileManager.default.removeItem(at: directory.appendingPathComponent("capture.m4a"))
    } catch CocoaError.fileNoSuchFile {}
  }

  func recover(_ item: DeletedItem) throws {
    try editingLibrary { root in
      let entry = try root.checkedEntry(item)
      let target = root.place(item.owner)
      let fm = FileManager.default
      switch item.info.kind {
      case .place(let id):
        var book = try root.places()
        if id != PlaceBook.lake && id != PlaceBook.personal {
          guard !book.ids.contains(id) else { throw Failure.invalid }
          book.additional.append(id)
        }
        let files = try Self.children(target.directory)
        guard files.isDisjoint(with: Self.localNames.filter { $0 != "visited" }) else {
          throw Failure.invalid
        }
        if files.contains("visited") {
          try fm.removeItem(at: target.directory.appendingPathComponent("visited"))
        }
        try entry.folder("contents").moveContents(to: target)
        try root.savePlaces(book)
      case .memories:
        _ = try Self.inspect(entry.deltaURL, .room, item.owner)
        let delta = try JSONDecoder().decode(
          RemovedMemories.self, from: Data(contentsOf: entry.deltaURL))
        try target.write(delta.restoring(into: target.room()))
      case .envelope(let id):
        guard try entry.moment(id).place == item.owner,
          try !target.envelopes().contains(where: { $0.id == id })
        else { throw Failure.invalid }
        let name = try entry.entry(id).name
        _ = try target.folder("Envelopes").protectedDirectory()
        try fm.moveItem(
          at: entry.mail.appendingPathComponent(name), to: target.mail.appendingPathComponent(name))
      case .song(let id):
        _ = try target.folder("Records").protectedDirectory()
        try fm.moveItem(at: entry.sleeve(id), to: target.sleeve(id))
      }
      try fm.removeItem(at: entry.directory)
    }
  }

  // Reuse the restore journal for multi-file edits. Only swap a validated sibling copy.
  private func editingLibrary(_ edit: (ChairFile) throws -> Void) throws {
    try withWorkspace {
      _ = try protectedDirectory()
      _ = try memoryInventory()
      let fm = FileManager.default
      try fm.copyItem(at: directory, to: staging.directory)
      try edit(staging)
      _ = try staging.memoryInventory()
      _ = try staging.deletedItems()
      try Task.checkCancellation()
      try fm.moveItem(at: directory, to: previous)
      do {
        try fm.moveItem(at: staging.directory, to: directory)
        try fm.moveItem(at: previous, to: workspace.folder("retired").directory)
      } catch {
        try recoverInterruptedRestore()
        throw error
      }
    }
  }
}

// Read the exact version selected by the user, without rescanning the inbox.
actor EnvelopeReader {
  func read(_ entry: Envelope, in file: ChairFile, place: UUID) throws -> Moment {
    try Task.checkCancellation()
    let item = try file.moment(entry)
    guard item.place == place, item.date == entry.date else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return item
  }
}
