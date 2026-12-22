import Testing

@testable import Room

@Test func manualDimmerIsBoundedAndSurvivesVisits() {
  var visit = Visit()
  #expect(visit.brightness(for: .morning) == 0)
  visit.send(.dim(2))
  #expect(visit.brightness(for: .morning) == 1)
  visit.send(.dim(-1))
  #expect(visit.brightness(for: .amber) == 0)
  visit.send(.lighting(.amber))
  #expect(visit.brightness(for: .amber) == 0)
  visit.send(.automaticLamp)
  #expect(visit.brightness(for: .amber) > 0)
  visit.send(.dim(0))
  visit.send(.leave)
  visit.send(.enter)
  #expect(visit.override == .amber && visit.brightness(for: .amber) == 0)
}

@Test func lampMatchesComposition() {
  for (width, height) in [(390.0, 844.0), (375, 667), (430, 932)] {
    let layout = RoomLayout(width: width, height: height)
    #expect(abs((layout.lampX - width / 2) / layout.side + 0.212) < 0.001)
    #expect(abs((layout.lampY - layout.top) / layout.side - 0.30) < 0.001)
  }
}

@Test func drawerSlidesBeforeTheCameraLooksDown() {
  let closed = DrawerTravel(progress: 0)
  let partway = DrawerTravel(progress: 0.25)
  let open = DrawerTravel(progress: 1)
  #expect(closed.slide == 0 && closed.lean == 0)
  #expect(partway.slide > 0 && partway.lean == 0)
  #expect(open.slide == 1 && open.lean == 1)
  for step in 0...100 {
    let travel = DrawerTravel(progress: Double(step) / 100)
    #expect(travel.slide >= travel.lean)
    #expect((0...1).contains(travel.slide))
    #expect((0...1).contains(travel.lean))
  }
}

@Test func drawerReturnsOnRailsAfterCameraSettles() {
  var previous = 1.0
  for step in (0...100).reversed() {
    let travel = DrawerTravel(progress: Double(step) / 100)
    #expect(travel.slide <= previous)
    if travel.lean > 0 { #expect(travel.slide == 1) }
    previous = travel.slide
  }
}
