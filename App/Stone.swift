import SceneKit
import SwiftUI

struct Stone: View {
  let reduced: Bool
  let holding: Bool
  let landing: Visit.Landing?
  let active: Bool
  let sound: Bool
  @State private var feedback = StoneFeedback()
  @State private var spread = false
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
  private var held: Bool { holding || touch.point != nil }
  var body: some View {
    GeometryReader { proxy in
      let w = proxy.size.width
      let h = proxy.size.height
      let point = touch.point ?? CGPoint(x: w / 2, y: h / 2)
      let pose = StonePose(
        held: held, x: 2 * point.x / max(w, 1) - 1, y: 2 * point.y / max(h, 1) - 1, reduced: reduced
      )
      ZStack {
        RadialGradient(
          colors: [
            .yellow.opacity(held ? 0.32 : 0.06), .orange.opacity(held ? 0.40 : 0.18), .clear,
          ], center: .center, startRadius: 0,
          endRadius: h * 0.50)
        Ellipse().fill(.black.opacity(held && !reduced ? 0.21 : 0.39))
          .frame(width: w * 0.7, height: w * 0.068)
          .blur(radius: held && !reduced ? 16 : 9)
          .offset(y: h * 0.43)
        if !reduced {
          Ellipse().fill(
            RadialGradient(
              colors: [.white.opacity(0.64), .yellow.opacity(0.34), .clear], center: .center,
              startRadius: 0, endRadius: h * 0.49)
          )
          .frame(width: w, height: h).scaleEffect(x: spread ? 1.75 : 0.12, y: spread ? 0.44 : 0.06)
          .opacity(spread ? 0 : (landing != nil ? 0.68 : 0))
          .offset(y: h * 0.43)
        }
        Onyx(
          tiltX: pose.tiltX, tiltY: pose.tiltY, warmth: pose.warmth,
          live: active && held && !reduced
        )
        .offset(y: -h * (pose.lift + 0.018))
      }
      .animation(
        reduced
          ? nil
          : (held
            ? .spring(response: 0.32, dampingFraction: 0.86)
            : .timingCurve(0.36, 0.0, 0.78, 0.64, duration: StonePose.descent)), value: pose
      )
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0)
          .updating($touch) { value, state, _ in state.track(value) }
          .onChanged { value in
            if landing != nil { send(.interruptLanding) }
            if active { feedback.rub(value.location, in: proxy.size) }
          }
          .onEnded { value in
            var contact = touch
            contact.track(value)
            send(contact.rolled ? .rollStone : .toggleStone)
          })
    }
    .sensoryFeedback(.impact(weight: .light), trigger: held) { _, next in next && active }
    .onChange(of: touch.point == nil) { _, ended in if ended { feedback.endTouch() } }
    .onChange(of: sound) { _, enabled in if !enabled { feedback.stop() } }
    .onChange(of: active) { _, visible in if !visible { feedback.stop() } }
    .onDisappear { feedback.stop() }
    .task(id: landing) {
      spread = false
      guard active, landing != nil else { return }
      feedback.prepare(sound: sound)
      do {
        if !reduced { try await Task.sleep(for: .seconds(StonePose.descent)) }
        try Task.checkCancellation()
        feedback.land(sound: sound)
        if !reduced {
          withAnimation(.easeOut(duration: StonePose.afterglow)) { spread = true }
          try await Task.sleep(for: .seconds(StonePose.afterglow))
        }
        try Task.checkCancellation()
        send(.finishLanding)
      } catch { feedback.stop() }
    }
    .accessibilityElement()
    .accessibilityIdentifier("closeUpStone")
    .accessibilityLabel(holding ? "Release the stone" : "Hold the stone")
    .accessibilityAddTraits(.isButton)
    .accessibilityAction { send(.toggleStone) }
  }
}

/// Orthographic camera and a fixed softbox. The stone rolls underneath the light.
nonisolated private struct Onyx: UIViewRepresentable, Animatable {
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
