import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func trayCanStayEmptyWithoutErasingTheArchive() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  let store = ChairFile(directory: folder)
  var room = RoomRecord()
  room.tray.empty = true
  room.tray.draft = .voice(Data([1, 2, 3]))
  try store.write(room)
  #expect(try store.room() == room)
  #expect(try store.read() == nil)
  try room.keep(.voice(Data([1, 2, 3])), id: UUID(), at: .distantPast)
  try store.write(room)
  let saved = try store.room()
  #expect(saved.tray.empty && saved.tray.draft == nil)
  #expect(saved.chair.words.first?.voice == Data([1, 2, 3]))
  #expect(throws: (any Error).self) { try room.keep(.voice(Data()), id: UUID(), at: .now) }
  #expect(room == saved)
  room.tray.empty = false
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
  try record.keep(.writing("Example"), id: UUID(), at: .distantPast)
  record.tray.draft = .writing("Draft")
  try store.write(record)
  var reopened = try store.room()
  reopened.tray.draft = nil
  reopened.tray.empty = true
  try store.write(reopened)
  #expect(try store.room().tray.empty)
  #expect(try store.room().tray.draft == nil)
  #expect(try store.read()?.words.map(\.text) == ["Example"])
  reopened.tray.draft = .writing("   ")
  #expect(throws: (any Error).self) { try store.write(reopened) }
  #expect(try store.room().tray.draft == nil)
}
