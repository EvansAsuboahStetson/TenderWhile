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

@Test func leaveIsCoveredUntilReentryOrRealReopening() {
  var v = Visit()
  v.send(.lighting(.amber))
  v.send(.weather(.rain))
  v.send(.dim(0.23))
  let room = v.preferences
  v.send(.together(.quiet, reduced: true))
  v.send(.toggleWeatherAudio)
  v.send(.leave)
  v.interrupt()
  #expect(v.place == .outside && v.scene == nil && !v.weatherAudio)
  let entered = v.reopen(after: 1, protectingDraft: false)
  #expect(entered)
  #expect(v == Visit(preferences: room))
}

@Test func interruptionPreservesTheSeatButNeverRestartsRain() {
  var v = Visit()
  v.send(.weather(.snow))
  v.send(.together(.beside, reduced: true))
  v.send(.toggleWeatherAudio)
  #expect(v.soundscape(active: true) != nil)
  v.interrupt()
  let restarted = v.reopen(after: 15, protectingDraft: false)
  #expect(!restarted)
  #expect(v.scene == .beside && v.place == .chair)
  #expect(!v.weatherAudio && v.soundscape(active: true) == nil)
  v.send(.toggleWeatherAudio)
  #expect(v.soundscape(active: true) != nil)
  v.interrupt()
  let timedOut = v.reopen(after: 300, protectingDraft: false)
  #expect(timedOut)
  #expect(v.place == .room && v.weather == .snow && v.scene == nil && !v.weatherAudio)
}

@Test func returningNeverTimesOutAnUnfinishedEditor() {
  var v = Visit()
  v.send(.hold)
  v.interrupt()
  let discarded = v.reopen(after: 7200, protectingDraft: true)
  #expect(!discarded)
  #expect(v.place == .stone)
  let reset = v.reopen(after: 7200, protectingDraft: false)
  #expect(reset)
  #expect(v == Visit())
}
