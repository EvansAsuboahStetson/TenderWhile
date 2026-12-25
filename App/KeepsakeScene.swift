import UIKit

extension Belonging {
  // Three float4s per item. IDs match keepsakeDistance in Relight.txt.
  private var geometryID: Float {
    guard case .keepsake(let kind) = source else { return 0 }
    switch kind {
    case .book: return 1
    case .tea: return 2
    case .glasses: return 3
    case .blanket: return 4
    case .card: return 5
    case .candle: return 6
    case .flower: return 7
    case .rosary: return 8
    }
  }

  static func sceneParameters(_ items: [Belonging]) -> [SIMD4<Float>] {
    let objects = items.filter(\.dimensional).sorted { $0.restingPoint.y < $1.restingPoint.y }
      .prefix(6)
    var data = [SIMD4<Float>(Float(objects.count), 0, 0, 0)]
    for item in objects {
      let p = item.restingPoint
      let kind = item.geometryID
      let angle = Float(item.angle) * .pi / 180
      let pitch: Float
      switch item.surface {
      case .rug: pitch = 0.39
      case .shelf, .wall: pitch = 0.17
      case .chair: pitch = 0.29
      default: pitch = 0.24
      }
      let pigment: SIMD3<Float>
      switch item.tint {
      case .clay: pigment = SIMD3(0.69, 0.29, 0.17)
      case .blue: pigment = SIMD3(0.24, 0.43, 0.61)
      case .sage: pigment = SIMD3(0.40, 0.56, 0.40)
      case .honey: pigment = SIMD3(0.88, 0.58, 0.19)
      }
      data.append(SIMD4(Float(p.x), Float(p.y), Float(item.displaySpan), kind))
      data.append(SIMD4(pigment, pitch))
      data.append(
        SIMD4(cos(angle), sin(angle), item.surface == .chair ? 1 : 0, item.surface == nil ? 0 : 1))
    }
    return data
  }
}
