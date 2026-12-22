import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func placesPreserveTheExistingRoomAndIsolatePrivateRecords() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let root = ChairFile(directory: dir)
  var original = RoomRecord(chair: Chair(name: "Sample", photo: Data([42])))
  try original.chair.leave("First", id: UUID(), at: .distantPast, onTable: true)
  original.chair.day = MeaningfulDay(Date(), calendar: .current)
  try original.keep(.writing("Fixture"), id: UUID(), at: .distantPast)
  try root.write(original)
  #expect(try root.placeLabel() == "Sample")
  var amber = RoomPreferences()
  amber.light = .amber
  amber.lamp = 0.3
  try root.savePreferences(amber)
  var book = try root.places()
  #expect(book.start == PlaceBook.lake)
  let second = UUID()
  var rainy = RoomPreferences()
  rainy.light = .morning
  rainy.weather = .rain
  rainy.weatherLight = .morning
  try root.createPlace(second, chair: Chair(name: "Sample"), preferences: rainy)
  book = try root.places()
  #expect(book.start == second)
  let file = root.place(second)
  var other = try file.room()
  #expect(other.chair == Chair(name: "Sample") && other.tray.entries.isEmpty)
  let sheet = UUID()
  try other.chair.bring([Data([1])], id: sheet, at: .distantPast, onTable: true)
  try other.chair.inscribe("Fixture back", sheet: sheet, index: 0)
  try other.keep(.voice(Data([1, 2, 3])), id: UUID(), at: .distantPast)
  try file.write(other)
  #expect(try root.room() == original)
  #expect(try root.loadPreferences() == amber)
  #expect(try Visit(preferences: file.loadPreferences()).light(at: 12) == .morning)
  #expect(try root.place(PlaceBook.personal).room() == RoomRecord())
  #expect(throws: (any Error).self) {
    try root.createPlace(second, chair: Chair(), preferences: amber)
  }
  #expect(try file.room() == other)
  book.opening = .ask
  try root.savePlaces(book)
  #expect(try root.places().start == nil)
  book.opening = .mine
  try root.savePlaces(book)
  #expect(try root.places().start == PlaceBook.personal)
  try file.erase()
  #expect(try root.room() == original)
  #expect(try root.place(PlaceBook.lake).room() == original)
  #expect(PlaceBook.reminderID(second) != PlaceBook.reminderID(PlaceBook.personal))
  #expect(PlaceBook.reminderID(PlaceBook.lake) == "day.once")
}

@Test func invalidPlaceSelectionCannotBePersisted() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let file = ChairFile(directory: dir)
  var book = PlaceBook()
  book.last = UUID()
  #expect(throws: (any Error).self) { try file.savePlaces(book) }
  book.last = PlaceBook.lake
  book.additional = [PlaceBook.personal]
  #expect(throws: (any Error).self) { try file.savePlaces(book) }
  #expect(try file.places() == PlaceBook())
}

@Test func unnamedPlaceSurvivesReopeningAndFailedCreation() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let root = ChairFile(directory: dir)
  let id = UUID()
  try root.createPlace(id, chair: Chair(), preferences: RoomPreferences())
  #expect(try root.places().start == id)
  #expect(try root.place(id).placeLabel().isEmpty)
  let invalid = Chair(name: String(repeating: "a", count: 41))
  #expect(throws: (any Error).self) {
    try root.createPlace(UUID(), chair: invalid, preferences: RoomPreferences())
  }
  #expect(try root.places().additional == [id])
  try root.place(id).save(Chair(name: "Example"))
  #expect(try root.place(id).placeLabel() == "Example")
  #expect(try root.room() == RoomRecord())
}

@Test func environmentChangesOnlyTheSelectedPlacesScenery() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let root = ChairFile(directory: dir)
  let legacy = Data(
    #"{"version":1,"lamp":0.37,"weather":"Rain","light":"amber","weatherLight":"morning"}"#.utf8)
  let settings = try JSONDecoder().decode(RoomPreferences.self, from: legacy)
  #expect(settings.environment == .lake)
  try root.savePreferences(settings)
  let id = UUID()
  var chair = Chair(name: "Example", photo: Data([1]))
  try chair.leave("Fixture", id: UUID(), at: .distantPast, onTable: true)
  chair.day = MeaningfulDay(Date(), calendar: .current)
  try root.createPlace(id, chair: chair, preferences: settings)
  let room = root.place(id)
  var record = try room.room()
  try record.keep(.voice(Data([4, 5])), id: UUID(), at: .distantPast)
  try room.write(record)
  var visit = Visit(preferences: settings)
  visit.send(.sit)
  for world in [Habitat.ocean, .forest, .city, .lake] {
    visit.send(.environment(world))
    try room.savePreferences(visit.preferences)
    var expected = settings
    expected.environment = world
    #expect(try room.loadPreferences() == expected)
    #expect(try root.loadPreferences() == settings)
    #expect(try room.room() == record)
    #expect(visit.place == .chair)
    #expect(visit.environmentSound(active: true) == nil)
    visit.send(.toggleEnvironmentSound)
    #expect(visit.environmentSound(active: true) == world)
    #expect(visit.environmentSound(active: false) == nil)
    visit.interrupt()
  }
  #expect(visit.preferences == settings)
}

@Test func changingSceneryDuringAVisitKeepsTheSceneAndRespectsSilence() {
  var visit = Visit()
  visit.send(.together(.beside, reduced: true))
  let sky = visit.weather
  visit.send(.environment(.forest))
  #expect(visit.scene == .beside && visit.weather == sky)
  #expect(visit.environmentSound(active: true) == nil)
  visit.send(.toggleEnvironmentSound)
  visit.send(.environment(.city))
  #expect(visit.environmentSound(active: true) == .city)
  #expect(visit.soundscape(active: true) == nil)
  visit.send(.toggleMotion)
  #expect(visit.environmentSound(active: true) == nil)
  visit.send(.toggleMotion)
  visit.send(.leave)
  visit.send(.enter)
  visit.send(.sit)
  #expect(visit.environmentSound(active: true) == nil)
  #expect(visit.preferences.environment == .city)
  #expect(visit.followsTime)
}
