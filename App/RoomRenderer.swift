import MetalKit
import SwiftUI

/// One draw per parameter change. No display link or timer while the room is still.
@MainActor
final class RoomRenderer {
  static let load = Task { try? await RoomRenderer() }
  let gpu: MTLDevice
  private let queue: MTLCommandQueue
  private let pipeline: MTLRenderPipelineState
  private let atlas: MTLTexture

  private init?() async throws {
    guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue(),
      let url = Bundle.main.url(forResource: "Relight", withExtension: "txt"),
      let image = UIImage(named: "Rooms")?.cgImage
    else { return nil }
    self.gpu = gpu
    self.queue = queue
    let source = try String(contentsOf: url, encoding: .utf8)
    let library = try await gpu.makeLibrary(source: source, options: nil)
    let desc = MTLRenderPipelineDescriptor()
    desc.vertexFunction = library.makeFunction(name: "fullscreen")
    desc.fragmentFunction = library.makeFunction(name: "relight")
    desc.colorAttachments[0].pixelFormat = .bgra8Unorm
    pipeline = try await gpu.makeRenderPipelineState(descriptor: desc)
    atlas = try await MTKTextureLoader(device: gpu).newTexture(
      cgImage: image, options: [.SRGB: false])
  }

  func draw(_ view: RoomSurface) {
    guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
      let command = queue.makeCommandBuffer(),
      let encoder = command.makeRenderCommandEncoder(descriptor: pass)
    else { return }
    let size = view.bounds.size
    let layout = RoomLayout(width: size.width, height: size.height)
    let values = [
      view.weights,
      SIMD4<Float>(Float(size.width), Float(size.height), Float(layout.side), Float(layout.top)),
      view.sources,
    ]
    encoder.setRenderPipelineState(pipeline)
    encoder.setFragmentTexture(atlas, index: 0)
    values.withUnsafeBytes { buffer in
      encoder.setFragmentBytes(buffer.baseAddress!, length: buffer.count, index: 0)
    }
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.endEncoding()
    command.present(drawable)
    command.commit()
  }
}

final class RoomSurface: MTKView {
  var renderer: RoomRenderer?
  var weights = SIMD4<Float>.zero
  var sources = SIMD4<Float>.zero
  override func draw(_ rect: CGRect) {
    renderer?.draw(self)
  }
}

nonisolated struct LitRoom: UIViewRepresentable, Animatable {
  typealias Pair = AnimatablePair<Double, Double>
  let renderer: RoomRenderer
  var morning, amber, dusk, midnight, lamp, sun: Double

  init(renderer: RoomRenderer, light: Light, brightness: Double, sun: Double) {
    self.renderer = renderer
    morning = light == .morning ? 1 : 0
    amber = light == .amber ? 1 : 0
    dusk = light == .dusk ? 1 : 0
    midnight = light == .midnight ? 1 : 0
    lamp = brightness
    self.sun = sun
  }

  var animatableData: AnimatablePair<AnimatablePair<Pair, Pair>, Pair> {
    get { .init(.init(.init(morning, amber), .init(dusk, midnight)), .init(lamp, sun)) }
    set {
      morning = newValue.first.first.first
      amber = newValue.first.first.second
      dusk = newValue.first.second.first
      midnight = newValue.first.second.second
      lamp = newValue.second.first
      sun = newValue.second.second
    }
  }

  @MainActor func makeUIView(context: Context) -> RoomSurface {
    let view = RoomSurface(frame: .zero, device: renderer.gpu)
    view.renderer = renderer
    view.isPaused = true
    view.enableSetNeedsDisplay = true
    view.isUserInteractionEnabled = false
    return view
  }

  @MainActor func updateUIView(_ view: RoomSurface, context: Context) {
    view.weights = SIMD4(Float(morning), Float(amber), Float(dusk), Float(midnight))
    view.sources = SIMD4(Float(lamp), Float(sun), 0, 0)
    view.setNeedsDisplay()
  }
}
