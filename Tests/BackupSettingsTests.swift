import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func backupPasswordRequiresLongMatchingNonblankInput() {
  #expect(!BackupPassword.accepts("too short", repeated: "too short"))
  let blank = String(repeating: " ", count: 20)
  #expect(!BackupPassword.accepts(blank, repeated: blank))
  let phrase = "One quiet evening by the lake"
  #expect(!BackupPassword.accepts(phrase, repeated: phrase + " "))
  #expect(BackupPassword.accepts(phrase, repeated: phrase))
  let huge = String(repeating: "木", count: 342)
  #expect(!BackupPassword.accepts(huge, repeated: huge))
}

@Test func backupReceiptAndExchangeStayOutsideLibrary() throws {
  let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: container) }
  let store = ChairFile(directory: container.appendingPathComponent("Live"))
  try store.save(Chair(name: "Sample"))
  let initial = try store.memoryInventory()
  let now = Date(timeIntervalSince1970: 1_234_567)
  let output = try store.newExportURL()
  try Data([1]).write(to: output)
  #expect(store.lastExport() == nil)
  try store.clearTransfer()
  #expect(!FileManager.default.fileExists(atPath: output.path))
  #expect(store.lastExport() == nil)
  try store.recordExport(now)
  try store.clearTransfer()
  #expect(store.lastExport() == now)
  #expect(try store.memoryInventory() == initial)
}

@Test func backupPickerOutputCanBeVerifiedAndCanceled() throws {
  let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: container) }
  let store = ChairFile(directory: container.appendingPathComponent("Live"))
  try store.save(Chair(name: "Fixture"))
  let url = try store.newExportURL()
  let password = "Only a test password"
  let manifest = try store.exportBackup(to: url, password: password, appVersion: "1")
  let preview = try store.validateBackup(at: url, password: password)
  #expect(preview.manifest == manifest)
  try store.clearTransfer()
  #expect(store.lastExport() == nil)
  #expect(try store.read()?.name == "Fixture")
}
