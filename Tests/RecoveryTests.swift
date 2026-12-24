import Foundation
import Testing

@testable import Room
@testable import ShareCore
@testable import Storage

private let password = "sample café backup passphrase"

private func fixture(_ test: (ChairFile, ChairFile, URL) throws -> Void) throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: folder) }
  try test(
    ChairFile(directory: folder.appendingPathComponent("Source")),
    ChairFile(directory: folder.appendingPathComponent("Destination")),
    folder.appendingPathComponent("Sample.tenderwhile"))
}

@Test func encryptedRecoveryAcrossPlaces() throws {
  try fixture { source, target, url in
    let id = UUID()
    var room = RoomRecord(chair: Chair(name: "Secret sample"))
    try room.keep(.voice(Data([1, 2])), id: UUID(), at: .now)
    try source.write(room)
    var settings = RoomPreferences()
    settings.light = .amber
    try source.createPlace(id, chair: Chair(name: "Second"), preferences: settings)
    try source.place(PlaceBook.personal).markVisited()
    let song = RoomSong(title: "Record", source: .file("wav"))
    let bytes = Data(repeating: 47, count: 1_100_000)
    try source.place(id).addSong(song, audio: bytes)
    try source.addSong(RoomSong(title: "Library", source: .library(1)), audio: nil)
    let moment = Moment(id: UUID(), place: id, date: .now, content: .thought("Private letter"))
    try source.receive(moment)
    try source.place(id).move(moment.id, to: .drawer)
    let manifest = try source.exportBackup(to: url, password: password, appVersion: "0.1")
    let encrypted = try Data(contentsOf: url)
    for secret in ["Secret sample", "Private letter", id.uuidString, password] {
      #expect(encrypted.range(of: Data(secret.utf8)) == nil)
    }
    try target.save(Chair(name: "Original"))
    let preview = try target.validateBackup(at: url, password: password)
    #expect(preview.manifest == manifest)
    #expect(try target.read()?.name == "Original")
    try target.restoreBackup(at: url, password: password, confirming: preview)
    #expect(try target.room() == room)
    #expect(try target.place(id).loadPreferences() == settings)
    #expect(try target.place(id).moment(moment.id) == moment)
    #expect(try target.place(id).envelopes().first?.state == .drawer)
    #expect(try Data(contentsOf: target.place(id).audioURL(song)) == bytes)
    let expected = try source.memoryInventory()
    let actual = try target.memoryInventory()
    #expect(actual.count == expected.count)
    for (a, b) in zip(actual, expected) {
      let data = try Data(contentsOf: a.url)
      #expect(try Data(contentsOf: b.url) == data)
    }
  }
}

@Test func encryptedRecoveryRejectsDamagedInputAndWrongPassword() throws {
  try fixture { source, target, url in
    try source.save(Chair(name: "Source"))
    try target.save(Chair(name: "Keep"))
    _ = try source.exportBackup(to: url, password: password, appVersion: "1")
    let preview = try target.validateBackup(at: url, password: password)
    #expect(throws: (any Error).self) {
      try target.restoreBackup(at: url, password: "another password", confirming: preview)
    }
    let original = try Data(contentsOf: url)
    var altered = original
    altered[altered.count - 1] ^= 1
    for data in [altered, original.dropLast(), original + Data([0]), Data(original.prefix(15))] {
      try data.write(to: url)
      #expect(throws: (any Error).self) {
        try target.restoreBackup(at: url, password: password, confirming: preview)
      }
      #expect(try target.read()?.name == "Keep")
    }
  }
}

@Test func encryptedRecoveryRequiresExactPreviewAndPreservesExistingExports() throws {
  try fixture { source, target, url in
    #expect(throws: (any Error).self) {
      try source.exportBackup(to: url, password: "", appVersion: "1")
    }
    _ = try source.exportBackup(to: url, password: password, appVersion: "1")
    let preview = try target.validateBackup(at: url, password: password)
    #expect(preview.manifest.entries.isEmpty)
    let original = try Data(contentsOf: url)
    #expect(throws: (any Error).self) {
      try source.exportBackup(to: url, password: password, appVersion: "1")
    }
    #expect(try Data(contentsOf: url) == original)
    let another = url.appendingPathExtension("other")
    _ = try source.exportBackup(to: another, password: password, appVersion: "1")
    #expect(throws: (any Error).self) {
      try target.restoreBackup(at: another, password: password, confirming: preview)
    }
    try target.restoreBackup(at: url, password: password, confirming: preview)
    #expect(try target.room() == RoomRecord())
  }
}

@Test func encryptedRecoveryRollsBackFailedReopen() throws {
  try fixture { source, target, url in
    try source.save(Chair(name: "New"))
    try target.save(Chair(name: "Original"))
    _ = try source.exportBackup(to: url, password: password, appVersion: "1")
    let preview = try target.validateBackup(at: url, password: password)
    #expect(throws: (any Error).self) {
      try target.restoreBackup(at: url, password: password, confirming: preview) {
        throw CocoaError(.fileReadCorruptFile)
      }
    }
    #expect(try target.read()?.name == "Original")
    try target.recoverInterruptedRestore()
    #expect(try target.read()?.name == "Original")
  }
}

@Test func encryptedRecoveryResumesInterruptedDirectoryMoves() throws {
  for phase in 0...3 {
    try fixture { _, live, _ in
      let fm = FileManager.default
      let work = live.directory.deletingLastPathComponent().appendingPathComponent(
        ".Destination.recovery")
      let incoming = ChairFile(directory: work.appendingPathComponent("incoming"))
      let previous = work.appendingPathComponent("previous")
      try live.save(Chair(name: "Before"))
      try incoming.save(Chair(name: "After"))
      if phase >= 1 { try fm.moveItem(at: live.directory, to: previous) }
      if phase >= 2 { try fm.moveItem(at: incoming.directory, to: live.directory) }
      if phase == 3 { try fm.moveItem(at: previous, to: work.appendingPathComponent("retired")) }
      try live.recoverInterruptedRestore()
      try live.recoverInterruptedRestore()
      let name = try live.read()?.name
      #expect(name == (phase == 3 ? "After" : "Before"))
      let leftovers = try fm.contentsOfDirectory(atPath: work.path)
      #expect(leftovers.isEmpty)
    }
  }
}

@Test func encryptedRecoveryPreservesLocalShareStateAndLegacyBytes() throws {
  try fixture { source, target, url in
    let legacy = Data(#"{"version":1,"chair":{"name":"Older"}}"#.utf8)
    try legacy.write(to: source.protectedDirectory().appendingPathComponent("chair.json"))
    let marker = try target.protectedDirectory().appendingPathComponent("share-ready")
    try Data("true".utf8).write(to: marker)
    _ = try source.exportBackup(to: url, password: password, appVersion: "0.1")
    let preview = try target.validateBackup(
      at: url, password: password.decomposedStringWithCanonicalMapping)
    try target.restoreBackup(at: url, password: password, confirming: preview)
    #expect(try target.read()?.name == "Older")
    #expect(try Data(contentsOf: marker) == Data("true".utf8))
    #expect(try Data(contentsOf: target.directory.appendingPathComponent("chair.json")) == legacy)
  }
}

@Test func encryptedRecoveryRejectsInconsistentAuthenticatedContent() throws {
  try fixture { source, target, url in
    try source.save(Chair(name: "Valid"))
    let plan = try source.backupPlan(created: .now, appVersion: "1")
    var writer = try BackupCipher(password: password)
    var archive = writer.prefix
    let header = try plan.manifest.framedHeader()
    archive.append(try writer.seal(header.prefix(4)))
    archive.append(try writer.seal(header.dropFirst(4)))
    archive.append(try writer.seal(Data(count: plan.manifest.payloadBytes)))
    try archive.write(to: url)
    #expect(throws: (any Error).self) { try target.validateBackup(at: url, password: password) }
    #expect(!FileManager.default.fileExists(atPath: target.directory.path))
  }
}

@Test func encryptedRecoverySeparatesExportsAndChecksFramePosition() throws {
  var first = try BackupCipher(password: password)
  let other = try BackupCipher(password: password)
  #expect(first.prefix != other.prefix)
  _ = try first.seal(Data([1]))
  let second = try first.seal(Data([2]))
  var reader = try BackupCipher(password: password, reading: first.prefix)
  #expect(throws: (any Error).self) { try reader.open(second) }
}

@Test func encryptedRecoveryCannotExportIntoItsOwnStore() throws {
  try fixture { source, _, _ in
    try source.save(Chair(name: "Original"))
    let file = source.directory.appendingPathComponent("backup")
    #expect(throws: BackupError.invalidDestination) {
      try source.exportBackup(to: file, password: password, appVersion: "1")
    }
    #expect(try source.read()?.name == "Original")
  }
}
