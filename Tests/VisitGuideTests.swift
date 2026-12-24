import Foundation
import Testing

@testable import Room

@Test func firstVisitNeedsNoNameOrSetup() throws {
  var room = RoomRecord()
  #expect(room.offersIntroduction(personal: false, hasMail: false))
  #expect(!room.offersIntroduction(personal: true, hasMail: false))
  #expect(!room.offersIntroduction(personal: false, hasMail: true))
  room.chair = .unnamed
  #expect(!room.offersIntroduction(personal: false, hasMail: false))
  room.chair = Chair()
  try room.keep(.writing("Private"), id: UUID(), at: .now)
  #expect(!room.offersIntroduction(personal: false, hasMail: false))
}

@Test func rememberSortsOnlySavedItemsAndKeepsSourcesDistinct() throws {
  let shared = UUID()
  var room = RoomRecord()
  try room.chair.leave("Private", id: shared, at: .distantPast)
  try room.chair.bring([Data([2]), Data([3])], id: shared, at: .now, onTable: false)
  try room.keep(.voice(Data([7])), id: shared, at: .distantFuture)
  room.tray.draft = .writing("Not yet saved")
  let list = room.memories(envelopes: [(shared, .distantPast)])
  #expect(list.map(\.kind) == [.recording, .photos, .letter, .envelope])
  #expect(Set(list.map(\.id)).count == 4)
  #expect(list[1].title == "2 photographs")
  #expect(RoomRecord().memories(envelopes: []).isEmpty)
}

@Test func aDraftAlwaysTakesPriorityOverRecording() {
  var tray = Tray()
  #expect(tray.noteRoute == .record)
  tray.draft = .writing("First")
  #expect(tray.noteRoute == .resumeWriting)
  tray.draft = .voice(Data([1]))
  #expect(tray.noteRoute == .resumeVoice)
  tray.throwAway()
  #expect(tray.noteRoute == .empty)
}

@Test func filtersSeparateRecordingsFromWritingWithoutMovingThem() throws {
  var room = RoomRecord()
  try room.chair.leave("", id: UUID(), at: .now, voice: Data([1]))
  try room.keep(.writing("Sample"), id: UUID(), at: .now)
  let rows = room.memories(envelopes: [(UUID(), .now)])
  #expect(rows.filter(MemoryFilter.recordings.includes).map(\.kind) == [.chairVoice])
  #expect(rows.filter(MemoryFilter.writing.includes).map(\.kind) == [.stone])
  #expect(rows.filter(MemoryFilter.envelopes.includes).count == 1)
  #expect(rows.filter(MemoryFilter.photos.includes).isEmpty)
}
