import Foundation
import Testing

@testable import Room
@testable import ShareCore
@testable import Storage

@Test func burstDeliverySurvivesRetriesAndReindexing() throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory) }
  let root = ChairFile(directory: directory)
  let other = UUID()
  try root.createPlace(other, chair: Chair(name: "Example"), preferences: RoomPreferences())
  var batch: [Moment] = []
  for index in 0..<200 {
    let item = Moment(
      id: UUID(), place: index.isMultiple(of: 2) ? PlaceBook.lake : other,
      date: Date(timeIntervalSinceReferenceDate: Double(index / 4)),
      content: index < 2 ? .photo(Data(repeating: 7, count: Moment.maxBytes)) : .thought("Sample"))
    batch.append(item)
  }
  try root.withDeliveryBatch { receive in
    for item in batch {
      try receive(item)
      try receive(item)
    }
    let invalid = Moment(id: UUID(), place: UUID(), date: .now, content: .thought("Unknown"))
    #expect(throws: (any Error).self) { try receive(invalid) }
  }
  for item in batch.prefix(8) { try root.place(item.place).move(item.id, to: .drawer) }
  try root.withDeliveryBatch { receive in
    for item in batch.reversed() { try receive(item) }
  }
  for id in [PlaceBook.lake, other] {
    let inbox = root.place(id)
    let entries = try inbox.envelopes()
    #expect(entries.count == 100)
    #expect(Set(entries.map(\.id)) == Set(batch.filter { $0.place == id }.map(\.id)))
    #expect(entries.filter { $0.state == .drawer }.count == 4)
  }
  let expected = try root.memoryInventory()
  #expect(expected.filter { $0.kind == .envelope }.count == batch.count)
  let duration = try ContinuousClock().measure {
    for _ in 0..<5 {
      let inventory = try root.memoryInventory()
      #expect(inventory == expected)
    }
  }
  print("Five synthetic inventory passes took \(duration)")
}

@Test func backgroundReaderRejectsMovedAndMisdirectedEnvelopes() async throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory) }
  let root = ChairFile(directory: directory)
  let item = Moment(id: UUID(), place: PlaceBook.lake, date: .now, content: .thought("Sample"))
  try root.receive(item)
  let entry = try #require(root.envelopes().first)
  let reader = EnvelopeReader()
  let opened = try await reader.read(entry, in: root, place: item.place)
  #expect(opened == item)
  await #expect(throws: (any Error).self) {
    try await reader.read(entry, in: root, place: PlaceBook.personal)
  }
  try root.move(item.id, to: .drawer)
  await #expect(throws: (any Error).self) {
    try await reader.read(entry, in: root, place: item.place)
  }
}

@Test func inventoryRejectsMalformedEnvelopeNames() throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory) }
  let root = ChairFile(directory: directory)
  try root.receive(Moment(id: UUID(), place: PlaceBook.lake, date: .now, content: .thought("Test")))
  try Data().write(to: directory.appendingPathComponent("Envelopes/invalid"))
  #expect(throws: (any Error).self) { try root.memoryInventory() }
}

@Test func failedWriteCanRetryWithinTheSameBatch() throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory) }
  let root = ChairFile(directory: directory)
  let item = Moment(id: UUID(), place: PlaceBook.lake, date: .now, content: .thought("Retry"))
  let entry = Envelope(id: item.id, date: item.date, state: .sealed)
  let obstruction = directory.appendingPathComponent("Envelopes").appendingPathComponent(entry.name)
  try root.withDeliveryBatch { receive in
    try receive(Moment(id: UUID(), place: item.place, date: .now, content: .thought("First")))
    try FileManager.default.createDirectory(at: obstruction, withIntermediateDirectories: false)
    #expect(throws: (any Error).self) { try receive(item) }
    try FileManager.default.removeItem(at: obstruction)
    try receive(item)
  }
  #expect(try root.moment(item.id) == item)
  #expect(try root.envelopes().count == 2)
}
