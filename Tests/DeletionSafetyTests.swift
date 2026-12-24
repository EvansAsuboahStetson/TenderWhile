import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func discardingOnlyDraftPreservesSavedMemoriesAfterReopening() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  let store = ChairFile(directory: folder)
  var room = RoomRecord(chair: Chair(name: "Sample"))
  try room.keep(.writing("Keep"), id: UUID(), at: .now)
  try room.keep(.voice(Data([1])), id: UUID(), at: .now)
  let original = room
  for draft in [StoneNote.writing("Draft"), .voice(Data([2]))] {
    room.tray.draft = draft
    try store.write(room)
    room = try store.room()
    room.tray.discardDraft()
    try store.write(room)
    let reopened = try store.room()
    #expect(reopened == original)
  }
}

@Test func chairWarningCountsPrintsAndInscriptionsWithoutRevealingContents() throws {
  var chair = Chair(name: "Private", photo: Data([1]))
  let id = UUID()
  try chair.bring([Data([1]), Data([2])], id: id, at: .now, onTable: true)
  try chair.inscribe("Secret", sheet: id, index: 1)
  try chair.leave("Private", id: UUID(), at: .now)
  try chair.leave("", id: UUID(), at: .now, voice: Data([1]))
  let message = chair.deletionWarning()
  for item in ["name", "portrait", "2 prints", "1 inscription", "1 letter", "1 recording"] {
    #expect(message.contains(item))
  }
  #expect(!message.contains("Private") && !message.contains("Secret"))
  #expect(!message.contains("date"))
}

@Test func chairWarningDistinguishesDatesFromScheduledReminders() {
  var chair = Chair()
  chair.day = MeaningfulDay(.now, calendar: .current)
  #expect(chair.deletionWarning().contains("date"))
  #expect(!chair.deletionWarning().contains("reminder"))
  chair.day?.timing = .onDay
  #expect(chair.deletionWarning().contains("reminder"))
  #expect(!chair.deletionWarning().contains("portrait"))
}
