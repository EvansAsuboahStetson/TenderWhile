import Testing

@testable import Room

@Test func outdoorVisitPreservesSettings() {
  for world in Habitat.allCases {
    var v = Visit()
    v.send(.environment(world))
    v.send(.lighting(.amber))
    v.send(.weather(.snow))
    v.send(.dim(0.31))
    let saved = v.preferences
    v.send(.sit)
    v.send(.toggleEnvironmentSound)
    v.send(.sitOutside)
    #expect(v.place == .outdoor && !v.candle && !v.environmentAudio)
    v.send(.toggleCandle)
    v.send(.toggleEnvironmentSound)
    #expect(v.candle && v.environmentSound(active: true) == world)
    #expect(v.ambience(active: true, reduced: false) == .playing)
    v.send(.toggleMotion)
    #expect(v.ambience(active: true, reduced: false) == .paused)
    #expect(v.environmentSound(active: true) == nil)
    v.send(.toggleMotion)
    v.send(.help)
    #expect(v.environmentSound(active: true) == nil)
    v.send(.back)
    #expect(v.place == .outdoor && v.candle)
    v.interrupt()
    #expect(v.environmentSound(active: true) == nil)
    v.send(.back)
    #expect(v.place == .room && !v.candle && saved == v.preferences)
  }
}
@Test func outdoorCanGoInsideOrLeave() {
  var v = Visit()
  v.send(.sitOutside)
  v.send(.toggleCandle)
  v.send(.toggleEnvironmentSound)
  v.send(.together(.beside, reduced: true))
  #expect(v.place == .chair && v.scene == .beside && !v.candle && !v.environmentAudio)
  v.send(.sitOutside)
  #expect(v.scene == nil && v.place == .outdoor)
  v.send(.leave)
  v.send(.sitOutside)
  #expect(v.place == .outside)
  v.send(.enter)
  v.send(.sitOutside)
  let reopened = v.reopen(after: 300, protectingDraft: false)
  #expect(reopened && v.place == .room)
}
