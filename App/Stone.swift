import SceneKit
import SwiftUI

struct Stone: View {
  let reduced: Bool
  let holding: Bool
  let landing: Visit.Landing?
  let active: Bool
  let sound: Bool
  let slideSound: Bool
  @State private var feedback = StoneFeedback()
  let light: Light
  let empty: Bool
  let restore: () -> Void
  @State private var travel = 0.0
  @State private var gone = false
  @State private var moving = false
  let send: (Visit.Action) -> Void
  private struct Contact {
    var point: CGPoint?
    var rolled = false
    mutating func track(_ value: DragGesture.Value) {
      point = value.location
      // Remember a roll even when the finger comes back to its starting point.
      rolled = rolled || hypot(value.translation.width, value.translation.height) >= 10
    }
  }
  @GestureState private var touch = Contact()
  private var held: Bool { !empty && (holding || touch.point != nil) }
  var body: some View {
    GeometryReader { proxy in
      let w = proxy.size.width
      let h = proxy.size.height
      let point = touch.point ?? CGPoint(x: w / 2, y: h / 2)
      let pose = StonePose(
        held: held, x: 2 * point.x / max(w, 1) - 1, y: 2 * point.y / max(h, 1) - 1, reduced: reduced
      )
      let lift: Double = held && !reduced ? 1 : 0
      let distance = abs(travel)
      let x = w * (0.25 * travel + (gone && !reduced ? 0.54 : 0))
      let y = h * (0.01 - distance * 0.14 - lift * 0.10 - (gone && !reduced ? 0.8 : 0))
      let scale = 0.32 + lift * 0.39 - distance * 0.08
      ZStack {
        Image(uiImage: UIImage(named: "Walnut") ?? UIImage()).resizable().frame(width: w, height: h)
          .saturation(light == .midnight ? 0.64 : 0.94)
          .brightness(light == .midnight ? -0.105 : light == .morning ? 0.085 : 0)
          .overlay(
            LinearGradient(
              colors: [light.wall.opacity(0.08), .clear, .black.opacity(0.15)],
              startPoint: .topLeading, endPoint: .bottomTrailing)
          )
          .scaleEffect(1 + lift * 0.045)
          .blur(radius: lift * 3.5)
          .compositingGroup().mask(
            LinearGradient(
              stops: [
                .init(color: .clear, location: 0), .init(color: .black, location: 0.14),
                .init(color: .black, location: 0.87), .init(color: .clear, location: 1),
              ], startPoint: .top, endPoint: .bottom
            ).frame(width: w, height: h))
        Ellipse().fill(.black.opacity(0.82 - lift * 0.47))
          .frame(width: w * scale * 0.9, height: w * scale * 0.34)
          .blur(radius: 5 + 18 * lift)
          .offset(x: x + w * 0.027, y: h * 0.084 + y + h * lift * 0.19)
          .opacity(gone ? 0 : 1)
        RadialGradient(
          colors: [.orange.opacity(0.22 + lift * 0.16), .clear], center: .center, startRadius: 0,
          endRadius: w * scale * 0.67
        )
        .offset(x: x, y: y).opacity(gone ? 0 : 1)
        Onyx(
          tiltX: pose.tiltX - distance * 0.38,
          tiltY: pose.tiltY + travel * 0.77 + (gone && !reduced ? 2.6 : 0), warmth: pose.warmth,
          live: active && held && !reduced
        )
        .frame(width: w, height: w / 1.2)
        .scaleEffect(gone && !reduced ? 0.06 : scale)
        .rotationEffect(.degrees(23 + travel * 28))
        .offset(x: x, y: y).opacity(gone ? 0 : 1)
      }
      .frame(width: w, height: h)
      .animation(
        reduced ? nil : .spring(response: held ? 0.42 : 0.62, dampingFraction: 0.9), value: pose
      )
      .onAppear { gone = empty }
      .onChange(of: empty) { _, newValue in
        withAnimation(reduced ? nil : .easeIn(duration: 0.57)) { gone = newValue }
      }
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0)
          .updating($touch) { value, state, _ in if !empty && !moving { state.track(value) } }
          .onChanged { value in
            guard !empty, !moving else { return }
            if landing != nil { send(.interruptLanding) }
            if active { feedback.rub(value.location, in: proxy.size) }
          }
          .onEnded { value in
            if empty {
              restore()
              return
            }
            guard !moving else { return }
            var contact = touch
            contact.track(value)
            let speed = hypot(value.velocity.width, value.velocity.height)
            if contact.rolled && speed > 380 {
              let direction: Double = value.translation.width < 0 ? -1 : 1
              send(.glide(direction * min(1, 0.56 + speed / 2200)))
            } else {
              send(contact.rolled ? .rollStone : .toggleStone)
            }
          })
    }
    .sensoryFeedback(.impact(weight: .light), trigger: held) { _, next in next && active }
    .onChange(of: touch.point == nil) { _, ended in if ended { feedback.endTouch() } }
    .onChange(of: slideSound) { _, enabled in if !enabled { feedback.stopSlide() } }
    .onChange(of: sound) { _, enabled in if !enabled { feedback.stopContact() } }
    .onChange(of: active) { _, visible in if !visible { feedback.stop() } }
    .onDisappear { feedback.stop() }
    .task(id: landing) {
      moving = false
      travel = 0
      guard let landing else { return }
      guard active else {
        send(.interruptLanding)
        return
      }
      feedback.prepare(sound: sound)
      do {
        if !reduced {
          if case .glide(let force) = landing {
            moving = true
            if slideSound { feedback.startSlide(force: force) }
            defer { feedback.stopSlide() }
            let start = CACurrentMediaTime()
            while true {
              let t = (CACurrentMediaTime() - start) / TrayMotion.duration
              travel = force * TrayMotion.travel(t)
              feedback.followSlide(position: travel)
              if t >= 1 { break }
              try await Task.sleep(for: .milliseconds(16))
            }
          } else {
            try await Task.sleep(for: .seconds(StonePose.descent))
          }
        }
        try Task.checkCancellation()
        feedback.land(sound: sound)
        if !reduced { try await Task.sleep(for: .milliseconds(240)) }
        try Task.checkCancellation()
        send(.finishLanding)
      } catch { feedback.stop() }
    }
    .accessibilityElement()
    .accessibilityIdentifier("closeUpStone")
    .accessibilityLabel(empty ? "Empty tray" : holding ? "Release the stone" : "Hold the stone")
    .accessibilityAddTraits(.isButton)
    .accessibilityAction { if empty { restore() } else { send(.toggleStone) } }
  }
}

/// Orthographic camera and a fixed softbox. The stone rolls underneath the light.
nonisolated struct Onyx: UIViewRepresentable, Animatable {
  var tiltX, tiltY, warmth: Double
  let live: Bool
  var animatableData: AnimatablePair<AnimatablePair<Double, Double>, Double> {
    get { .init(.init(tiltX, tiltY), warmth) }
    set {
      tiltX = newValue.first.first
      tiltY = newValue.first.second
      warmth = newValue.second
    }
  }

  @MainActor func makeUIView(context: Context) -> SCNView {
    let view = SCNView()
    view.preferredFramesPerSecond = 24
    view.isOpaque = false
    view.backgroundColor = .clear
    view.isUserInteractionEnabled = false
    view.antialiasingMode = .multisampling4X
    let scene = SCNScene()
    let camera = SCNNode()
    camera.camera = SCNCamera()
    camera.camera?.usesOrthographicProjection = true
    camera.camera?.orthographicScale = 1.44
    camera.position.z = 5
    scene.rootNode.addChildNode(camera)
    let stone = SCNNode(geometry: Self.pebble())
    stone.name = "onyx"
    scene.rootNode.addChildNode(stone)
    for (position, power) in [
      (SCNVector3(-3, 4, 3), CGFloat(850)), (SCNVector3(4, 1, -2), CGFloat(680)),
    ] {
      let node = SCNNode()
      node.light = SCNLight()
      node.light?.type = .directional
      node.light?.intensity = power
      node.position = position
      node.look(at: SCNVector3Zero)
      scene.rootNode.addChildNode(node)
    }
    view.scene = scene
    view.pointOfView = camera
    return view
  }

  @MainActor func updateUIView(_ view: SCNView, context: Context) {
    guard let node = view.scene?.rootNode.childNode(withName: "onyx", recursively: false) else {
      return
    }
    SCNTransaction.begin()
    SCNTransaction.disableActions = true
    node.eulerAngles = SCNVector3(Float(tiltX), Float(tiltY), 0.54)
    let material = node.geometry?.firstMaterial
    material?.emission.intensity = 0.62 + 0.22 * warmth
    material?.setValue(NSNumber(value: Float(live ? warmth : 0)), forKey: "currentStrength")
    view.isPlaying = live
    view.rendersContinuously = live
    SCNTransaction.commit()
    view.setNeedsDisplay()
  }

  // Project the interior of the honey onyx photograph onto a smooth ellipsoid.
  // Keeping the UVs inside the mineral avoids baking the transparent halo into the rim.
  @MainActor private static func pebble() -> SCNGeometry {
    let n = 96
    var vertices = [SCNVector3]()
    var normals = [SCNVector3]()
    var uv = [CGPoint]()
    var indices = [Int32]()
    for row in 0...n {
      let a = Double(row) * Double.pi / Double(n)
      for col in 0...n {
        let b = Double(col) * 2 * Double.pi / Double(n)
        let x = sin(a) * cos(b)
        let y = cos(a)
        let z = sin(a) * sin(b)
        vertices.append(SCNVector3(1.62 * x, 0.96 * y, 0.60 * z))
        let normal = simd_normalize(SIMD3<Float>(Float(x / 1.62), Float(y / 0.96), Float(z / 0.60)))
        normals.append(SCNVector3(normal))
        let sample = StonePose.texture(x: x, y: y)
        uv.append(CGPoint(x: sample.x, y: sample.y))
        if row < n && col < n {
          let i = Int32(row * (n + 1) + col)
          let j = i + Int32(n + 1)
          indices += [i, i + 1, j, j, i + 1, j + 1]
        }
      }
    }
    let mesh = SCNGeometry(
      sources: [.init(vertices: vertices), .init(normals: normals), .init(textureCoordinates: uv)],
      elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
    let m = SCNMaterial()
    m.lightingModel = .blinn
    let texture = UIImage(named: "Stone")
    m.diffuse.contents = texture
    m.diffuse.intensity = 0.52
    m.emission.contents = texture
    m.specular.contents = UIColor(white: 0.72, alpha: 1)
    m.shininess = 0.54
    m.shaderModifiers = [
      .surface: """
      #pragma arguments
      float currentStrength;
      #pragma body
      float2 mineralUV = _surface.diffuseTexcoord;
      float phase = scn_frame.time * 0.63;
      float vein = smoothstep(0.03, 0.32, _surface.diffuse.g);
      float band = 0.5 + 0.5 * sin(phase + 11.0 * mineralUV.x + 4.0 * mineralUV.y
          + 0.8 * sin(14.0 * mineralUV.y - phase * 0.37));
      float glow = currentStrength * band * band * (0.16 + 0.84 * vein);
      _surface.emission.rgb += float3(0.25,0.205,0.085) * glow;
      """
    ]
    mesh.materials = [m]
    return mesh
  }
}
