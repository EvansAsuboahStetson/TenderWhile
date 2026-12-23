import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func recordsBelongToTheirOwnPlace() throws {
  let root = ChairFile(
    directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
  defer { try? FileManager.default.removeItem(at: root.directory) }
  let a = root.place(PlaceBook.lake)
  let b = root.place(PlaceBook.personal)
  let song = RoomSong(title: "Sample", source: .file("m4a"))
  let bytes = Data([1, 2, 3])
  try a.addSong(song, audio: bytes)
  #expect(try a.songs() == [song])
  #expect(try b.songs().isEmpty)
  #expect(throws: (any Error).self) { try a.addSong(song, audio: bytes) }
  var edited = song
  edited.note = "Example"
  edited.photo = Data([4])
  try a.saveSleeve(edited)
  #expect(try a.songs() == [edited])
  #expect(try Data(contentsOf: a.audioURL(edited)) == bytes)
  try b.addSong(song, audio: bytes)
  try a.removeSong(edited)
  #expect(try a.songs().isEmpty)
  #expect(try b.songs() == [song])
  #expect(!FileManager.default.fileExists(atPath: try a.audioURL(song).path))
}
@Test func rejectInvalidSleevesAndPaths() throws {
  let root = ChairFile(
    directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
  defer { try? FileManager.default.removeItem(at: root.directory) }
  let bad = RoomSong(title: "Test", source: .file("../chair.json"))
  #expect(throws: (any Error).self) { try root.addSong(bad, audio: Data([1])) }
  #expect(throws: (any Error).self) {
    try root.addSong(RoomSong(title: "Test", source: .file("wav")), audio: nil)
  }
  var record = RoomSong(title: "Sample", source: .library(42))
  try root.addSong(record, audio: nil)
  record.note = String(repeating: "x", count: 4001)
  #expect(throws: (any Error).self) { try root.saveSleeve(record) }
  #expect(try root.songs().first?.note == "")
}

@Test func instrumentalSleevesCanBeClearedWithoutRemovingChairOrOtherAudio() throws {
  let root = ChairFile(
    directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
  defer { try? FileManager.default.removeItem(at: root.directory) }
  try root.save(Chair(name: "Example"))
  var sleeve = RoomSong.included
  sleeve.note = "Fixture"
  try root.saveSleeve(sleeve)
  let song = RoomSong(title: "Second record", source: .library(10))
  try root.addSong(song, audio: nil)
  #expect(try root.songs() == [song, sleeve])
  try root.removeSong(sleeve)
  #expect(try root.songs() == [song])
  #expect(try root.read()?.name == "Example")
  #expect(try root.place(PlaceBook.personal).songs().isEmpty)
}

@Test func songSoundsNearTheSeatWhereItWasStarted() {
  var sound = RecordPosition()
  #expect(!sound.distant)
  sound.outside = true
  #expect(sound.distant)
  sound.startHere()
  #expect(!sound.distant)
  sound.outside = false
  #expect(sound.distant)
  sound.startHere()
  #expect(!sound.distant)
}
