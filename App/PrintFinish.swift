import SwiftUI

extension View {
  // Keep annotations and controls outside the reflective layer.
  func printFinish(gloss: Double = 0.11, warmth: Double = 0.35) -> some View {
    self.overlay {
      LinearGradient(
        stops: [
          .init(color: .white.opacity(gloss * 0.3), location: 0),
          .init(color: .white.opacity(gloss), location: 0.24),
          .init(color: .clear, location: 0.265),
          .init(color: .clear, location: 0.30),
          .init(color: .white.opacity(gloss * 0.55), location: 0.315),
          .init(color: .clear, location: 0.44),
          .init(color: .orange.opacity(0.06 * warmth), location: 1),
        ], startPoint: .topLeading, endPoint: .bottomTrailing
      ).allowsHitTesting(false)
    }
    .overlay(
      Rectangle().strokeBorder(
        LinearGradient(
          colors: [.white.opacity(0.56), .black.opacity(0.19)], startPoint: .topLeading,
          endPoint: .bottomTrailing), lineWidth: 0.8
      ).allowsHitTesting(false)
    )
    .background(Color(red: 0.58, green: 0.43, blue: 0.29).offset(x: 0.5, y: 1.6))
    .shadow(color: .black.opacity(0.24), radius: 1.6, x: 0.6, y: 2)
  }
}
