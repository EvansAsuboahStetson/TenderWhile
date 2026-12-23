import Foundation
import Testing

@testable import Room
@testable import ShareCore
@testable import Storage

@Test func shareOnlyOffersRealDestinations() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let root = ChairFile(directory: dir)
  #expect(try root.destinations().map(\.id) == [PlaceBook.lake])
  let second = UUID()
  try root.save(Chair(name: "Sample"))
  try root.createPlace(second, chair: Chair(name: "Sample"), preferences: RoomPreferences())
  let choices = try root.destinations()
  #expect(choices.map(\.id) == [PlaceBook.lake, second])
  #expect(choices[0].label != choices[1].label)
  try root.place(PlaceBook.personal).markVisited()
  #expect(try root.destinations().last?.id == PlaceBook.personal)
}

@Test func envelopeDeliveryAndRecovery() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let root = ChairFile(directory: dir)
  let id = UUID()
  let first = Moment(
    id: id, place: PlaceBook.lake, date: .distantPast, content: .thought("  Example  "))
  let second = Moment(
    id: UUID(), place: PlaceBook.lake, date: Date(), content: .photo(Data([1, 2])))
  try root.receive(first)
  try root.receive(second)
  #expect(try root.envelopes().map(\.id) == [second.id, id])
  #expect(try root.place(PlaceBook.personal).envelopes().isEmpty)
  try root.move(second.id, to: .drawer)
  try root.receive(second)
  #expect(try root.envelopes().first?.state == .drawer)
  try root.move(id, to: .kept)
  #expect(try root.moment(id) == first)
  #expect(try root.envelopes().last?.state == .kept)
  try root.removeMoment(id)
  #expect(try root.envelopes().count == 1)
  #expect(throws: (any Error).self) {
    try root.receive(Moment(id: UUID(), place: UUID(), date: Date(), content: .thought("Example")))
  }
  #expect(try root.room() == RoomRecord())
}

@Test func noEmptyOrOversizeShares() {
  #expect(!Moment.Content.thought(" \n ").valid)
  #expect(!Moment.Content.thought(String(repeating: "a", count: 1001)).valid)
  #expect(!Moment.Content.photo(Data()).valid)
  #expect(!Moment.Content.photo(Data(count: Moment.maxBytes + 1)).valid)
}
