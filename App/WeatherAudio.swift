import AVFoundation

extension Weather {
  var title: String {
    switch self {
    case .rain: return "Rain at Dusk"
    case .thunder: return "Distant Thunder"
    case .mist: return "Morning Mist"
    case .snow: return "Midnight Snow"
    }
  }
  var icon: String {
    switch self {
    case .rain: return "cloud.rain"
    case .thunder: return "cloud.bolt"
    case .mist: return "sun.haze"
    case .snow: return "cloud.snow"
    }
  }
}

@MainActor final class WeatherAudio {
  private var player: AVAudioPlayer?
  private var current: Weather?
  private var fading: AVAudioPlayer?
  private var fadeTask: Task<Void, Never>?
  private func finishFade() {
    fadeTask?.cancel()
    fadeTask = nil
    fading?.stop()
    fading = nil
  }
  var stormTime: Double? { current == .thunder ? player?.currentTime : nil }
  func stop() {
    finishFade()
    player?.stop()
    player = nil
    current = nil
  }
  func play(_ weather: Weather?) {
    guard let weather else {
      stop()
      return
    }
    guard let url = Bundle.main.url(forResource: weather.rawValue, withExtension: "wav") else {
      stop()
      return
    }
    do {
      let next = try AVAudioPlayer(contentsOf: url)
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      next.numberOfLoops = -1
      next.volume = 0
      guard next.play() else {
        stop()
        return
      }
      finishFade()
      if let previous = player {
        fading = previous
        previous.setVolume(0, fadeDuration: 0.75)
        fadeTask = Task { @MainActor [weak self] in
          do { try await Task.sleep(for: .milliseconds(790)) } catch { return }
          self?.finishFade()
        }
      }
      current = weather
      player = next
      next.setVolume(0.65, fadeDuration: 1.35)
    } catch { stop() }
  }
}
