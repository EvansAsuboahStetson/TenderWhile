import Testing

@testable import Room

@Test func approachLandsStillAndStops() {
  #expect(Approach(seconds: 0).forward == 0)
  let end = Approach(seconds: Approach.duration)
  #expect(end == Approach(seconds: 100))
  #expect(end.forward > 0.35)
  #expect(end.down > 0.10)
  #expect(end.roll == 0)
  var previous = 0.0
  for frame in 0...180 {
    let pose = Approach(seconds: Double(frame) / 30)
    #expect(pose.forward >= previous)
    #expect(abs(pose.roll) < 0.012)
    previous = pose.forward
  }
}

@Test func skipAndReduceMotionBypassTheWalk() {
  var visit = Visit()
  visit.send(.approach(reduced: true))
  #expect(visit.place == .chair)
  visit.send(.back)
  visit.send(.approach(reduced: false))
  #expect(visit.place == .walking)
  visit.send(.arrive)
  #expect(visit.place == .chair)
  visit.send(.leave)
  visit.send(.arrive)
  #expect(visit.place == .outside)
}

@Test func helpStopsWalkingAndDoesNotReplaySteps() {
  var visit = Visit()
  visit.send(.approach(reduced: false))
  visit.send(.help)
  visit.send(.back)
  #expect(visit.place == .chair)
}

@Test func turnPrecedesSitting() {
  #expect(Approach(seconds: 2.6).yaw == 0)
  var last = 0.0
  for frame in 0...420 {
    let pose = Approach(seconds: Double(frame) / 60)
    #expect(pose.yaw >= last)
    if pose.down > 0.03 { #expect(pose.yaw == .pi) }
    last = pose.yaw
  }
  #expect(last == .pi)
}
