import Foundation
import Testing

@testable import ShareCore

@Test func lockAlwaysSuppressesSharing() {
  let places = [Destination(id: UUID(), label: "Private")]
  var policy = PrivacyPolicy()
  #expect(policy.visible(places) == places)
  policy.sharing = .numbered
  #expect(policy.visible(places) == [Destination(id: places[0].id, label: "Place 1")])
  policy.sharing = .off
  #expect(policy.visible(places).isEmpty)
  policy.locked = true
  for mode in PrivacyPolicy.Sharing.allCases {
    policy.sharing = mode
    #expect(policy.visible(places).isEmpty)
  }
}

@Test func concealmentAndAutomaticLockAreIndependent() {
  var gate = AccessGate()
  #expect(gate.covered)
  gate.activate(at: 0)
  #expect(!gate.covered)
  gate.resign()
  #expect(gate.covered)
  gate.activate(at: 1)
  #expect(!gate.covered)
  gate = AccessGate(policy: PrivacyPolicy(locked: true))
  gate.activate(at: 2)
  #expect(gate.requiresUnlock)
  gate.authorize()
  gate.background(at: 3)
  gate.activate(at: 3)
  #expect(gate.requiresUnlock)
  gate.policy.delay = .minute
  gate.authorize()
  gate.background(at: 4)
  gate.activate(at: 63)
  #expect(!gate.covered)
  gate.background(at: 64)
  gate.background(at: 90)
  gate.activate(at: 124)
  #expect(gate.requiresUnlock)
}
