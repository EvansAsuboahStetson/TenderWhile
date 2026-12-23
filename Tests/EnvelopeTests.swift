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

@Test func envelopeNotesSurviveMovesAndDisappearWithTheirEnvelope() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let root = ChairFile(directory: dir)
  let sample = Moment(id: UUID(), place: PlaceBook.lake, date: Date(), content: .photo(Data([1])))
  let legacy = try JSONEncoder().encode(sample)
  #expect(!String(decoding: legacy, as: UTF8.self).contains("voice"))
  let original = try JSONDecoder().decode(Moment.self, from: legacy)
  #expect(original.voice == nil && original.words == nil)
  var draft = original
  draft.unfinished = true
  try root.receive(draft)
  try root.move(draft.id, to: .drawer)
  var sealed = draft
  sealed.unfinished = nil
  sealed.words = "Sample"
  sealed.voice = Data([42])
  try root.seal(sealed)
  try root.receive(draft)
  #expect(try root.moment(draft.id) == sealed)
  #expect(try root.envelopes().first?.state == .drawer)
  #expect(throws: (any Error).self) { try root.place(PlaceBook.personal).seal(sealed) }
  var invalid = sealed
  invalid.voice = Data(count: Moment.voiceLimit + 1)
  #expect(throws: (any Error).self) { try root.seal(invalid) }
  invalid.voice = nil
  invalid.words = String(repeating: "x", count: 1001)
  #expect(throws: (any Error).self) { try root.seal(invalid) }
  #expect(try root.moment(draft.id) == sealed)
  try root.seal(original)
  #expect(try root.moment(draft.id).voice == nil)
  try root.seal(sealed)
  try root.removeMoment(draft.id)
  #expect(throws: (any Error).self) { try root.moment(draft.id) }
  #expect(try root.room() == RoomRecord())
}
