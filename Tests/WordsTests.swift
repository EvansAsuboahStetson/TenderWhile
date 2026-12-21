import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func wordsSurviveLegacyUpgradeAndDetailChanges() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  let file = folder.appendingPathComponent("chair.json")
  let legacy = Data(#"{"version":1,"chair":{"name":"Sample","photo":"AQID"}}"#.utf8)
  try legacy.write(to: file)
  let store = ChairFile(directory: folder)
  var value = try #require(try store.read())
  #expect(value == Chair(name: "Sample", photo: Data([1, 2, 3])))
  #expect(try Data(contentsOf: file) == legacy)
  let id = UUID()
  let time = Date(timeIntervalSince1970: 123)
  try value.leave("First\nline", id: id, at: time)
  try value.leave("Second", id: UUID(), at: time)
  try store.save(value)
  let saved = try #require(try ChairFile(directory: folder).read())
  #expect(saved == value)
  #expect(saved.words.map(\.text) == ["Second", "First\nline"])
  #expect(saved.words.last?.date == time)
  var anonymous = saved.withDetails(Chair())
  #expect(anonymous.details == Chair())
  #expect(anonymous.words == saved.words)
  try store.save(anonymous)
  #expect(try store.read() == anonymous)
  anonymous.remove(id)
  try store.save(anonymous)
  #expect(try store.read()?.words.map(\.text) == ["Second"])
  try store.erase()
  #expect(try store.read() == nil)
}
@Test func invalidEntriesDoNotChangeChair() throws {
  var value = Chair(name: "Sample")
  let id = UUID()
  try value.leave("Sample", id: id, at: .distantPast)
  let initial = value
  #expect(throws: (any Error).self) { try value.leave(" \n ", id: UUID(), at: .distantPast) }
  #expect(throws: (any Error).self) { try value.leave("Other", id: id, at: .distantPast) }
  #expect(value == initial)
}

@Test func foldedPaperSurvivesReloadWithoutExposingOtherSheets() throws {
  var chair = Chair.unnamed
  let first = UUID()
  let second = UUID()
  try chair.leave("Sample A", id: first, at: .distantPast, onTable: true)
  try chair.leave("Private", id: UUID(), at: .distantPast)
  #expect(chair.paperID == first)
  try chair.leave("Sample B", id: second, at: .distantPast, onTable: true)
  var saved = try JSONDecoder().decode(Chair.self, from: JSONEncoder().encode(chair))
  #expect(saved.paperID == second && saved.words.count == 3)
  saved.remove(first)
  #expect(saved.paperID == second)
  saved.putAway()
  #expect(saved.paperID == nil && saved.words.count == 2)
  chair.remove(second)
  #expect(chair.paperID == nil && chair.words.count == 2)
}

@Test func oldWordsStayInDrawerAndBrokenReferencesFailClosed() throws {
  var chair = Chair.unnamed
  try chair.leave("Fixture", id: UUID(), at: .distantPast)
  let data = try JSONEncoder().encode(chair)
  let old = try JSONDecoder().decode(Chair.self, from: data)
  #expect(old.valid && old.paperID == nil)
  var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
  json["paperID"] = UUID().uuidString
  let broken = try JSONDecoder().decode(
    Chair.self, from: JSONSerialization.data(withJSONObject: json))
  #expect(!broken.valid)
}

@Test func tableAndDrawerPersistSeparatelyFromTheStone() throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory) }
  let file = ChairFile(directory: directory)
  var room = RoomRecord()
  let id = UUID()
  try room.chair.leave("Paper", id: id, at: .distantPast, onTable: true)
  try room.keep(.writing("Stone"), id: UUID(), at: .distantPast)
  try file.write(room)
  var restored = try ChairFile(directory: directory).room()
  #expect(restored.chair.paperID == id)
  restored.tray.throwAway()
  try file.write(restored)
  #expect(try file.room().chair == room.chair)
  restored.chair.putAway()
  try file.write(restored)
  #expect(try file.room().chair.paperID == nil)
  #expect(try file.room().chair.words.first?.id == id)
  restored.chair.remove(id)
  try file.write(restored)
  #expect(try file.room().chair == Chair())
}
