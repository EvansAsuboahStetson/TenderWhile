import Foundation
import Testing

@testable import Room
@testable import ShareCore
@testable import Storage

private func withDeletionStore(_ body: (ChairFile) throws -> Void) throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  try body(ChairFile(directory: dir.appendingPathComponent("Root")))
}

@Test func deletedPlaceRestoresAllAssetsAndRouting() throws {
  try withDeletionStore { root in
    let id = UUID()
    try root.save(Chair(name: "Original"))
    try root.createPlace(id, chair: Chair(name: "Sample"), preferences: RoomPreferences())
    let song = RoomSong(title: "Audio", source: .file("m4a"))
    try root.place(id).addSong(song, audio: Data([1, 2]))
    let letter = Moment(id: UUID(), place: id, date: .now, content: .thought("Sample"))
    try root.receive(letter)
    try root.removePlace(id)
    #expect(try root.places().last == PlaceBook.lake)
    #expect(try !root.destinations().contains { $0.id == id })
    #expect(try !root.memoryInventory().contains { $0.place == id })
    #expect(throws: (any Error).self) { try root.receive(letter) }
    let item = try #require(root.deletedItems().first)
    try root.recover(item)
    #expect(try root.place(id).songs() == [song])
    #expect(try root.place(id).moment(letter.id) == letter)
    #expect(try root.read()?.name == "Original")
    #expect(try root.deletedItems().isEmpty)
  }
}

@Test func resettingBuiltInsKeepsOtherPlacesAndRefusesOverwrite() throws {
  for id in [PlaceBook.lake, PlaceBook.personal] {
    try withDeletionStore { root in
      let other = UUID()
      try root.createPlace(other, chair: Chair(name: "Other"), preferences: RoomPreferences())
      try root.place(id).save(Chair(name: "Old"))
      try root.removePlace(id)
      let item = try #require(root.deletedItems().first)
      #expect(try root.place(id).room() == RoomRecord())
      try root.place(id).save(Chair(name: "New"))
      #expect(throws: (any Error).self) { try root.recover(item) }
      #expect(try root.place(id).read()?.name == "New")
      #expect(try root.place(other).read()?.name == "Other")
      try root.purge(item)
      #expect(try root.deletedItems().isEmpty)
      #expect(throws: (any Error).self) { try root.recover(item) }
    }
  }
}

@Test func recoverChairAndStoneWithoutLosingLaterEntries() throws {
  try withDeletionStore { root in
    var value = RoomRecord(chair: Chair(name: "Name"))
    let id = UUID()
    try value.chair.bring([Data([1])], id: id, at: .now, onTable: true)
    try value.chair.inscribe("Back", sheet: id, index: 0)
    try value.chair.leave("Old", id: UUID(), at: .now)
    try value.keep(.voice(Data([1])), id: UUID(), at: .now)
    value.tray.draft = .writing("Draft")
    try root.write(value)
    value.chair = Chair()
    value.tray.throwAway()
    try root.writeRecoverably(value)
    let deleted = try #require(root.deletedItems().first)
    #expect(try root.memoryInventory().count == 1)
    try value.chair.leave("New", id: UUID(), at: .now)
    try root.write(value)
    try root.recover(deleted)
    let result = try root.room()
    #expect(result.chair.words.map(\.text) == ["New", "Old"])
    #expect(result.chair.sheets.first?.back(0) == "Back")
    #expect(result.tray.entries.count == 1 && result.tray.draft == .writing("Draft"))
    #expect(!result.tray.empty)
  }
}

@Test func deletedSongAndEnvelopeCanReturnToTheirPlace() throws {
  try withDeletionStore { root in
    let song = RoomSong(title: "Sample", source: .file("wav"))
    try root.addSong(song, audio: Data([4]))
    let item = Moment(id: UUID(), place: PlaceBook.lake, date: .now, content: .thought("Hello"))
    try root.receive(item)
    try root.move(item.id, to: .drawer)
    try root.recycleSong(song)
    try root.recycleMoment(item.id)
    #expect(try root.memoryInventory().isEmpty)
    let deleted = try root.deletedItems()
    #expect(deleted.count == 2)
    for entry in deleted { try root.recover(entry) }
    #expect(try root.songs() == [song])
    #expect(try root.envelopes().first?.state == .drawer)
  }
}

@Test func draftAndInscriptionRecoveryRespectsNewerValues() throws {
  try withDeletionStore { root in
    var room = RoomRecord()
    let id = UUID()
    try room.chair.bring([Data([3])], id: id, at: .now, onTable: false)
    try room.chair.inscribe("Old", sheet: id, index: 0)
    room.tray.draft = .writing("First")
    try root.write(room)
    try room.chair.inscribe("", sheet: id, index: 0)
    room.tray.discardDraft()
    try root.writeRecoverably(room)
    let item = try #require(root.deletedItems().first)
    room.tray.draft = .writing("Second")
    try root.write(room)
    #expect(throws: (any Error).self) { try root.recover(item) }
    #expect(try root.room() == room)
    room.tray.discardDraft()
    try root.write(room)
    try root.recover(item)
    let restored = try root.room()
    #expect(restored.tray.draft == .writing("First"))
    #expect(restored.chair.sheets.first?.back(0) == "Old")
  }
}

@Test func convertedDraftAndRemovedPlaceStayOutOfExports() throws {
  try withDeletionStore { root in
    var room = RoomRecord()
    room.tray.draft = .writing("Draft")
    try root.write(room)
    try room.keep(.writing("Draft"), id: UUID(), at: .now)
    try root.writeRecoverably(room)
    #expect(try root.deletedItems().isEmpty)
    let id = UUID()
    try root.createPlace(id, chair: Chair(name: "Hidden"), preferences: RoomPreferences())
    try root.removePlace(id)
    let output = root.directory.deletingLastPathComponent().appendingPathComponent(
      "Sample.tenderwhile")
    let manifest = try root.exportBackup(
      to: output, password: "Example sample backup", appVersion: "1")
    #expect(!manifest.places.contains(id))
    #expect(try root.deletedItems().count == 1)
    #expect(try root.room() == room)
  }
}

@Test func removedPlaceKeepsItsOwnEarlierDeletions() throws {
  try withDeletionStore { root in
    let id = UUID()
    try root.createPlace(id, chair: Chair(name: "Sample"), preferences: RoomPreferences())
    let store = root.place(id)
    var value = try store.room()
    let note = UUID()
    try value.chair.leave("Private", id: note, at: .now)
    try store.write(value)
    value.chair.remove(note)
    try store.writeRecoverably(value)
    let letter = try #require(root.deletedItems().first)
    try root.removePlace(id)
    let place = try #require(root.deletedItems().first)
    #expect(place.isPlace)
    #expect(throws: (any Error).self) { try root.recover(letter) }
    try root.recover(place)
    try root.recover(letter)
    #expect(try store.room().chair.words.first?.text == "Private")
    #expect(try root.room() == RoomRecord())
  }
}
