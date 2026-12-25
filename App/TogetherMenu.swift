import SwiftUI

struct TogetherMenu: View {
  let selected: Together?
  let choose: (Together) -> Void

  var body: some View {
    Menu {
      ForEach(Together.allCases, id: \.self) { scene in
        Button {
          choose(scene)
        } label: {
          Label(scene.rawValue, systemImage: selected == scene ? "checkmark" : scene.sky.icon)
          Text(scene.sky.title)
        }
      }
    } label: {
      Label(selected == nil ? "Quiet mode" : "Change scene", systemImage: "moon.stars")
        .multilineTextAlignment(.center).frame(minHeight: 44)
    }
    .accessibilityValue(selected?.rawValue ?? "")
  }
}

struct QuietRest: View {
  let scene: Together
  let titleVisible: Bool
  let still: Bool
  let reveal: () -> Void

  var body: some View {
    Button(action: reveal) {
      ZStack(alignment: .bottom) {
        Color.clear
        VStack(spacing: 9) {
          Image(systemName: scene.sky.icon).font(.title2)
          Text(scene.rawValue).font(.system(.title, design: .serif))
          Text("Tap anywhere for choices").font(.subheadline)
        }
        .multilineTextAlignment(.center).foregroundStyle(.white)
        .padding(.horizontal, 24).padding(.bottom, 76)
        .frame(maxWidth: .infinity)
        .background(
          LinearGradient(
            colors: [.clear, .black.opacity(0.68)], startPoint: .top, endPoint: .bottom
          ).padding(.top, -80)
        )
        .shadow(color: .black, radius: 4)
        .opacity(titleVisible ? 1 : 0)
        .animation(still ? nil : .easeInOut(duration: 1.05), value: titleVisible)
      }.contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityLabel("Show choices")
      .accessibilityIdentifier(titleVisible ? "sceneIntroduction" : "restingScene")
  }
}

struct QuietChoice: View {
  let scene: Together?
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
      if let scene {
        Label(scene.rawValue, systemImage: scene.sky.icon)
          .font(.subheadline.weight(.medium)).padding(.bottom, 6)
          .accessibilityAddTraits(.isHeader)
      }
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
