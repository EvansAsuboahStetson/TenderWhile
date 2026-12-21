import AVFoundation
import UIKit

@MainActor final class StoneFeedback {
  private let texture = UIImpactFeedbackGenerator(style: .light)
  private let contact = UIImpactFeedbackGenerator(style: .soft)
  private var grain = StoneGrain()
  private var player: AVAudioPlayer?
  private var slide: AVAudioPlayer?
  private static let side = 96
  private static let mineral: [UInt8] = {
    var samples = [UInt8](repeating: 128, count: side * side)
    guard let image = UIImage(named: "Stone")?.cgImage else { return samples }
    samples.withUnsafeMutableBytes { bytes in
      guard
        let c = CGContext(
          data: bytes.baseAddress, width: side, height: side, bitsPerComponent: 8,
          bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(),
          bitmapInfo: CGImageAlphaInfo.none.rawValue)
      else { return }
      c.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
    }
    return samples
  }()
  func rub(_ point: CGPoint, in size: CGSize) {
    guard size.height > 0 else { return }
    // Invert the orthographic projection and the stone's resting rotation.
    let x = (point.x - size.width / 2) * 2.88 / size.height
    let y = (0.427 - point.y / size.height) * 2.88
    let u = (cos(0.54) * x + sin(0.54) * y) / 1.62
    let v = (-sin(0.54) * x + cos(0.54) * y) / 0.96
    guard u * u + v * v <= 1 else {
      grain = StoneGrain()
      return
    }
    let uv = StonePose.texture(x: u, y: v)
    let col = Int(uv.x * Double(Self.side))
    let row = Int(uv.y * Double(Self.side))
    let light = Double(Self.mineral[row * Self.side + col]) / 255
    if let intensity = grain.sample(
      x: point.x, y: point.y, time: CACurrentMediaTime(), light: light)
    {
      texture.impactOccurred(intensity: intensity)
    }
  }
  func endTouch() { grain = StoneGrain() }
  func startSlide(force: Double) {
    stopSlide()
    guard let url = Bundle.main.url(forResource: "Slide", withExtension: "wav") else { return }
    do {
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      let sound = try AVAudioPlayer(contentsOf: url)
      sound.volume = Float(min(1, abs(force)))
      if sound.play() { slide = sound }
    } catch { stopSlide() }
  }
  func followSlide(position: Double) {
    slide?.pan = Float(position * 0.46)
  }
  func stopSlide() {
    slide?.stop()
    slide = nil
  }
  func prepare(sound: Bool) {
    contact.prepare()
    guard sound, let url = Bundle.main.url(forResource: "Contact", withExtension: "wav") else {
      return
    }
    do {
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      player = try AVAudioPlayer(contentsOf: url)
      player?.prepareToPlay()
    } catch { player = nil }
  }
  func land(sound: Bool) {
    contact.impactOccurred(intensity: 0.62)
    if sound { player?.play() }
  }
  func stopContact() {
    player?.stop()
    player = nil
  }
  func stop() {
    stopSlide()
    stopContact()
    endTouch()
  }
}
