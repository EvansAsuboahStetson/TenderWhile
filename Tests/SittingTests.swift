import Testing

@testable import Room

@Test func motionOnlyRunsDuringVisibleSitting() {
  var visit = Visit()
  #expect(visit.ambience(active: true, reduced: false) == .off)
  visit.send(.sit)
  #expect(visit.ambience(active: true, reduced: false) == .playing)
  #expect(visit.ambience(active: false, reduced: false) == .paused)
  #expect(visit.ambience(active: true, reduced: true) == .off)
  visit.send(.help)
  #expect(visit.ambience(active: true, reduced: false) == .paused)
  visit.send(.back)
  #expect(visit.ambience(active: true, reduced: false) == .playing)
  visit.send(.back)
  #expect(visit.ambience(active: true, reduced: false) == .off)
}

@Test func pauseSurvivesLightChangesAndHelpUntilLeave() {
  var visit = Visit()
  visit.send(.sit)
  visit.send(.toggleMotion)
  visit.send(.lighting(.midnight))
  visit.send(.dim(0))
  visit.send(.help)
  visit.send(.back)
  #expect(visit.ambience(active: true, reduced: false) == .paused)
  visit.send(.toggleMotion)
  #expect(visit.ambience(active: true, reduced: false) == .playing)
  visit.send(.toggleMotion)
  visit.send(.leave)
  visit.send(.enter)
  #expect(visit.place == .room && !visit.motionPaused)
  #expect(visit.override == .midnight && visit.brightness(for: .midnight) == 0)
}

@Test func sittingClockSkipsInterruptions() {
  var clock = SittingClock()
  clock.update(.playing, at: 1)
  clock.update(.playing, at: 4)
  clock.update(.paused, at: 6)
  #expect(clock.elapsed == 5)
  clock.update(.playing, at: 500)
  clock.update(.playing, at: 502)
  #expect(clock.elapsed == 7)
  clock.update(.off, at: 503)
  #expect(clock.elapsed == 0)
}
