import Testing

@testable import Room

@Test func walkStartsAtCurrentViewAndFinishesSeated() {
  for seated in [false, true] {
    let walk = OutdoorWalk(start: 10, seated: seated)
    let start = walk.pose(at: 10)
    #expect(start.heading == (seated ? Double.pi : 0))
    #expect(start.advance == 0)
    #expect(start.height == (seated ? 0 : 1))
    var last = 0.0
    for i in 0...800 {
      let pose = walk.pose(at: 10 + Double(i) / 100)
      #expect(pose.advance >= last && pose.advance <= 1)
      last = pose.advance
    }
    let end = walk.pose(at: walk.end + 0.01)
    #expect(end.heading == Double.pi && end.height == 0 && end.advance == 1)
    #expect(end.sway == 0 && end.roll == 0 && end.look == 0)
  }
}

@Test func stepsCrossThresholdBeforeTheSeatDrops() {
  let walk = OutdoorWalk(start: 0, seated: true)
  let contacts = [0.44, 1.16, 1.88, 2.60].map { walk.pose(at: walk.delay + $0) }
  #expect(contacts.first!.advance < 0.15 && contacts.last!.advance > 0.85)
  #expect(contacts.allSatisfy { $0.height > 0.85 })
  #expect(contacts[0].sway * contacts[1].sway < 0)
  #expect(walk.pose(at: walk.delay + 3.65).height < 0.6)
}

@Test func standingUpBeginsAtCurrentGaze() {
  var gaze = Gaze()
  gaze.follow(right: 0.83, up: -0.15, dt: 0.08)
  let walk = OutdoorWalk(start: 0, seated: true, initialGaze: gaze)
  #expect(walk.pose(at: 0).heading == .pi + gaze.yaw)
  #expect(walk.pose(at: 0).pitch == gaze.pitch)
  #expect(walk.pose(at: walk.delay).heading == .pi)
  #expect(walk.pose(at: walk.delay).pitch == 0)
}

@Test func inwardWalkStandsBeforeTurningAndSitsAfterCrossing() {
  let route = OutdoorWalk(start: 20, seated: true, inward: true)
  let steps = route.start + route.delay
  let start = route.pose(at: route.start)
  #expect(start.height == 0 && start.heading == -.pi)
  #expect(route.pose(at: route.start + 1.1).height > 0.96)
  #expect(route.pose(at: steps).heading == 0)
  #expect(route.pose(at: steps).advance == 0)
  let contacts = [0.44, 1.16, 1.88, 2.60].map { route.pose(at: steps + $0) }
  #expect(contacts[0].advance < 0.1 && contacts[3].advance > 0.9)
  #expect(contacts[0].sway * contacts[1].sway < 0)
  #expect(contacts.allSatisfy { $0.height > 0.9 && $0.heading == 0 })
  let turn = route.pose(at: steps + 4.1)
  #expect(turn.heading > 0 && turn.heading < .pi && turn.height > 0.9)
  let end = route.pose(at: route.end + 0.1)
  #expect(end.heading == .pi && end.height == 0 && end.advance == 1)
  #expect(end.roll == 0 && end.sway == 0)
}

@Test func returningOutdoorSeatIsTheIndoorCompanionVisit() {
  for environment in Habitat.allCases {
    var visit = Visit()
    visit.send(.environment(environment))
    visit.send(.weather(.mist))
    let settings = visit.preferences
    visit.send(.sitOutside)
    visit.send(.toggleCandle)
    visit.send(.toggleEnvironmentSound)
    visit.send(.together(.beside, reduced: true))
    #expect(visit.scene == .beside && visit.place == .chair)
    #expect(!visit.environmentAudio && !visit.candle && visit.preferences == settings)
    visit.send(.back)
    #expect(visit.place == .room && visit.preferences == settings)
  }
}
