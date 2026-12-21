import SceneKit
import SwiftUI

struct Stone: View {
  let reduced: Bool
  let holding: Bool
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
          colors: [.orange.opacity(0.58), .clear], center: .center, startRadius: 0,
          endRadius: w * 0.5)
        Ellipse().fill(.black.opacity(held && !reduced ? 0.21 : 0.39))
          .frame(width: w * 0.7, height: w * 0.068)
          .blur(radius: held && !reduced ? 16 : 9)
          .offset(y: h * 0.43)
        ForEach(1...3, id: \.self) { index in
          Ellipse().stroke(.white.opacity(0.32 / Double(index)), lineWidth: 0.85)
            .frame(width: w * 0.22 * CGFloat(index), height: w * 0.045 * CGFloat(index))
            .scaleEffect(1 + pose.lift * 3)
            .offset(y: h * 0.49)
        }
        Onyx(tiltX: pose.tiltX, tiltY: pose.tiltY, warmth: pose.warmth)
          .offset(y: -h * (pose.lift + 0.018))
      }
      .animation(
        reduced ? nil : .spring(response: held ? 0.28 : 0.6, dampingFraction: 0.82), value: pose
      )
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0)
          .updating($touch) { value, state, _ in state.track(value) }
          .onEnded { value in
            var contact = touch
            contact.track(value)
            send(contact.rolled ? .rollStone : .toggleStone)
          })
    }
    .sensoryFeedback(.impact(weight: .light), trigger: held)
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
    node.geometry?.firstMaterial?.emission.intensity = 0.68 + 0.26 * warmth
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
        uv.append(CGPoint(x: 0.5 + 0.32 * x - 0.09 * y, y: 0.50 - 0.29 * x - 0.21 * y))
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
    mesh.materials = [m]
    return mesh
  }
}
