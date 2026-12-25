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
  private var player: WindowSound?
  private var current: Weather?
  private var fading: WindowSound?
  private var fadeTask: Task<Void, Never>?
  func orient(_ gaze: Gaze) {
    player?.orient(gaze)
    fading?.orient(gaze)
  }
  private func finishFade() {
    fadeTask?.cancel()
    fadeTask = nil
    fading?.stop()
    fading = nil
  }
  #if DEBUG && targetEnvironment(simulator)
    var rendered: Bool { (player?.currentTime ?? 0) > 0.5 }
  #endif
  var stormTime: Double? { current == .thunder ? player?.currentTime : nil }
  func stop() {
    finishFade()
    player?.stop()
    player = nil
    current = nil
  }
  func play(_ weather: Weather?) {
    play(resource: weather?.rawValue, weather: weather)
  }
  func playEnvironment(_ habitat: Habitat?, outdoors: Bool = false) {
    play(resource: outdoors ? habitat?.outdoorAsset : habitat?.asset, weather: nil)
  }
  private func play(resource: String?, weather: Weather?) {
    guard let resource, let url = Bundle.main.url(forResource: resource, withExtension: "wav")
    else {
      stop()
      return
    }
    do {
      let next = try WindowSound(url: url)
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      next.setVolume(0, fadeDuration: 0)
      guard next.play() else {
        stop()
        return
      }
      finishFade()
      if let previous = player {
        fading = previous
        previous.setVolume(0, fadeDuration: 1.25)
        fadeTask = Task { @MainActor [weak self] in
          do { try await Task.sleep(for: .milliseconds(1300)) } catch { return }
          self?.finishFade()
        }
      }
      current = weather
      player = next
      #if DEBUG && targetEnvironment(simulator)
        if CommandLine.arguments.contains("-testSpatial") { return }
      #endif
      next.setVolume(weather == nil ? 0.40 : 0.52, fadeDuration: fading == nil ? 1.65 : 1.25)
    } catch { stop() }
  }
}

/// The two channels are fixed to opposite edges of the window. Rotate the
/// listener, never the soundstage. Headphones get binaural directional cues.
@MainActor private final class WindowSound {
  private let engine = AVAudioEngine()
  private let window = AVAudioEnvironmentNode()
  private let sources = [AVAudioPlayerNode(), AVAudioPlayerNode()]
  private var fade: Task<Void, Never>?
  private let duration: Double

  init(url: URL) throws {
    let file = try AVAudioFile(forReading: url)
    let format = file.processingFormat
    let count = AVAudioFrameCount(file.length)
    guard count > 0, format.channelCount == 2,
      let input = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
      let mono = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 1)
    else { throw CocoaError(.fileReadCorruptFile) }
    duration = Double(count) / format.sampleRate
    try file.read(into: input)
    engine.attach(window)
    engine.connect(window, to: engine.mainMixerNode, format: nil)
    window.distanceAttenuationParameters.referenceDistance = 3
    for (i, node) in sources.enumerated() {
      guard let buffer = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: count),
        let src = input.floatChannelData, let dst = buffer.floatChannelData
      else { throw CocoaError(.fileReadCorruptFile) }
      buffer.frameLength = input.frameLength
      dst[0].update(from: src[i], count: Int(input.frameLength))
      engine.attach(node)
      engine.connect(node, to: window, format: mono)
      node.position = AVAudio3DPoint(x: i == 0 ? -1.45 : 1.45, y: 0.35, z: -2.1)
      node.renderingAlgorithm = .HRTF
      node.scheduleBuffer(buffer, at: nil, options: .loops)
    }
  }

  func orient(_ gaze: Gaze) {
    let x = sin(gaze.yaw)
    let z = cos(gaze.yaw)
    let y = sin(gaze.pitch)
    let h = cos(gaze.pitch)
    window.listenerVectorOrientation = AVAudio3DVectorOrientation(
      forward: AVAudio3DVector(x: Float(x * h), y: Float(y), z: Float(-z * h)),
      up: AVAudio3DVector(x: Float(-x * y), y: Float(h), z: Float(z * y)))
  }

  var currentTime: Double? {
    guard let node = sources.first, let render = node.lastRenderTime,
      let time = node.playerTime(forNodeTime: render)
    else { return nil }
    return (Double(time.sampleTime) / time.sampleRate).truncatingRemainder(dividingBy: duration)
  }

  func play() -> Bool {
    do {
      try engine.start()
      let start = AVAudioTime(
        hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.06))
      for node in sources { node.play(at: start) }
      return true
    } catch { return false }
  }

  func setVolume(_ level: Float, fadeDuration: Double) {
    fade?.cancel()
    let mixer = engine.mainMixerNode
    let initial = mixer.outputVolume
    guard fadeDuration > 0 else {
      mixer.outputVolume = level
      return
    }
    fade = Task { @MainActor in
      for step in 1...48 {
        do { try await Task.sleep(for: .seconds(fadeDuration / 48)) } catch { return }
        mixer.outputVolume = initial + (level - initial) * Float(step) / 48
      }
    }
  }

  func stop() {
    fade?.cancel()
    engine.stop()
  }
}
