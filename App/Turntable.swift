import SceneKit
import SwiftUI

struct Turntable: View {
  let player: OurSongs
  let still: Bool
  var outside = false
  var warmth = 0.4
  var sun = 0.0

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 24, paused: still || !player.playing)) { _ in
      RecordDeck(
        outside: outside, warmth: warmth, sun: sun, lowered: player.playing,
        still: still, seconds: still ? 0 : player.time, progress: player.fraction)
    }
    .aspectRatio(outside ? 2.22 : 1.5, contentMode: .fit)
    .accessibilityHidden(true)
  }
}

// Model units are tenths of the cabinet width. The platter, label and arm share one camera.
private final class DeckSurface: SCNView {
  override func layoutSubviews() {
    super.layoutSubviews()
    setNeedsDisplay()
  }
}

private struct RecordDeck: UIViewRepresentable {
  let outside: Bool
  let warmth, sun: Double
  let lowered, still: Bool
  let seconds, progress: Double

  final class Parts {
    let disc = SCNNode()
    let arm = SCNNode()
    let key = SCNNode()
    var lowered: Bool?
    var trackingStarts: CFTimeInterval = 0
  }
  func makeCoordinator() -> Parts { Parts() }

  private static let walnut = UIImage(named: "Turntable")
  private static let label: UIImage = {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: 512, height: 512), format: format).image {
      context in
      let c = context.cgContext
      c.addEllipse(in: CGRect(x: 0, y: 0, width: 512, height: 512))
      c.clip()
      c.setFillColor(UIColor(red: 0.79, green: 0.46, blue: 0.21, alpha: 1).cgColor)
      c.fill(CGRect(x: 0, y: 0, width: 512, height: 512))
      c.setStrokeColor(UIColor.brown.cgColor)
      for inset in [17, 22, 189] {
        c.setLineWidth(3)
        c.strokeEllipse(
          in: CGRect(x: 0, y: 0, width: 512, height: 512).insetBy(
            dx: CGFloat(inset), dy: CGFloat(inset)))
      }
      for (word, y, size) in [("TENDERWHILE", 112, 46), ("33 ⅓", 330, 40)] {
        let attributes: [NSAttributedString.Key: Any] = [
          .font: UIFont(name: "Georgia-Bold", size: CGFloat(size))
            ?? UIFont.boldSystemFont(ofSize: CGFloat(size)),
          .foregroundColor: UIColor(red: 0.21, green: 0.09, blue: 0.03, alpha: 1),
        ]
        let text = word as NSString
        text.draw(
          at: CGPoint(x: 256 - text.size(withAttributes: attributes).width / 2, y: CGFloat(y)),
          withAttributes: attributes)
      }
    }
  }()

  func makeUIView(context: Context) -> SCNView {
    let view = DeckSurface()
    view.backgroundColor = .clear
    view.isOpaque = false
    view.isUserInteractionEnabled = false
    view.antialiasingMode = .multisampling4X
    let scene = SCNScene()
    let root = scene.rootNode
    let parts = context.coordinator
    let camera = SCNNode()
    camera.camera = SCNCamera()
    camera.camera?.usesOrthographicProjection = true
    camera.camera?.orthographicScale = outside ? 2.4 : 3.72
    camera.position = outside ? SCNVector3(0, 8, 20) : SCNVector3(0, 20, 9)
    camera.look(at: SCNVector3(0, -0.14, 0))
    root.addChildNode(camera)
    let brass = UIColor(red: 0.76, green: 0.48, blue: 0.21, alpha: 1)
    let wood = UIColor(red: 0.37, green: 0.16, blue: 0.06, alpha: 1)
    let graphite = UIColor(white: 0.085, alpha: 1)
    @discardableResult
    func part(
      _ shape: SCNGeometry, _ color: Any, _ x: Float, _ y: Float, _ z: Float, _ parent: SCNNode,
      gloss: CGFloat = 0.22
    ) -> SCNNode {
      let node = SCNNode(geometry: shape)
      let material = SCNMaterial()
      material.lightingModel = .blinn
      material.diffuse.contents = color
      material.specular.contents = UIColor(white: gloss, alpha: 1)
      material.shininess = 0.55
      shape.materials = [material]
      node.position = SCNVector3(x, y, z)
      parent.addChildNode(node)
      return node
    }
    func box(_ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ edge: CGFloat) -> SCNBox {
      SCNBox(width: w, height: h, length: d, chamferRadius: edge)
    }
    func roundPart(_ r: CGFloat, _ h: CGFloat) -> SCNCylinder {
      let shape = SCNCylinder(radius: r, height: h)
      shape.radialSegmentCount = outside ? 48 : 112
      return shape
    }
    for x: Float in [-3.9, 3.9] {
      for z: Float in [-2.4, 2.4] { part(roundPart(0.39, 0.27), graphite, x, -0.78, z, root) }
    }
    part(box(9.74, 0.73, 6.49, 0.21), wood, 0, -0.37, 0, root)
    part(box(9.48, 0.048, 6.36, 0.02), brass, 0, -0.52, 0, root, gloss: 0.7)
    if let image = Self.walnut {
      part(SCNPlane(width: 10, height: 6.67), image, 0, 0.005, 0, root).eulerAngles.x = -.pi / 2
    }
    let x: Float = -1.16
    let z: Float = -0.11
    part(roundPart(3.02, 0.17), brass, x, 0.09, z, root, gloss: 0.78)
    part(roundPart(2.955, 0.09), graphite, x, 0.2, z, root)
    parts.disc.position = SCNVector3(x, 0.26, z)
    root.addChildNode(parts.disc)
    part(roundPart(2.88, 0.055), UIColor(white: 0.062, alpha: 1), 0, 0, 0, parts.disc, gloss: 0.025)
    if !outside {
      // One radial texture for all grooves, fixed reflections as the label turns.
      let grooves = SCNPlane(width: 5.76, height: 5.76)
      let mat = part(grooves, UIColor.black, x, 0.289, z, root, gloss: 0.015)
      mat.eulerAngles.x = -.pi / 2
      grooves.firstMaterial?.diffuse.contents = Self.grooves
    }
    part(SCNPlane(width: 1.94, height: 1.94), Self.label, 0, 0.038, 0, parts.disc).eulerAngles.x =
      -.pi / 2
    part(roundPart(0.096, 0.19), brass, x, 0.37, z, root, gloss: 0.95)
    part(roundPart(0.34, 0.24), brass, 3.74, 0.14, 2.42, root, gloss: 0.85)
    part(box(0.032, 0.018, 0.23, 0.008), graphite, 3.74, 0.267, 2.26, root)
    part(roundPart(0.52, 0.44), brass, 3.51, 0.23, -2.28, root, gloss: 0.75)
    parts.arm.position = SCNVector3(3.51, 0.55, -2.28)
    root.addChildNode(parts.arm)
    let arm = parts.arm
    part(roundPart(0.085, 5.02), brass, 0, 0, 1.91, arm, gloss: 0.9).eulerAngles.x = .pi / 2
    part(roundPart(0.23, 0.5), graphite, 0, 0, -0.46, arm).eulerAngles.x = .pi / 2
    part(roundPart(0.27, 0.24), brass, 0, 0, 0, arm, gloss: 0.9)
    part(box(0.43, 0.19, 0.62, 0.06), graphite, 0, -0.05, 4.24, arm)
    part(box(0.58, 0.05, 0.08, 0.02), brass, 0.31, 0.03, 4.11, arm)
    part(roundPart(0.033, 0.12), brass, 0, -0.2, 4.36, arm)
    let ambient = SCNNode()
    ambient.light = SCNLight()
    ambient.light?.type = .ambient
    ambient.light?.intensity = 520
    root.addChildNode(ambient)
    let key = parts.key
    key.light = SCNLight()
    key.light?.type = .directional
    key.light?.castsShadow = !outside
    key.light?.shadowRadius = 3
    key.light?.shadowColor = UIColor.black.withAlphaComponent(0.55)
    key.light?.orthographicScale = 7
    root.addChildNode(key)
    view.scene = scene
    view.pointOfView = camera
    return view
  }

  func updateUIView(_ view: SCNView, context: Context) {
    let parts = context.coordinator
    SCNTransaction.begin()
    SCNTransaction.disableActions = true
    parts.key.position = SCNVector3(Float(-3 + sun * 2), 8, -5)
    parts.key.look(at: SCNVector3Zero)
    parts.key.light?.color = UIColor(
      red: 1, green: 0.97 - 0.19 * warmth, blue: 0.9 - 0.31 * warmth, alpha: 1)
    parts.key.light?.intensity = 840 + 210 * warmth
    parts.disc.eulerAngles.y = -Float(seconds.truncatingRemainder(dividingBy: 1.8) * 2 * .pi / 1.8)
    SCNTransaction.commit()
    // Use the pivot-to-spindle triangle so the stylus actually follows the recorded band.
    let reach = 4.36
    let radius = 2.74 - 1.58 * progress
    let distance = hypot(4.67, 2.17)
    let cosine = (distance * distance + reach * reach - radius * radius) / (2 * distance * reach)
    let angle = atan2(4.67, 2.17) - acos(min(1, max(-1, cosine)))
    let changed = parts.lowered != nil && parts.lowered != lowered
    let now = CACurrentMediaTime()
    if changed { parts.trackingStarts = now + 0.55 }
    if changed || parts.lowered == nil || (lowered && !still && now >= parts.trackingStarts) {
      SCNTransaction.begin()
      SCNTransaction.animationDuration = changed && !still ? 0.55 : 0
      parts.arm.eulerAngles = SCNVector3(lowered ? 0 : -0.09, lowered ? -Float(angle) : -0.09, 0)
      parts.lowered = lowered
      SCNTransaction.commit()
    }
    view.setNeedsDisplay()
  }

  private static let grooves: UIImage = {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 1024), format: format).image {
      context in
      let c = context.cgContext
      c.translateBy(x: 512, y: 512)
      c.addEllipse(in: CGRect(x: -510, y: -510, width: 1020, height: 1020))
      c.clip()
      c.setFillColor(UIColor(white: 0.052, alpha: 1).cgColor)
      c.fill(CGRect(x: -512, y: -512, width: 1024, height: 1024))
      // Narrow window reflections across the black vinyl.
      for i in 0..<720 {
        let theta = Double(i) * .pi / 360
        let light = pow(abs(cos(theta - 0.82)), 32) * 0.19 + pow(abs(cos(theta + 0.68)), 14) * 0.08
        c.setFillColor(UIColor(white: 0.052 + light, alpha: 1).cgColor)
        c.move(to: .zero)
        c.addArc(
          center: .zero, radius: 512, startAngle: theta, endAngle: theta + 0.012, clockwise: false)
        c.fillPath()
      }
      c.translateBy(x: -512, y: -512)
      for i in 0..<92 {
        let r = CGFloat(496 - i * 3)
        c.setLineWidth(i % 14 == 0 ? 2.3 : 1.1)
        c.setStrokeColor(UIColor(white: i % 14 == 0 ? 0.36 : 0.27, alpha: 0.46).cgColor)
        c.strokeEllipse(in: CGRect(x: 512 - r, y: 512 - r, width: r * 2, height: r * 2))
      }
    }
  }()
}
