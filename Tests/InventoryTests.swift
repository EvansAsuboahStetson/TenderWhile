import Foundation
import Testing

@testable import Room
@testable import ShareCore
@testable import Storage

private func withInventoryStore(_ check: (ChairFile) throws -> Void) throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory) }
  try check(ChairFile(directory: directory))
}

@Test func inventoryDoesNotCreateAnEmptyStore() throws {
  try withInventoryStore { root in
    let items = try root.memoryInventory()
    #expect(items.isEmpty)
    #expect(!FileManager.default.fileExists(atPath: root.directory.path))
  }
}

@Test func inventoryPreservesPlaceOwnershipAndExcludesTransientFiles() throws {
  try withInventoryStore { root in
    let second = UUID()
    var settings = RoomPreferences()
    settings.light = .amber
    try root.createPlace(second, chair: Chair(name: "Sample"), preferences: settings)
    try root.place(PlaceBook.personal).markVisited()
    var original = RoomRecord()
    try original.keep(.voice(Data([1])), id: UUID(), at: .now)
    try root.write(original)
    let moment = Moment(id: UUID(), place: second, date: .now, content: .thought("Sample"))
    try root.receive(moment)
    try root.place(second).move(moment.id, to: .drawer)
    let local = RoomSong(title: "Local", source: .file("wav"))
    let remote = RoomSong(title: "Reference", source: .library(123))
    try root.addSong(local, audio: Data([1, 2]))
    try root.addSong(remote, audio: nil)
    try root.saveSleeve(.included)
    for name in ["capture.m4a", "share-ready"] {
      try Data([1]).write(to: root.directory.appendingPathComponent(name))
    }
    let items = try root.memoryInventory()
    let repeated = try root.memoryInventory()
    #expect(items == repeated)
    #expect(items.count == 10)
    #expect(items.filter { $0.place == second }.map(\.kind) == [.room, .preferences, .envelope])
    #expect(items.filter { $0.place == PlaceBook.personal }.map(\.kind) == [.visited])
    #expect(items.filter { $0.kind == .sleeve }.count == 3)
    #expect(items.filter { $0.kind == .audio }.map(\.bytes) == [2])
    #expect(try root.room() == original)
    #expect(try root.place(second).envelopes().first?.state == .drawer)
  }
}

@Test func inventoryRejectsMissingAudioAndOrphanedPlaces() throws {
  try withInventoryStore { root in
    let song = RoomSong(title: "File", source: .file("wav"))
    try root.addSong(song, audio: Data([1]))
    try FileManager.default.removeItem(at: root.audioURL(song))
    #expect(throws: (any Error).self) { try root.memoryInventory() }
  }
  try withInventoryStore { root in
    try root.place(UUID()).save(Chair(name: "Unindexed"))
    #expect(throws: (any Error).self) { try root.memoryInventory() }
  }
}

@Test func inventoryRejectsMisplacedAndDuplicateEnvelopes() throws {
  try withInventoryStore { root in
    let item = Moment(id: UUID(), place: PlaceBook.lake, date: .now, content: .thought("Test"))
    try root.receive(item)
    let mail = root.directory.appendingPathComponent("Envelopes")
    let entry = try #require(root.envelopes().first)
    let other = Envelope(id: item.id, date: item.date, state: .drawer)
    let url = mail.appendingPathComponent(entry.name)
    try FileManager.default.copyItem(at: url, to: mail.appendingPathComponent(other.name))
    #expect(throws: (any Error).self) { try root.memoryInventory() }
    try FileManager.default.removeItem(at: mail.appendingPathComponent(other.name))
    let wrong = Moment(
      id: item.id, place: PlaceBook.personal, date: item.date, content: item.content)
    try JSONEncoder().encode(wrong).write(to: url)
    #expect(throws: (any Error).self) { try root.memoryInventory() }
  }
}

@Test func inventoryReadsLegacyRecordsWithoutRewritingThem() throws {
  try withInventoryStore { root in
    let url = try root.protectedDirectory().appendingPathComponent("chair.json")
    let bytes = Data(#"{"version":1,"chair":{"name":"Example"}}"#.utf8)
    try bytes.write(to: url)
    #expect(try root.memoryInventory().map(\.kind) == [.room])
    #expect(try Data(contentsOf: url) == bytes)
    try Data([0]).write(to: url)
    #expect(throws: (any Error).self) { try root.memoryInventory() }
  }
}

@Test func inventoryRejectsLinksAndUnknownFiles() throws {
  try withInventoryStore { root in
    let directory = try root.protectedDirectory()
    let fm = FileManager.default
    let mail = directory.appendingPathComponent("Envelopes")
    try fm.createSymbolicLink(at: mail, withDestinationURL: directory)
    #expect(throws: (any Error).self) { try root.memoryInventory() }
    try fm.removeItem(at: mail)
    let extra = directory.appendingPathComponent("future.json")
    try Data([1]).write(to: extra)
    #expect(throws: (any Error).self) { try root.memoryInventory() }
    #expect(try Data(contentsOf: extra) == Data([1]))
  }
}

@Test func inventorySkipsOnlyUncommittedRecordFolders() throws {
  try withInventoryStore { root in
    let records = try root.protectedDirectory().appendingPathComponent("Records")
    let staging = records.appendingPathComponent("." + UUID().uuidString)
    try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
    let inventory = try root.memoryInventory()
    #expect(inventory.isEmpty)
    try Data([1]).write(to: records.appendingPathComponent("." + UUID().uuidString))
    #expect(throws: (any Error).self) { try root.memoryInventory() }
  }
}
