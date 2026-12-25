import MetalKit
import SwiftUI

/// Draw on demand except during an active Just Sit visit.
@MainActor
final class RoomRenderer {
  static let load = Task { try? await RoomRenderer() }
  let gpu: MTLDevice
  private let queue: MTLCommandQueue
  private let pipeline: MTLRenderPipelineState
  private let dust: MTLRenderPipelineState
  private let atlas, side, outlook, olive, weatherAtlas: MTLTexture

  private let habitats: [MTLTexture]
  private init?() async throws {
    guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue(),
      let url = Bundle.main.url(forResource: "Relight", withExtension: "txt"),
      let weatherImage = UIImage(named: "Weather")?.cgImage,
      let image = Light.roomAtlas?.cgImage,
      let oliveImage = UIImage(named: "Olive")?.cgImage,
      let sideImage = UIImage(named: "Side")?.cgImage,
      let outlookImage = Light.lakeAtlas?.cgImage
    else { return nil }
    self.gpu = gpu
    self.queue = queue
    guard let outside = Bundle.main.url(forResource: "Outdoors", withExtension: "txt") else {
      return nil
    }
    let source =
      try String(contentsOf: outside, encoding: .utf8) + "\n"
      + String(contentsOf: url, encoding: .utf8)
    let library = try await gpu.makeLibrary(source: source, options: nil)
    let desc = MTLRenderPipelineDescriptor()
    desc.vertexFunction = library.makeFunction(name: "fullscreen")
    desc.fragmentFunction = library.makeFunction(name: "relight")
    desc.colorAttachments[0].pixelFormat = .bgra8Unorm
    pipeline = try await gpu.makeRenderPipelineState(descriptor: desc)
    desc.vertexFunction = library.makeFunction(name: "mote")
    desc.fragmentFunction = library.makeFunction(name: "scatter")
    let target = desc.colorAttachments[0]!
    target.isBlendingEnabled = true
    target.sourceRGBBlendFactor = .sourceAlpha
    target.destinationRGBBlendFactor = .oneMinusSourceAlpha
    target.sourceAlphaBlendFactor = .zero
    target.destinationAlphaBlendFactor = .one
    dust = try await gpu.makeRenderPipelineState(descriptor: desc)
    let loader = MTKTextureLoader(device: gpu)
    var scenes: [MTLTexture] = []
    for name in ["Ocean", "Forest", "City", "Beside"] {
      guard let cg = UIImage(named: name)?.cgImage else { return nil }
      scenes.append(try await loader.newTexture(cgImage: cg, options: [.SRGB: false]))
    }
    habitats = scenes
    weatherAtlas = try await loader.newTexture(cgImage: weatherImage, options: [.SRGB: false])
    olive = try await loader.newTexture(cgImage: oliveImage, options: [.SRGB: false])
    side = try await loader.newTexture(cgImage: sideImage, options: [.SRGB: false])
    outlook = try await loader.newTexture(cgImage: outlookImage, options: [.SRGB: false])
    atlas = try await loader.newTexture(
      cgImage: image, options: [.SRGB: false])
  }

  func draw(_ view: RoomSurface) {
    guard let companion = view.companion, let pass = view.currentRenderPassDescriptor,
      let drawable = view.currentDrawable,
      let command = queue.makeCommandBuffer(),
      let encoder = command.makeRenderCommandEncoder(descriptor: pass)
    else { return }
    let size = view.bounds.size
    let layout = RoomLayout(width: size.width, height: size.height)
    let now =
      view.returnReady == nil
      ? CACurrentMediaTime() : (view.departure?.start ?? CACurrentMediaTime())
    let exit = view.departure?.pose(at: now)
    let inward = view.departure?.inward == true
    let path = view.arrival
    let pose: Approach
    if let walk = view.departure, inward {
      pose = Approach(seconds: now - (walk.start + walk.delay))
    } else {
      pose = path == nil ? view.pose : Approach(seconds: 0)
    }
    let lighting = view.lighting
    let gaze = view.motion?.sample(elapsed: Double(lighting.z)) ?? Gaze()
    view.weatherAudio?.orient(gaze)
    view.surroundings?.orient(gaze)
    let heading = exit?.heading ?? path.map { Double.pi + $0.turn + $0.sway } ?? pose.yaw
    var values = [
      view.weights,
      SIMD4<Float>(Float(size.width), Float(size.height), Float(layout.side), Float(layout.top)),
      lighting,
      SIMD4(Float(pose.right), Float(pose.down), Float(pose.forward), Float(pose.roll)),
      SIMD4(
        Float(heading), Float(gaze.yaw), Float(exit?.pitch ?? path?.pitch ?? gaze.pitch),
        view.stormPhase),
      view.sky,
      SIMD4<Float>(
        view.closeTexture == nil ? 0 : 1, view.transition, view.framed ? 1 : 0,
        view.fromSeat ? 1 : 0),
      SIMD4<Float>(
        Float(path?.rise ?? 0), Float(path?.progress ?? 1),
        Float(path?.reveal ?? 1), path == nil ? 0 : 1),
      view.twilight, view.habitat,
      SIMD4<Float>(
        Float(exit?.advance ?? 0), Float(exit?.height ?? 0), Float(exit?.sway ?? 0),
        Float(exit?.roll ?? 0)),
      SIMD4<Float>(
        Float(exit?.look ?? 0), Float(exit?.opening ?? 0),
        exit == nil || view.destination == nil ? 0 : (inward ? -1 : 1), view.seatedOrigin ? 1 : 0),
      SIMD4<Float>(
        Float(view.departure?.initialGaze.yaw ?? 0), Float(view.departure?.initialGaze.pitch ?? 0),
        0, 0),

    ]
    values.append(contentsOf: view.objects)
    encoder.setRenderPipelineState(pipeline)
    encoder.setFragmentTexture(atlas, index: 0)
    encoder.setFragmentTexture(side, index: 1)
    encoder.setFragmentTexture(outlook, index: 2)
    encoder.setFragmentTexture(olive, index: 3)
    encoder.setFragmentTexture(companion, index: 4)
    encoder.setFragmentTexture(weatherAtlas, index: 5)
    encoder.setFragmentTexture(view.closeTexture ?? companion, index: 6)
    encoder.setFragmentTexture(view.previous ?? companion, index: 7)
    for (i, image) in habitats.enumerated() { encoder.setFragmentTexture(image, index: 8 + i) }
    encoder.setFragmentTexture(view.destination ?? outlook, index: 12)
    values.withUnsafeBytes { buffer in
      encoder.setFragmentBytes(buffer.baseAddress!, length: buffer.count, index: 0)
    }
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    if view.mode != .off && exit == nil {
      encoder.setRenderPipelineState(dust)
      values.withUnsafeBytes { encoder.setVertexBytes($0.baseAddress!, length: $0.count, index: 0) }
      encoder.drawPrimitives(
        type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: 72)
    }
    encoder.endEncoding()
    // Keep the outdoor view visible through shader and texture preparation.
    if let ready = view.returnReady, let walk = view.departure, view.destination != nil,
      view.signalled != walk
    {
      view.signalled = walk
      command.addCompletedHandler { buffer in
        if buffer.status == .completed { Task { @MainActor in ready(walk) } }
      }
    }
    #if DEBUG
      FrameProbe.observe(command, surface: "room")
    #endif
    command.present(drawable)
    command.commit()
  }
}

final class RoomSurface: MTKView {
  var motion: SeatMotion?
  var objects: [SIMD4<Float>] = [.zero]
  var companion: MTLTexture?
  var closeTexture: MTLTexture?
  var previous: MTLTexture?
  private var changed = 0.0
  var transition: Float {
    guard previous != nil else { return 1 }
    let u = min(1, max(0, (clock.elapsed - changed) / 1.65))
    if mode != .playing || u == 1 {
      previous = nil
      return 1
    }
    return Float(u * u * (3 - 2 * u))
  }
  var scene: Together?
  var closeArt: UIImage? {
    didSet {
      guard oldValue !== closeArt else { return }
      closeTexture = texture(closeArt)
    }
  }
  func stage(_ choice: Together?, image: UIImage?) {
    if scene != choice {
      previous = mode == .playing ? closeTexture ?? companion : nil
      changed = clock.elapsed
      scene = choice
    } else if image !== closeArt && previous != nil {
      // SwiftUI can publish the new scene one update before its artwork.
      changed = clock.elapsed
    }
    closeArt = image
  }
  var furniture: UIImage? {
    didSet {
      guard oldValue !== furniture else { return }
      companion = texture(furniture)
    }
  }
  private func texture(_ image: UIImage?) -> MTLTexture? {
    guard let cg = image?.cgImage, let device else { return nil }
    // A selected photo can change the renderer's color space. Normalize the
    // composited layer to premultiplied RGBA before submitting it to Metal.
    let width = cg.width
    let height = cg.height
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
    descriptor.usage = .shaderRead
    descriptor.storageMode = .shared
    guard
      let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let bytes = context.data,
      let texture = device.makeTexture(descriptor: descriptor)
    else {
      return nil
    }
    context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
    texture.replace(
      region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: bytes,
      bytesPerRow: width * 4)
    return texture
  }
  var renderer: RoomRenderer?
  var twilight = SIMD4<Float>.zero
  var weights = SIMD4<Float>.zero
  private var stormStart = 0.0
  var sky = SIMD4<Float>.zero {
    didSet {
      if oldValue.y == 0 && sky.y > 0 { stormStart = clock.elapsed }
    }
  }
  weak var surroundings: WeatherAudio?
  var habitat = SIMD4<Float>.zero
  weak var weatherAudio: WeatherAudio?
  private var lastPhase: Float = 0
  var stormPhase: Float {
    if mode == .off {
      lastPhase = 0
      stormStart = 0
    }
    if mode == .playing {
      lastPhase = Float(weatherAudio?.stormTime ?? (clock.elapsed - stormStart))
    }
    return lastPhase
  }
  var sources = SIMD2<Float>.zero
  private var clock = SittingClock()
  private(set) var mode = Ambience.off

  var lighting: SIMD4<Float> {
    clock.update(mode, at: CACurrentMediaTime())
    return SIMD4(sources.x, sources.y, Float(clock.elapsed), mode == .off ? 0 : 1)
  }

  var returning = false
  var fromSeat = false
  var framed = false
  var departure: OutdoorWalk?
  var signalled: OutdoorWalk?
  var returnReady: (@MainActor @Sendable (OutdoorWalk) -> Void)?
  var seatedOrigin: Bool { departure?.seated == true }
  private(set) var destination: MTLTexture?
  var destinationName: String? {
    didSet {
      guard oldValue != destinationName else { return }
      destination = nil
      if let destinationName, let device, let image = UIImage(named: destinationName)?.cgImage {
        destination = try? MTKTextureLoader(device: device).newTexture(
          cgImage: image, options: [.SRGB: false])
      }
    }
  }
  var arrival: Arrival? {
    guard !returning, scene != nil, let start else { return nil }
    return Arrival(seconds: CACurrentMediaTime() - start)
  }
  private var start: Double?
  private var seated = false
  private var continuous = false
  var pose: Approach {
    Approach(
      seconds: start.map {
        let elapsed = CACurrentMediaTime() - $0
        return returning ? Approach.duration - elapsed : elapsed
      } ?? (seated ? Approach.duration : 0))
  }

  func configure(_ next: Ambience, walkStart: Double?, atChair: Bool) {
    start = walkStart
    seated = atChair
    let moving = next == .playing || start != nil || departure != nil
    if moving != continuous {
      continuous = moving
      isPaused = !moving
      enableSetNeedsDisplay = !moving
    }
    preferredFramesPerSecond = start == nil && motion == nil && departure == nil ? 24 : 60
    if next != mode {
      clock.update(next, at: CACurrentMediaTime())
      mode = next
    }
    if isPaused { setNeedsDisplay() }
  }
  override func draw(_ rect: CGRect) {
    renderer?.draw(self)
  }
}

nonisolated struct LitRoom: UIViewRepresentable, Animatable {
  typealias Pair = AnimatablePair<Double, Double>
  let motion: SeatMotion?
  let renderer: RoomRenderer
  let scene: Together?
  let returning: Bool
  let fromSeat: Bool
  let framed: Bool
  let closeArt: UIImage?
  let objects: [SIMD4<Float>]
  let furniture: UIImage
  let walkStart: Double?
  let departure: OutdoorWalk?
  let returnReady: (@MainActor @Sendable (OutdoorWalk) -> Void)?
  let destinationName: String?
  let seated: Bool
  let ambience: Ambience
  var morning, amber, dusk, midnight, lamp, sun, gold, blue: Double
  var rain, thunder, mist, snow: Double
  let weatherAudio: WeatherAudio
  let surroundings: WeatherAudio?
  var ocean, forest, city: Double

  init(
    scene: Together?, returning: Bool, fromSeat: Bool, framed: Bool, closeArt: UIImage?,
    weather: Weather?,
    weatherAudio: WeatherAudio, habitat: Habitat, surroundings: WeatherAudio?,
    furniture: UIImage, things: [Belonging], motion: SeatMotion?,
    renderer: RoomRenderer, walkStart: Double?, departure: OutdoorWalk?,
    returnReady: (@MainActor @Sendable (OutdoorWalk) -> Void)?,
    seated: Bool,
    ambience: Ambience, illumination: Illumination
  ) {
    self.scene = scene
    self.returning = returning
    self.fromSeat = fromSeat
    self.framed = framed
    self.closeArt = closeArt
    self.weatherAudio = weatherAudio
    self.surroundings = surroundings
    ocean = habitat == .ocean ? 1 : 0
    forest = habitat == .forest ? 1 : 0
    city = habitat == .city ? 1 : 0
    rain = weather == .rain ? 1 : 0
    thunder = weather == .thunder ? 1 : 0
    mist = weather == .mist ? 1 : 0
    snow = weather == .snow ? 1 : 0
    self.motion = motion
    self.objects = Belonging.sceneParameters(things)
    self.furniture = furniture
    self.renderer = renderer
    self.ambience = ambience
    self.walkStart = walkStart
    self.departure = departure
    self.returnReady = returnReady
    destinationName = departure == nil ? nil : habitat.outdoorAsset
    self.seated = seated
    morning = illumination.weights.x
    amber = illumination.weights.y
    dusk = illumination.weights.z
    midnight = illumination.weights.w
    lamp = illumination.lamp
    sun = illumination.sun
    gold = illumination.gold
    blue = illumination.blue
  }

  typealias Four = AnimatablePair<Pair, Pair>
  typealias Lighting = AnimatablePair<Four, AnimatablePair<Four, Four>>
  var animatableData: AnimatablePair<Lighting, Four> {
    get { .init(lightingData, .init(.init(ocean, forest), .init(city, 0))) }
    set {
      lightingData = newValue.first
      ocean = newValue.second.first.first
      forest = newValue.second.first.second
      city = newValue.second.second.first
    }
  }
  private var lightingData: Lighting {
    get {
      .init(
        .init(.init(morning, amber), .init(dusk, midnight)),
        .init(
          .init(.init(lamp, sun), .init(gold, blue)), .init(.init(rain, thunder), .init(mist, snow))
        ))
    }
    set {
      morning = newValue.first.first.first
      amber = newValue.first.first.second
      dusk = newValue.first.second.first
      midnight = newValue.first.second.second
      lamp = newValue.second.first.first.first
      sun = newValue.second.first.first.second
      gold = newValue.second.first.second.first
      blue = newValue.second.first.second.second
      rain = newValue.second.second.first.first
      thunder = newValue.second.second.first.second
      mist = newValue.second.second.second.first
      snow = newValue.second.second.second.second
    }
  }

  @MainActor func makeUIView(context: Context) -> RoomSurface {
    let view = RoomSurface(frame: .zero, device: renderer.gpu)
    view.renderer = renderer
    view.preferredFramesPerSecond = 24
    view.isPaused = true
    view.enableSetNeedsDisplay = true
    view.isUserInteractionEnabled = false
    return view
  }

  @MainActor func updateUIView(_ view: RoomSurface, context: Context) {
    view.departure = departure
    view.returnReady = returnReady
    view.destinationName = destinationName
    view.weatherAudio = weatherAudio
    view.surroundings = surroundings
    view.habitat = SIMD4(Float(ocean), Float(forest), Float(city), 0)
    view.sky = SIMD4(Float(rain), Float(thunder), Float(mist), Float(snow))
    view.objects = objects
    view.furniture = furniture
    view.returning = returning
    view.fromSeat = fromSeat
    view.framed = framed
    view.stage(scene, image: closeArt)
    if walkStart != nil { view.previous = nil }
    view.motion = motion
    view.weights = SIMD4(Float(morning), Float(amber), Float(dusk), Float(midnight))
    view.twilight = SIMD4(Float(gold), Float(blue), 0, 0)
    view.sources = SIMD2(Float(lamp), Float(sun))
    view.configure(ambience, walkStart: walkStart, atChair: seated)
  }

  @MainActor static func dismantleUIView(_ view: RoomSurface, coordinator: ()) {
    view.departure = nil
    view.configure(.off, walkStart: nil, atChair: false)
  }
}
