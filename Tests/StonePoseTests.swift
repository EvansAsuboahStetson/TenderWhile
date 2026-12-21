import Testing

@testable import Room

@Test func touchKeepsStoneWithinReach() {
  let edge = StonePose(held: true, x: 1, y: -1, reduced: false)
  #expect(edge == StonePose(held: true, x: 8, y: -7, reduced: false))
  #expect(edge.tiltX < 0 && edge.tiltY > 0)
  #expect(edge.lift > 0)
  #expect(edge.warmth > 0)
}

@Test func releaseAndReducedMotionKeepGeometryStill() {
  let rest = StonePose(held: false, x: 1, y: 1, reduced: false)
  #expect(rest.lift == 0 && rest.tiltX == 0 && rest.tiltY == 0)
  let quiet = StonePose(held: true, x: 1, y: -1, reduced: true)
  #expect(quiet.lift == 0 && quiet.tiltX == 0 && quiet.tiltY == 0)
  #expect(quiet.warmth > rest.warmth)
}

@Test func tapAndVoiceOverToggleTheSameHold() {
  var visit = Visit()
  visit.send(.hold)
  #expect(!visit.holdingStone)
  visit.send(.toggleStone)
  visit.send(.help)
  visit.send(.toggleStone)
  visit.send(.back)
  #expect(visit.holdingStone)
  visit.send(.toggleStone)
  #expect(!visit.holdingStone)
  #expect(visit.place == .stone)
}

@Test func rollingDoesNotSetDownAndExitsClearTheHold() {
  for exit in [Visit.Action.back, .leave] {
    var visit = Visit()
    visit.send(.hold)
    visit.send(.rollStone)
    visit.send(.rollStone)
    #expect(visit.holdingStone)
    visit.send(exit)
    visit.send(.rollStone)
    visit.send(.toggleStone)
    #expect(!visit.holdingStone)
    if visit.place == .outside { visit.send(.enter) }
    visit.send(.hold)
    #expect(!visit.holdingStone)
  }
}

@Test func rubbingIsDistanceAndTimeGated() {
  var grain = StoneGrain()
  #expect(grain.sample(x: 0, y: 0, time: 0, light: 0.4) == nil)
  #expect(grain.sample(x: 1, y: 1, time: 1, light: 0.5) == nil)
  let soft = grain.sample(x: 20, y: 0, time: 2, light: 0.45)
  #expect(soft != nil)
  #expect(grain.sample(x: 50, y: 0, time: 2.01, light: 0.45) == nil)
  let rough = grain.sample(x: 75, y: 0, time: 2.15, light: 1)
  #expect((rough ?? 0) > (soft ?? 0))
  #expect(grain.sample(x: 75, y: 0, time: 3, light: 1) == nil)
}

@Test func landingOnlyReturnsWhenRequested() {
  var v = Visit()
  v.send(.hold)
  v.send(.toggleStone)
  v.send(.toggleStone)
  #expect(v.landing == .stay)
  v.send(.finishLanding)
  #expect(v.place == .stone)
  v.send(.toggleStone)
  v.send(.setDown)
  #expect(!v.holdingStone && v.landing == .returnToRoom)
  v.send(.finishLanding)
  #expect(v == Visit())
}

@Test func interruptedLandingCannotPullSomeoneOutOfAnotherView() {
  var v = Visit()
  v.send(.hold)
  v.send(.toggleStone)
  v.send(.setDown)
  v.send(.help)
  v.send(.back)
  v.send(.finishLanding)
  #expect(v.place == .stone && v.landing == nil)
  v.send(.toggleStone)
  v.send(.toggleStone)
  v.send(.rollStone)
  v.send(.finishLanding)
  #expect(v.holdingStone && v.landing == nil)
  v.send(.leave)
  v.send(.finishLanding)
  #expect(v.place == .outside)
}

@Test func mineralSamplesStayWithinTheImage() {
  for x in -10...10 {
    for y in -10...10 where x * x + y * y <= 100 {
      let sample = StonePose.texture(x: Double(x) / 10, y: Double(y) / 10)
      #expect((0..<1).contains(sample.x))
      #expect((0..<1).contains(sample.y))
    }
  }
}

@Test func settingDownARestingStoneClosesWithoutLanding() {
  var visit = Visit()
  visit.send(.hold)
  visit.send(.setDown)
  #expect(visit == Visit())
}
