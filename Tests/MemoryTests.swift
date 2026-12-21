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
    [], [Data([1])], samples + samples, [Data(), Data([1])],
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
  for count in 2...4 {
    let group = Array(samples.prefix(count))
    try value.chair.bring(group, id: UUID(), at: .distantPast, onTable: true)
    try file.write(value)
    value = try file.room()
    #expect(value.chair.tableSheet?.prints == group && value.tray == original)
  }
  value.tray.throwAway()
  try file.write(value)
  #expect(try file.room().chair.sheets.count == 3)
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
