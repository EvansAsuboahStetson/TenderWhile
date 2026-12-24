import Foundation
import Testing

@testable import Room
@testable import ShareCore
@testable import Storage

private let emptyV1 = """
  {"format":"TenderWhile","version":1,"created":42,"appVersion":"0.1","entries":[],
  "places":["00000000-0000-0000-0000-000000000001","00000000-0000-0000-0000-000000000002"]}
  """

private func withBackupStore(_ check: (ChairFile) throws -> Void) throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  try check(ChairFile(directory: folder))
}

@Test func emptyBackupReadsFrozenVersionOne() throws {
  try withBackupStore { root in
    let snapshot = try root.backupPlan(created: Date(timeIntervalSince1970: 42), appVersion: "0.1")
    let loaded = try BackupManifest.read(Data(emptyV1.utf8))
    #expect(loaded == snapshot.manifest)
    #expect(loaded.payloadBytes == 0)
    #expect(snapshot.files.isEmpty)
    #expect(!FileManager.default.fileExists(atPath: root.directory.path))
  }
}

@Test func backupRetainsPlaceAndMediaIdentityWithoutPrivateContent() throws {
  try withBackupStore { root in
    let id = UUID()
    let now = Date(timeIntervalSince1970: 1_800_000_000.125)
    try root.createPlace(id, chair: Chair(name: "Secret name"), preferences: RoomPreferences())
    try root.place(PlaceBook.personal).markVisited()
    let moment = Moment(id: UUID(), place: id, date: now, content: .thought("Secret note"))
    try root.receive(moment)
    try root.place(id).move(moment.id, to: .drawer)
    let song = RoomSong(title: "Secret title", source: .file("wav"))
    for store in [root, root.place(id)] {
      try store.addSong(song, audio: Data([1, 2]))
    }
    try root.saveSleeve(.included)
    let plan = try root.backupPlan(created: now, appVersion: "0.1")
    let bytes = try plan.manifest.encoded()
    let text = String(decoding: bytes, as: UTF8.self)
    #expect(!text.contains("Secret"))
    #expect(!text.contains(root.directory.lastPathComponent))
    #expect(!text.contains("chair.json"))
    let loaded = try BackupManifest.read(bytes)
    #expect(loaded == plan.manifest)
    #expect(try loaded.encoded() == bytes)
    #expect(loaded.places == [PlaceBook.lake, id, PlaceBook.personal])
    #expect(loaded.payloadBytes == plan.files.reduce(0) { $0 + $1.bytes })
    #expect(loaded.entries.map(\.bytes) == plan.files.map(\.bytes))
    let mail = try #require(loaded.entries.first { $0.kind == .envelope })
    #expect(mail.place == id && mail.id == moment.id && mail.state == .drawer)
    #expect(mail.date == now.timeIntervalSinceReferenceDate)
    #expect(loaded.entries.filter { $0.kind == .audio }.map(\.place) == [PlaceBook.lake, id])
    #expect(loaded.entries.filter { $0.format == "wav" }.map(\.id) == [song.id, song.id])
    try loaded.checkPayloadLength(loaded.payloadBytes)
    for delta in [-1, 1] {
      #expect(throws: (any Error).self) {
        try loaded.checkPayloadLength(loaded.payloadBytes + delta)
      }
    }
  }
}

@Test func backupRejectsFutureVersionsBeforeParsingEntries() throws {
  let future = Data(#"{"format":"TenderWhile","version":2,"entries":"changed"}"#.utf8)
  #expect(throws: BackupManifest.Failure.unsupportedVersion(2)) { try BackupManifest.read(future) }
  for data in [Data(), Data(emptyV1.utf8.dropLast()), Data(count: BackupManifest.limit + 1)] {
    #expect(throws: (any Error).self) { try BackupManifest.read(data) }
  }
}

@Test func backupRejectsBrokenRelationshipsAndLengths() throws {
  let place = PlaceBook.lake.uuidString
  let id = UUID().uuidString
  func entry(_ kind: String, _ extra: String = "", bytes: Int = 1) -> String {
    "{\"kind\":\"\(kind)\",\"place\":\"\(place)\",\"bytes\":\(bytes)\(extra)}"
  }
  let key = ",\"id\":\"\(id)\""
  let room = entry("room")
  let sleeve = entry("sleeve", key + ",\"format\":\"wav\"")
  let track = entry("audio", key)
  for entries in [
    room + "," + room, entry("visited"), entry("room", bytes: 0), entry("room", bytes: -1),
    entry("room", key), entry("envelope", key), entry("unknown"), sleeve, track,
    entry("sleeve", key + ",\"format\":\"../file\"") + "," + track,
    room.replacingOccurrences(of: place, with: id),
    entry("room", bytes: Int.max) + "," + entry("preferences"),
  ] {
    let json = emptyV1.replacingOccurrences(of: "[]", with: "[\(entries)]")
    #expect(throws: (any Error).self) { try BackupManifest.read(Data(json.utf8)) }
  }
}

@Test func backupPlanPreservesLegacyRoomBytes() throws {
  try withBackupStore { root in
    let original = Data(#"{"version":1,"chair":{"name":"Legacy"}}"#.utf8)
    let url = try root.protectedDirectory().appendingPathComponent("chair.json")
    try original.write(to: url)
    let plan = try root.backupPlan(created: .now, appVersion: "0.1")
    #expect(plan.manifest.entries.map(\.kind) == [.room])
    #expect(plan.files.first?.url == url)
    #expect(try Data(contentsOf: url) == original)
  }
}

@Test func backupFramingRejectsTruncatedOrOverlongInput() throws {
  let json = emptyV1.replacingOccurrences(
    of: "[]", with: #"[{"kind":"room","place":"00000000-0000-0000-0000-000000000001","bytes":3}]"#)
  let manifest = try BackupManifest.read(Data(json.utf8))
  let header = try manifest.framedHeader()
  let prefix = Data(header.prefix(4))
  let count = try BackupManifest.indexLength(prefix)
  #expect(count == header.count - 4)
  let decoded = try BackupManifest.readHeader(header, archiveBytes: header.count + 3)
  #expect(decoded == manifest)
  for length in [header.count - 1, header.count + 2, header.count + 4] {
    #expect(throws: (any Error).self) {
      try BackupManifest.readHeader(header, archiveBytes: length)
    }
  }
  for bad in [Data(), Data([0, 0, 0, 0]), Data([1, 0, 0, 1]), Data([0, 0, 1])] {
    #expect(throws: (any Error).self) { try BackupManifest.indexLength(bad) }
  }
  #expect(throws: (any Error).self) {
    try BackupManifest.readHeader(Data(header.dropLast()), archiveBytes: header.count + 3)
  }
}

@Test func backupRequiresUniqueIndexedPlaces() throws {
  let lake = PlaceBook.lake.uuidString
  for extra in [lake, UUID().uuidString] {
    let invalid = emptyV1.replacingOccurrences(of: lake, with: "\(lake)\",\"\(extra)")
    #expect(throws: (any Error).self) { try BackupManifest.read(Data(invalid.utf8)) }
  }
}
