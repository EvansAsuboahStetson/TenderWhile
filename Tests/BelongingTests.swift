import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func belongingsUpgradeWithoutRewritingOldData() throws {
  let bytes = Data(
    #"{"version":7,"chair":{"name":"Sample","words":[]},"tray":{"empty":false,"entries":[]}}"#.utf8)
  let room = try JSONDecoder().decode(RoomRecord.self, from: bytes).upgraded()
  #expect(room.valid && room.version == 8)
  #expect(room.things.isEmpty && room.chair.name == "Sample")
}

@Test func belongingsRejectCollisionsAndInvalidSizes() throws {
  var room = RoomRecord()
  var cup = Belonging(spot: .table, source: .keepsake(.tea))
  try room.place(cup)
  let book = Belonging(spot: .table, source: .keepsake(.book))
  #expect(throws: (any Error).self) { try room.place(book) }
  cup.scale = .nan
  #expect(throws: (any Error).self) { try room.place(cup) }
  cup.scale = 1
  cup.spot = .chair
  try room.place(cup)
  #expect(room.things == [cup])
  cup.story = String(repeating: "x", count: 2001)
  #expect(throws: (any Error).self) { try room.place(cup) }
  #expect(!Belonging(spot: .chair, source: .photo(Data([1]))).valid)
}

@Test func belongingsSurviveBackupAndRecoverWithoutOverwriting() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = ChairFile(directory: dir.appendingPathComponent("Live"))
  let target = ChairFile(directory: dir.appendingPathComponent("Restored"))
  var room = RoomRecord()
  var item = Belonging(spot: .sill, source: .keepsake(.flower))
  item.story = "On the kitchen windowsill"
  item.tint = .sage
  item.offset = 0.4
  item.move(to: CGPoint(x: 770, y: 1150))
  try room.place(item)
  let bytes = try #require(
    Data(
      base64Encoded:
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a3e0AAAAASUVORK5CYII="
    ))
  let photo = Belonging(spot: .wall, source: .photo(bytes))
  try room.place(photo)
  try store.write(room)
  let url = dir.appendingPathComponent("Test.tenderwhile")
  let password = "test backup passphrase"
  _ = try store.exportBackup(to: url, password: password, appVersion: "0.1")
  let preview = try target.validateBackup(at: url, password: password)
  try target.restoreBackup(at: url, password: password, confirming: preview)
  #expect(try target.room() == room)
  #expect(try target.place(PlaceBook.personal).room().things.isEmpty)
  var remaining = room
  remaining.removeThing(item.id)
  try store.writeRecoverably(remaining)
  #expect(try store.room().things == [photo])
  let removed = try #require(store.deletedItems().first)
  var other = remaining
  try other.place(Belonging(spot: .sill, source: .keepsake(.card)))
  try store.write(other)
  #expect(throws: (any Error).self) { try store.recover(removed) }
  #expect(try store.room() == other)
  try store.write(remaining)
  try store.recover(removed)
  #expect(try store.room().things == [photo, item])
}

@Test func draggingUsesTheSeatedViewAndPreservesTheStartingSpot() throws {
  var cup = Belonging(spot: .table, source: .keepsake(.tea))
  cup.offset = -0.5
  let data = try JSONEncoder().encode(cup)
  let old = try JSONDecoder().decode(Belonging.self, from: data)
  #expect(old.position == nil)
  let size = CGSize(width: 336, height: 672)
  var moved = old.translated(by: CGSize(width: -50, height: -100), in: size)
  #expect(moved.anchor == CGPoint(x: 797, y: 1190))
  #expect(
    moved
      == old.translated(by: CGSize(width: -25, height: -50), in: CGSize(width: 168, height: 336)))
  moved.position = nil
  #expect(moved == old)
}

@Test func draggedItemsStayInViewAndInvalidSavesAreRejected() throws {
  var book = Belonging(spot: .chair, source: .keepsake(.book))
  book.move(to: CGPoint(x: -10000, y: 9000))
  #expect(book.anchor == CGPoint(x: 270, y: 1880))
  book.move(to: CGPoint(x: 9000, y: -10000))
  #expect(book.anchor == CGPoint(x: 1330, y: 360))
  #expect(book.valid)
  book.position = .init(x: 700, y: -1)
  var room = RoomRecord()
  #expect(throws: (any Error).self) { try room.place(book) }
}
