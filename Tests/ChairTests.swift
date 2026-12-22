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

@Test func roomChoicesSurviveRelaunchWithoutRestoringASceneOrSound() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = ChairFile(directory: dir)
  var v = Visit(preferences: try store.loadPreferences())
  #expect(v.followsTime)
  v.send(.lighting(.amber))
  v.send(.dim(0.28))
  v.send(.weather(.snow))
  v.send(.toggleWeatherAudio)
  let baseline = v.preferences
  v.send(.together(.morning, reduced: true))
  v.send(.dim(1))
  #expect(v.preferences == baseline)
  try store.savePreferences(v.preferences)
  var restored = Visit(preferences: try ChairFile(directory: dir).loadPreferences())
  #expect(restored.place == .room && restored.scene == nil && !restored.weatherAudio)
  #expect(restored.weather == .snow && restored.brightness(for: .midnight) == 0.28)
  restored.send(.weather(nil))
  #expect(restored.light(at: 3) == .amber)
  restored.send(.lighting(nil))
  try store.savePreferences(restored.preferences)
  var automatic = Visit(preferences: try store.loadPreferences())
  #expect(
    automatic.followsTime && automatic.light(at: 8) == .morning
      && automatic.light(at: 23) == .midnight)
  #expect(automatic.brightness(for: .morning) == 0.28)
  automatic.send(.automaticLamp)
  try store.savePreferences(automatic.preferences)
  #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
}

@Test func invalidSettingsCannotOverwriteMemoriesOrFutureSettings() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = ChairFile(directory: dir)
  try store.save(.unnamed)
  let url = dir.appendingPathComponent("atmosphere.json")
  for data in [
    Data(#"{"version":2}"#.utf8), Data(#"{"version":1,"lamp":2}"#.utf8),
    Data(#"{"version":1,"weather":"bad"}"#.utf8),
  ] {
    try data.write(to: url)
    #expect(throws: (any Error).self) { try store.loadPreferences() }
    #expect(throws: (any Error).self) { try store.savePreferences(RoomPreferences()) }
    #expect(try Data(contentsOf: url) == data)
    #expect(try store.read() == .unnamed)
  }
}
