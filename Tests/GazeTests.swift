import Foundation
import Testing

@testable import Room

@Test func gazeStartsCenteredAndTracksPhoneDirection() {
  var gaze = Gaze()
  #expect(gaze.lamp.x > 0.88 && gaze.lamp.x < 0.92)
  gaze.follow(right: 0.35, up: 0.1, dt: 1)
  #expect(gaze.yaw > 0.30)
  #expect(gaze.lamp.x < 0.6)
  #expect(gaze.lamp.y > 0.35)
  gaze.follow(right: -3, up: -1, dt: 1)
  #expect(gaze.yaw >= -1.31 && gaze.yaw < -1.1)
  #expect(gaze.pitch >= -0.17 && gaze.pitch < -0.1)
  #expect(!gaze.lampVisible)
}

@Test func gazeFiltersJitterAndIsFrameRateIndependent() {
  var a = Gaze()
  var b = Gaze()
  a.follow(right: 0.001, up: -0.001, dt: 0.1)
  #expect(a == b)
  a.follow(right: 0.5, up: 0.1, dt: 1.0 / 30)
  for _ in 0..<2 { b.follow(right: 0.5, up: 0.1, dt: 1.0 / 60) }
  #expect(abs(a.yaw - b.yaw) < 0.00001)
  #expect(a.yaw > 0 && a.yaw < 0.5)
}

@Test func comfortableTurnReachesBothWalls() {
  var gaze = Gaze()
  for direction in [-1.0, 1.0] {
    gaze.follow(right: direction * Double.pi / 3, up: 0, dt: 1)
    #expect(abs(gaze.yaw - direction * 1.15) < 0.06)
  }
}
