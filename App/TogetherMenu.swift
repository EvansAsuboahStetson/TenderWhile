import SwiftUI

struct TogetherMenu: View {
  let chair: Chair
  let selected: Together?
  let outside: () -> Void
  let choose: (Together) -> Void

  var body: some View {
    if selected == nil {
      Menu {
        Button("Sit outside", systemImage: "sun.horizon", action: outside)
        Button("Go inside", systemImage: "door.left.hand.open") { choose(.beside) }
      } label: {
        invitation
      }
    } else {
      Menu {
        Button("Sit outside", systemImage: "sun.horizon", action: outside)
        Divider()
        ForEach(Together.allCases, id: \.self) { scene in
          Button {
            choose(scene)
          } label: {
            Label(scene.rawValue, systemImage: selected == scene ? "checkmark" : scene.sky.icon)
            Text(scene.sky.title)
          }
        }
      } label: {
        invitation
      }
      .accessibilityValue(selected?.rawValue ?? "")
    }
  }
  private var invitation: some View {
    Label(chair.invitation, systemImage: "chair.lounge")
      .multilineTextAlignment(.center).frame(minHeight: 44)
  }
}

struct QuietChoice: View {
  let writingAvailable: Bool
  let stay, write, go: () -> Void

  var body: some View {
    ViewThatFits(in: .vertical) {
      lines
      ScrollView { lines }
    }
    .padding(.horizontal, 16)
    .padding(.bottom, 6)
    .background {
      LinearGradient(
        colors: [.clear, .black.opacity(0.52), .black.opacity(0.52), .clear],
        startPoint: .top, endPoint: .bottom
      )
      .padding(.vertical, -52).allowsHitTesting(false)
    }
  }

  private var lines: some View {
    VStack(spacing: 1) {
      line("Stay a little longer", stay)
      line("Leave some words", write).disabled(!writingAvailable)
      line("I’m ready to go", go)
    }
    .fixedSize(horizontal: false, vertical: true)
    .font(.system(.title3, design: .serif))
    .foregroundStyle(Color(red: 1, green: 0.95, blue: 0.86))
    .shadow(color: .black.opacity(0.8), radius: 3, y: 1)
    .buttonStyle(.plain)
  }

  private func line(_ title: String, _ action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Text(title).multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
    }
  }
}
