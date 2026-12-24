import MetalKit
import SwiftUI

@MainActor final class OutdoorSurface: MTKView {
  private struct Engine {
    let gpu: MTLDevice
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState
    init?() {
      guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue(),
        let url = Bundle.main.url(forResource: "Outdoors", withExtension: "txt"),
        let source = try? String(contentsOf: url, encoding: .utf8)
      else { return nil }
      do {
        let library = try gpu.makeLibrary(source: source, options: nil)
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = library.makeFunction(name: "terrace")
        desc.fragmentFunction = library.makeFunction(name: "landscape")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try gpu.makeRenderPipelineState(descriptor: desc)
      } catch {
        assertionFailure("Outdoor shader failed: \(error)")
        return nil
      }
      self.gpu = gpu
      self.queue = queue
    }
  }
  private static let engine = Engine()
  private var texture: MTLTexture?
  private var clock = SittingClock()
  private var mode = Ambience.off
  private var motion: SeatMotion?
  private weak var sound: WeatherAudio?
  private var values = SIMD4<Float>.zero

  init(_ world: Habitat) {
    super.init(frame: .zero, device: Self.engine?.gpu)
    isUserInteractionEnabled = false
    isPaused = true
    enableSetNeedsDisplay = true
    preferredFramesPerSecond = 30
    switch world {
    case .lake: values.y = 0
    case .ocean: values.y = 1
    case .forest: values.y = 2
    case .city: values.y = 3
    }
    if let gpu = device, let image = UIImage(named: world.outdoorAsset)?.cgImage {
      texture = try? MTKTextureLoader(device: gpu).newTexture(
        cgImage: image, options: [.SRGB: false])
    }
    isHidden = Self.engine == nil || texture == nil
  }
  required init(coder: NSCoder) { fatalError("Use init(_:)") }

  func configure(_ next: Ambience, motion: SeatMotion?, sound: WeatherAudio?, candle: Float?) {
    if self.motion !== motion { self.motion?.configure(.off) }
    self.motion = motion
    motion?.configure(next)
    self.sound = sound
    values.z = candle ?? 0
    values.w = candle == nil ? 0 : 1
    if mode != next {
      clock.update(next, at: CACurrentMediaTime())
      mode = next
      isPaused = mode != .playing
      enableSetNeedsDisplay = isPaused
    }
    if isPaused { setNeedsDisplay() }
  }

  override func draw(_ rect: CGRect) {
    guard let engine = Self.engine, let texture, let pass = currentRenderPassDescriptor,
      let drawable = currentDrawable, let command = engine.queue.makeCommandBuffer(),
      let enc = command.makeRenderCommandEncoder(descriptor: pass)
    else { return }
    clock.update(mode, at: CACurrentMediaTime())
    let gaze = motion?.sample(elapsed: clock.elapsed) ?? Gaze()
    sound?.orient(gaze)
    values.x = Float(clock.elapsed)
    enc.setRenderPipelineState(engine.pipeline)
    enc.setFragmentTexture(texture, index: 0)
    enc.setFragmentBytes(&values, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    enc.endEncoding()
    #if DEBUG
      FrameProbe.observe(command, surface: "outdoor")
    #endif
    command.present(drawable)
    command.commit()
  }
}

struct OutdoorLandscape: UIViewRepresentable {
  let world: Habitat
  let mode: Ambience
  let motion: SeatMotion?
  let audio: WeatherAudio
  let candle: Float?
  func makeUIView(context: Context) -> OutdoorSurface { OutdoorSurface(world) }
  func updateUIView(_ view: OutdoorSurface, context: Context) {
    view.configure(mode, motion: motion, sound: audio, candle: candle)
  }
  static func dismantleUIView(_ view: OutdoorSurface, coordinator: ()) {
    view.configure(.off, motion: nil, sound: nil, candle: nil)
  }
}
