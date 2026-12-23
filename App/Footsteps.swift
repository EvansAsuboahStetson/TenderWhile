import AVFoundation

/// Walks share the same footfall cadence. Ambient respects silent mode.
@MainActor final class Footsteps {
  private var player: AVAudioPlayer?
  func start(beside: Bool = false, returning: Bool = false, outdoor: OutdoorWalk? = nil) {
    stop()
    guard let url = Bundle.main.url(forResource: "Steps", withExtension: "wav") else { return }
    do {
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      player = try AVAudioPlayer(contentsOf: url)
      if let outdoor, let player {
        player.play(atTime: player.deviceCurrentTime + outdoor.delay)
      } else if returning, let player {
        // First recorded heel at 0.44 s meets the final outbound contact at 2.60 s.
        player.play(atTime: player.deviceCurrentTime + Approach.duration - 2.60 - 0.44)
      } else if beside, let player {
        // Leave the glance and rise silent. Fade before the fourth footfall.
        player.play(atTime: player.deviceCurrentTime + Arrival.stepDelay)
        fade = Task { @MainActor in
          do { try await Task.sleep(for: .seconds(Arrival.stepDelay + 2.19)) } catch { return }
          player.setVolume(0, fadeDuration: 0.22)
        }
      } else {
        player?.play()
      }
    } catch { stop() }
  }
  private var fade: Task<Void, Never>?
  func stop() {
    fade?.cancel()
    fade = nil
    player?.stop()
    player = nil
  }
}
