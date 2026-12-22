import Testing

@testable import Room

@Test func leaveClearsVisitAndPreventsLateGestures() {
  for action in [Visit.Action.sit, .hold] {
    var visit = Visit()
    visit.send(action)
    visit.send(.help)
    #expect(visit.showingHelp)
    visit.send(.leave)
    visit.send(.back)
    visit.send(.hold)
    #expect(visit.place == .outside)
    #expect(!visit.showingHelp)
    visit.send(.enter)
    #expect(visit == Visit())
  }
}

@Test func helpPreservesThePreviousPlace() {
  var visit = Visit()
  visit.send(.sit)
  visit.send(.help)
  visit.send(.hold)
  visit.send(.back)
  #expect(visit.place == .chair)
  visit.send(.back)
  visit.send(.hold)
  #expect(visit.place == .stone)
  visit.send(.back)
  #expect(visit == Visit())
}

@Test func lightFollowsLocalClockUntilOverride() {
  var visit = Visit()
  for (hour, light) in [
    (5, Light.midnight), (6, .morning), (11, .morning), (12, .amber), (17, .dusk), (21, .midnight),
  ] {
    #expect(visit.light(at: hour) == light)
  }
  visit.send(.lighting(.dusk))
  #expect(visit.light(at: 7) == .dusk)
  visit.send(.lighting(nil))
  #expect(visit.light(at: 7) == .morning)
}

@Test func manualLightPersistsUntilAutomaticIsChosen() {
  for light in Light.allCases {
    var visit = Visit()
    visit.send(.lighting(light))
    for hour in 0..<24 {
      #expect(visit.light(at: hour) == light)
    }
    visit.send(.leave)
    visit.send(.enter)
    #expect(visit.override == light && visit.light(at: 0) == light)
    visit.send(.lighting(nil))
    #expect(visit.override == nil)
    #expect(visit.light(at: 0) == .midnight)
  }
}
