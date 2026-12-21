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
