import Foundation

// One invitation per shared room. A replacement never inherits the old viewers.
struct WatchTimeline: Codable, Equatable, Sendable, Identifiable {
  let id: UUID
  let film: String
  var position: Double
  var playing: Bool
  var anchor: Date
  var expires: Date

  enum Action: Equatable {
    case play, pause
    case seek(Double)
    case renew, end
  }
  enum Failure: Error { case conflict, expired, readOnly, invalid }

  init(film: String, now: Date) {
    id = UUID()
    self.film = film
    position = 0
    playing = false
    anchor = now
    expires = now.addingTimeInterval(120)
  }

  func live(at now: Date) -> Bool {
    UUID(uuidString: film) != nil && position.isFinite && position >= 0
      && anchor <= now.addingTimeInterval(15) && expires > now
      && expires <= now.addingTimeInterval(150)
  }

  func target(at now: Date, duration: Double) -> Double {
    guard duration.isFinite, duration > 0 else { return 0 }
    let elapsed = playing ? max(0, now.timeIntervalSince(anchor)) : 0
    return min(duration, max(0, position + elapsed))
  }

  func updating(_ action: Action, session: UUID, writable: Bool, duration: Double, now: Date) throws
    -> Self
  {
    guard writable else { throw Failure.readOnly }
    guard session == id else { throw Failure.conflict }
    guard live(at: now) else { throw Failure.expired }
    guard duration.isFinite, duration > 0 else { throw Failure.invalid }
    var next = self
    next.position = target(at: now, duration: duration)
    next.anchor = now
    next.expires = now.addingTimeInterval(120)
    switch action {
    case .play:
      if next.position >= duration { next.position = 0 }
      next.playing = true
    case .pause: next.playing = false
    case .seek(let position):
      guard position.isFinite else { throw Failure.invalid }
      next.position = min(duration, max(0, position))
    case .renew: break
    case .end:
      next.expires = now
      next.playing = false
    }
    if next.position >= duration { next.playing = false }
    return next
  }
}
