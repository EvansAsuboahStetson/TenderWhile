import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func recordingsAreKeptOnlyWithTheStone() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  let store = ChairFile(directory: folder)
  var room = RoomRecord()

  room.tray.draft = .voice(Data([1, 2, 3]))
  try store.write(room)
  #expect(try store.room() == room)
  #expect(try store.read() == nil)
  try room.keep(.voice(Data([1, 2, 3])), id: UUID(), at: .distantPast)
  try store.write(room)
  let saved = try store.room()
  #expect(!saved.tray.empty && saved.tray.draft == nil)
  #expect(saved.tray.entries.first?.voice == Data([1, 2, 3]))
  #expect(throws: (any Error).self) { try room.keep(.voice(Data()), id: UUID(), at: .now) }
  #expect(room == saved)
  #expect(saved.chair == Chair())
  room.tray.draft = .writing("Sample")
  try store.write(room)
  #expect(try store.room() == room)
  try store.erase()
  #expect(try store.room() == RoomRecord())
}

@Test func trayJourney() {
  var visit = Visit()
  visit.send(.sit)
  visit.send(.hold)
  visit.send(.rollStone)
  visit.send(.glide(-1))
  #expect(!visit.holdingStone && visit.landing == .glide(-1))
  visit.send(.finishLanding)
  #expect(visit.place == .stone)
  visit.send(.setDown)
  #expect(visit.place == .chair)
  #expect(TrayMotion.travel(0) == 0)
  #expect(TrayMotion.travel(0.38) > 0.95)
  #expect(abs(TrayMotion.travel(1)) < 0.001)
}

@Test func discardAndKeepAreSeparateAcrossRelaunch() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  let store = ChairFile(directory: folder)
  var record = RoomRecord(chair: .unnamed)
  try record.chair.leave("Example", id: UUID(), at: .distantPast)
  try record.keep(.writing("Stone only"), id: UUID(), at: .now)
  try record.keep(.voice(Data([7, 8])), id: UUID(), at: .now)
  record.tray.draft = .writing("Draft")
  try store.write(record)
  var reopened = try store.room()
  #expect(reopened.tray.entries.count == 2)
  #expect(reopened.tray.deletionWarning().contains("1 note"))
  #expect(reopened.tray.deletionWarning().contains("1 recording"))
  #expect(reopened.tray.deletionWarning().contains("draft"))
  reopened.tray.throwAway()
  try store.write(reopened)
  #expect(try store.room().tray.empty)
  #expect(try store.room().tray.draft == nil)
  #expect(try store.read()?.words.map(\.text) == ["Example"])
  #expect(try store.room().tray.entries.isEmpty)
  #expect(throws: (any Error).self) { try reopened.keep(.writing("Example"), id: UUID(), at: .now) }
  reopened.tray.bringStone()
  try store.write(reopened)
  #expect(try store.room().tray == Tray())
  reopened.tray.draft = .writing("   ")
  #expect(throws: (any Error).self) { try store.write(reopened) }
  #expect(try store.room().tray.draft == nil)
}

@Test func previousSharedArchiveRemainsWithChair() throws {
  let old =
    #"{"version":3,"chair":{"name":"Example","words":[{"id":"CA029D24-F1DD-41F7-A16F-86E6ACD35B71","text":"Old","date":42}]},"tray":{"empty":false,"draft":{"writing":{"_0":"Old draft"}}}}"#
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  let file = folder.appendingPathComponent("chair.json")
  try Data(old.utf8).write(to: file)
  let store = ChairFile(directory: folder)
  var record = try store.room()
  #expect(record.tray.draft == .writing("Old draft"))
  #expect(try Data(contentsOf: file) == Data(old.utf8))
  record.tray.throwAway()
  try store.write(record)
  #expect(try store.room().chair.words.first?.text == "Old")
  #expect(try store.room().tray.empty)
}

@Test func clearingChairLeavesStoneIntact() throws {
  var value = RoomRecord(chair: .unnamed)
  try value.keep(.writing("Stone"), id: UUID(), at: .now)
  value.tray.draft = .voice(Data([1]))
  let before = value.tray
  value.chair = Chair()
  #expect(value.valid && value.tray == before)
  #expect(value.tray.deletionWarning(includingDraft: true).contains("draft"))
}

@Test func oldDraftRecoveryEndsWhenPreviousStoneIsDiscarded() throws {
  let data = Data(
    #"{"version":3,"chair":{"name":"","words":[]},"tray":{"empty":true,"draft":{"writing":{"_0":"Example"}}}}"#
      .utf8)
  var tray = try RoomRecord.previous(data).tray
  #expect(tray.empty)
  tray.bringStone()
  #expect(tray.draft == .writing("Example"))
  tray.throwAway()
  tray.bringStone()
  #expect(tray == Tray())
}
