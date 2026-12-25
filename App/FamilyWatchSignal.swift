import Foundation

// Only a random screening ID and refresh hints cross this optional connection.
// The relay cannot start a film or change the authoritative CloudKit timeline.
@MainActor final class WatchSignal {
  private var socket: URLSessionWebSocketTask?
  private var reader: Task<Void, Never>?
  private(set) var connected = false

  func listen(_ id: UUID, onChange: @escaping @MainActor () async -> Void) {
    guard let address = Bundle.main.object(forInfoDictionaryKey: "FamilyWatchRelay") as? String,
      let url = URL(string: address), url.scheme == "wss", url.host != nil
    else { return }
    let task = URLSession.shared.webSocketTask(with: url)
    task.maximumMessageSize = 64
    socket = task
    task.resume()
    reader = Task { [weak self] in
      defer { self?.connected = false }
      do {
        try await task.send(.string(id.uuidString))
        while !Task.isCancelled {
          switch try await task.receive() {
          case .string("ready"): self?.connected = true
          case .string("refresh"):
            await onChange()
            try await Task.sleep(for: .milliseconds(300))
          default: return
          }
        }
      } catch { return }
    }
  }
  func notify() {
    guard connected, let socket else { return }
    socket.send(.string("refresh")) { _ in }
  }
  func stop() {
    reader?.cancel()
    socket?.cancel(with: .goingAway, reason: nil)
    reader = nil
    socket = nil
    connected = false
  }
}
