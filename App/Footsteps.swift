import AVFoundation

/// Only invoked by the user's Just sit action. Ambient respects silent mode.
@MainActor final class Footsteps {
  private var player: AVAudioPlayer?
  func start() {
    guard let url = Bundle.main.url(forResource: "Steps", withExtension: "wav") else { return }
    do {
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      player = try AVAudioPlayer(contentsOf: url)
      player?.play()
    } catch { stop() }
  }
  func stop() {
    player?.stop()
    player = nil
  }
}
