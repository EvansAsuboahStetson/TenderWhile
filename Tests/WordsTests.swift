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
