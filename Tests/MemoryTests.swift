import Foundation
import Testing

@testable import Room
@testable import Storage

private let samples = (1...4).map { Data([UInt8($0)]) }

@Test func oneTableKeepsOrderedSheetsAndFaceDownCards() throws {
  var chair = Chair(name: "Sample", photo: Data([3]))
  let first = UUID()
  let second = UUID()
  let card = UUID()
  try chair.bring(samples, id: first, at: .distantPast, onTable: true)
  try chair.bring(Array(samples.reversed()), id: second, at: .distantPast, onTable: false)
  #expect(chair.tableSheet?.prints == samples && chair.photo == Data([3]))
  try chair.display(second)
  #expect(chair.tableSheet?.prints == Array(samples.reversed()))
  try chair.leave("Fixture", id: card, at: .distantPast, onTable: true)
  #expect(chair.tableSheet == nil && chair.paperID == card && chair.sheets.count == 2)
  try chair.display(first)
  #expect(chair.paperID == nil && chair.words.first?.id == card)
  chair.removeSheet(second)
  #expect(chair.tableSheet?.id == first)
  chair.putAway()
  #expect(chair.tableSheet == nil && chair.sheets.count == 1)
  try chair.display(first)
  chair.removeSheet(first)
  #expect(chair.tableSheet == nil && chair.sheets.isEmpty && chair.valid)
}

@Test func invalidPrintsDoNotReplaceSavedSheet() throws {
  var c = Chair.unnamed
  let id = UUID()
  try c.bring(samples, id: id, at: .distantPast, onTable: true)
  let initial = c
  for group in [
    [], [Data()], samples + samples, [Data(), Data([1])],
    [Data(repeating: 1, count: 1_250_001), Data([1])],
  ] {
    #expect(throws: (any Error).self) {
      try c.bring(group, id: UUID(), at: .distantPast, onTable: true)
    }
  }
  #expect(throws: (any Error).self) { try c.display(UUID()) }
  #expect(throws: (any Error).self) {
    try c.bring(samples, id: id, at: .distantPast, onTable: true)
  }
  #expect(c == initial)
}

@Test func sheetsPersistAcrossVisitsAndStoneDisposal() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  let file = ChairFile(directory: dir)
  let old = Data(
    #"{"version":4,"chair":{"name":"Sample","words":[]},"tray":{"empty":false,"entries":[]}}"#.utf8)
  try old.write(to: dir.appendingPathComponent("chair.json"))
  var value = try file.room()
  try value.keep(.writing("Fixture"), id: UUID(), at: .distantPast)
  let original = value.tray
  for count in 1...4 {
    let group = Array(samples.prefix(count))
    try value.chair.bring(group, id: UUID(), at: .distantPast, onTable: true)
    try file.write(value)
    value = try file.room()
    #expect(value.chair.tableSheet?.prints == group && value.tray == original)
  }
  value.tray.throwAway()
  try file.write(value)
  #expect(try file.room().chair.sheets.count == 4)
  value.chair = Chair()
  try file.write(value)
  #expect(try file.room().chair.sheets.isEmpty)
}

@Test func writingBeforeNamingDoesNotSkipTheInvitation() throws {
  var chair = Chair()
  try chair.leave("Sample", id: UUID(), at: .distantPast, onTable: true)
  #expect(!chair.hasChosenSeat)
  #expect(chair.withDetails(.unnamed).hasChosenSeat)
  #expect(chair.withDetails(Chair(name: "Sample")).hasChosenSeat)
  #expect(chair.withDetails(Chair(photo: Data([1]))).hasChosenSeat)
}

@Test func backsStayWithIndividualPrints() throws {
  var chair = Chair.unnamed
  let id = UUID()
  try chair.bring(samples, id: id, at: .distantPast, onTable: true)
  try chair.inscribe("  Sunday  ", sheet: id, index: 2)
  try chair.inscribe("Lake", sheet: id, index: 0)
  chair.putAway()
  chair = try JSONDecoder().decode(Chair.self, from: JSONEncoder().encode(chair))
  #expect(chair.sheets.first?.back(2) == "Sunday")
  #expect(chair.sheets.first?.back(1) == "")
  #expect(chair.tableSheet == nil && chair.words.isEmpty)
  let before = chair
  for index in [-1, 4] {
    #expect(throws: (any Error).self) { try chair.inscribe("x", sheet: id, index: index) }
  }
  #expect(throws: (any Error).self) { try chair.inscribe("x", sheet: UUID(), index: 0) }
  #expect(chair == before)
  try chair.inscribe("", sheet: id, index: 2)
  try chair.display(id)
  #expect(chair.tableSheet?.back(2) == "")
  #expect(chair.tableSheet?.back(0) == "Lake")
  chair.removeSheet(id)
  #expect(chair == Chair.unnamed)
}

@Test func legacyCollageUpgradesWithPrivateBacks() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let file = ChairFile(directory: dir)
  let url = dir.appendingPathComponent("chair.json")
  let old = Data(
    #"{"version":5,"chair":{"name":"Sample","words":[],"collection":[{"id":"CA029D24-F1DD-41F7-A16F-86E6ACD35B71","date":42,"prints":["AQ==","Ag=="]}]},"tray":{"empty":false,"entries":[]}}"#
      .utf8)
  try old.write(to: url)
  var value = try file.room()
  #expect(try Data(contentsOf: url) == old)
  let sheet = try #require(value.chair.sheets.first)
  #expect(sheet.back(0).isEmpty)
  #expect(throws: (any Error).self) {
    try value.chair.inscribe(String(repeating: "x", count: 501), sheet: sheet.id, index: 1)
  }
  try value.chair.inscribe("Sample", sheet: sheet.id, index: 1)
  try file.write(value)
  let saved = try file.room()
  #expect(saved.version == 6)
  #expect(saved.chair.sheets.first?.back(1) == "Sample")
  #expect(saved.chair.sheets.first?.prints == sheet.prints)
  #expect(saved.chair.tableSheet == nil)
}
