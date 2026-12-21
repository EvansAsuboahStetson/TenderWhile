import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func chairChangesAndRemoval() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = ChairFile(directory: dir)
  #expect(try store.read() == nil)
  let image = Data([1, 2, 3])
  for chair in [Chair(name: " Sample "), Chair(name: "Sample", photo: image), Chair(photo: image)] {
    try store.save(chair)
    #expect(try ChairFile(directory: dir).read() == chair.normalized)
  }
  #expect(throws: (any Error).self) { try store.save(Chair(name: "  ")) }
  #expect(throws: (any Error).self) {
    try store.save(Chair(name: String(repeating: "x", count: 41)))
  }
  #expect(try ChairFile(directory: dir.appendingPathComponent("other")).read() == nil)
  try store.erase()
  try store.erase()
  #expect(try store.read() == nil)
  #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
}
@Test func unsupportedRecordsAreNeverOverwritten() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = ChairFile(directory: dir)
  try store.save(Chair(name: "Sample"))
  let url = dir.appendingPathComponent("chair.json")
  for bytes in [Data("{}".utf8), Data(#"{"version":99,"chair":{"name":"Sample"}}"#.utf8)] {
    try bytes.write(to: url)
    #expect(throws: (any Error).self) { try store.read() }
    #expect(throws: (any Error).self) { try store.save(Chair(name: "Test")) }
    #expect(try Data(contentsOf: url) == bytes)
  }
  try store.erase()
}

@Test func unnamedIsAnExplicitChoiceAcrossRelaunch() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  let store = ChairFile(directory: folder)
  #expect(!Chair().valid)
  try store.save(.unnamed)
  var saved = try #require(try ChairFile(directory: folder).read())
  #expect(saved == .unnamed)
  #expect(saved.details == Chair())
  #expect(saved.withDetails(Chair(name: "Sample")) == Chair(name: "Sample"))
  #expect(saved.withDetails(Chair(photo: Data([1]))) == Chair(photo: Data([1])))
  let id = UUID()
  try saved.leave("Example", id: id, at: .distantPast)
  #expect(saved.withDetails(Chair()).words == saved.words)
  saved.remove(id)
  #expect(saved == .unnamed)
  #expect(saved.withDetails(Chair()) == Chair())
  try store.erase()
  #expect(try store.read() == nil)
}

@Test func previousChairWithoutChoiceStillLoads() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  try Data(#"{"version":2,"chair":{"name":"Sample","words":[]}}"#.utf8).write(
    to: folder.appendingPathComponent("chair.json"))
  #expect(try ChairFile(directory: folder).read() == Chair(name: "Sample"))
}
