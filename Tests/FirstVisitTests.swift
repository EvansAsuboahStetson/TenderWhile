import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func firstVisitDoesNotReplaceAnExistingPlace() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = ChairFile(directory: dir)
  #expect(try store.needsWelcome(resuming: false))
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  try Data([1]).write(to: dir.appendingPathComponent("share-ready"))
  #expect(try !store.needsWelcome(resuming: false))
  #expect(try store.needsWelcome(resuming: true))
  var book = PlaceBook()
  book.last = VisitIntention.myself.destination
  try store.savePlaces(book)
  #expect(try !store.needsWelcome(resuming: true))
  #expect(try store.places().start == PlaceBook.personal)
}

@Test func firstVisitDestinationsUseExistingRooms() {
  #expect(VisitIntention.myself.destination == PlaceBook.personal)
  for choice in [VisitIntention.someone, .memory, .explore] {
    #expect(choice.destination == PlaceBook.lake)
  }
}

@Test func aBelongingMakesTheRoomPersonal() throws {
  var room = RoomRecord()
  try room.place(Belonging(spot: .table, source: .keepsake(.tea)))
  #expect(!room.offersIntroduction(personal: false, hasMail: false))
}
