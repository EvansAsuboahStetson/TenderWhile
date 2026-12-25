import Foundation
import Testing

@testable import Room

private let start = Date(timeIntervalSince1970: 1_700_000_000)
private func screening() -> WatchTimeline { WatchTimeline(film: UUID().uuidString, now: start) }

@Test func invitationsStartPausedAndLateViewersCatchUp() throws {
  let lobby = screening()
  #expect(!lobby.playing)
  let playing = try lobby.updating(
    .play, session: lobby.id, writable: true, duration: 100, now: start)
  let guest = try JSONDecoder().decode(WatchTimeline.self, from: JSONEncoder().encode(playing))
  #expect(guest.target(at: start + 18, duration: 100) == 18)
  let paused = try guest.updating(
    .pause, session: lobby.id, writable: true, duration: 100, now: start + 23)
  #expect(paused.target(at: start + 40, duration: 100) == 23)
  let back = try paused.updating(
    .seek(-2), session: lobby.id, writable: true, duration: 100, now: start + 40)
  #expect(back.position == 0 && !back.playing)
}

@Test func sharedSeekingClampsAndReplayStartsFromZero() throws {
  let s = screening()
  func change(_ state: WatchTimeline, _ action: WatchTimeline.Action) throws -> WatchTimeline {
    try state.updating(action, session: s.id, writable: true, duration: 30, now: start)
  }
  let running = try change(s, .play)
  let seek = try change(running, .seek(12))
  #expect(seek.target(at: start + 3, duration: 30) == 15)
  let done = try change(seek, .seek(300))
  #expect(done.position == 30 && !done.playing)
  #expect(try change(done, .play).position == 0)
  #expect(throws: WatchTimeline.Failure.invalid) { try change(running, .seek(.nan)) }
}

@Test func oldInvitationsCannotControlAReplacementOrWriteAsAViewer() throws {
  let s = screening()
  #expect(throws: WatchTimeline.Failure.conflict) {
    try s.updating(.play, session: UUID(), writable: true, duration: 30, now: start)
  }
  #expect(throws: WatchTimeline.Failure.readOnly) {
    try s.updating(.pause, session: s.id, writable: false, duration: 30, now: start)
  }
  #expect(throws: WatchTimeline.Failure.expired) {
    try s.updating(.play, session: s.id, writable: true, duration: 30, now: start + 121)
  }
  #expect(!WatchTimeline(film: "Room", now: start).live(at: start))
  let renewed = try s.updating(.renew, session: s.id, writable: true, duration: 30, now: start + 60)
  #expect(renewed.live(at: start + 130))
  #expect(
    try !renewed.updating(.end, session: s.id, writable: true, duration: 30, now: start + 130).live(
      at: start + 130))
}
