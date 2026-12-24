import Foundation

struct PrivacyPolicy: Codable, Equatable, Sendable {
  enum Sharing: String, Codable, CaseIterable {
    case names = "Place names"
    case numbered = "Place numbers"
    case off = "Off"
  }
  enum Delay: Int, Codable, CaseIterable {
    case immediate = 0
    case minute = 60
    case five = 300
    var title: String {
      switch self {
      case .immediate: "Immediately"
      case .minute: "After 1 minute"
      case .five: "After 5 minutes"
      }
    }
  }
  var locked = false
  var delay = Delay.immediate
  var sharing = Sharing.names

  func visible(_ destinations: [Destination]) -> [Destination] {
    guard !locked else { return [] }
    switch sharing {
    case .off: return []
    case .names: return destinations
    case .numbered:
      return destinations.enumerated().map { Destination(id: $1.id, label: "Place \($0 + 1)") }
    }
  }
}

struct AccessGate {
  var policy: PrivacyPolicy
  private(set) var requiresUnlock: Bool
  private var active = false
  private var away: TimeInterval?
  var covered: Bool { !active || requiresUnlock }
  init(policy: PrivacyPolicy = PrivacyPolicy()) {
    self.policy = policy
    requiresUnlock = policy.locked
  }
  mutating func authorize() { requiresUnlock = false }
  mutating func resign() { active = false }
  mutating func background(at time: TimeInterval) {
    resign()
    if away == nil { away = time }
    if policy.locked && policy.delay == .immediate { requiresUnlock = true }
  }
  mutating func activate(at time: TimeInterval) {
    if let away, policy.locked && (time < away || time - away >= Double(policy.delay.rawValue)) {
      requiresUnlock = true
    }
    away = nil
    active = true
  }
}
