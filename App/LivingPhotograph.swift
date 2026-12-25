import AVFoundation
import SwiftUI

@Observable @MainActor final class PrintFeedback {
  enum Touch { case lift, turn, land }
  var audible = false
  private var player: AVAudioPlayer?
  func silence() {
    player?.stop()
    audible = false
  }
  func touch(_ kind: Touch, still: Bool) {
    guard !still, UIApplication.shared.applicationState == .active else { return }
    UIImpactFeedbackGenerator(style: kind == .turn ? .light : .soft)
      .impactOccurred(intensity: kind == .land ? 0.55 : 0.32)
    guard audible, let url = Bundle.main.url(forResource: "Paper", withExtension: "wav") else {
      return
    }
    do {
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      if player == nil { player = try AVAudioPlayer(contentsOf: url) }
      guard let player else { return }
      player.stop()
      player.enableRate = true
      player.rate = kind == .turn ? 1.45 : 1.15
      player.currentTime = kind == .turn ? 0 : 0.50
      player.volume = kind == .land ? 0.29 : 0.43
      player.play()
    } catch { player = nil }
  }
}

// Cull the rear face at the silhouette, even when the turn reverses mid-gesture.
private nonisolated struct PaperFace: AnimatableModifier {
  var angle: Double
  var animatableData: Double {
    get { angle }
    set { angle = newValue }
  }
  func body(content: Content) -> some View {
    let glint = sin(angle * .pi / 180)
    content.overlay {
      LinearGradient(
        colors: [
          .white.opacity(max(0, glint) * 0.52), .clear,
          .black.opacity(abs(glint) * 0.34),
        ], startPoint: .leading, endPoint: .trailing
      )
      .allowsHitTesting(false)
    }
    .opacity(abs(angle) < 90 ? 1 : 0)
    .rotation3DEffect(.degrees(angle), axis: (0, 1, 0), perspective: 0.48)
  }
}

struct LivingPhotograph: View {
  let model: Companion
  let sheet: MemorySheet
  let index: Int
  let image: UIImage
  let light: Illumination
  let still: Bool
  @Bindable var feedback: PrintFeedback
  @Binding var writing: Bool
  let close: () -> Void
  var store: (() -> Void)?
  @Environment(\.scenePhase) private var phase
  @State private var reverse = false
  @State private var draft = ""
  @State private var failed = false
  @State private var discard = false
  @State private var removing = false
  @FocusState private var focused: Bool
  private var saved: String {
    model.chair.sheets.first(where: { $0.id == sheet.id })?.back(index) ?? ""
  }
  private var ink: Color { Color(red: 0.20, green: 0.12, blue: 0.07) }

  private func save(_ value: String) {
    do {
      try model.inscribe(value, sheet: sheet.id, index: index)
      focused = false
      writing = false
    } catch { failed = true }
  }
  private func cancel() {
    if draft == saved { writing = false } else { discard = true }
  }
  private func turn() {
    feedback.touch(.turn, still: still)
    withAnimation(still ? nil : .timingCurve(0.36, 0.08, 0.16, 1, duration: 0.82)) {
      reverse.toggle()
    }
  }

  private var lightFall: some View {
    LinearGradient(
      colors: [
        Color.indigo.opacity(0.06 + 0.15 * light.blue + 0.12 * light.weights.w),
        .clear, Color.orange.opacity(0.06 + 0.18 * light.lamp + 0.09 * light.gold),
      ], startPoint: .topLeading, endPoint: .bottomTrailing
    ).allowsHitTesting(false)
  }

  private func printView(_ size: CGSize) -> some View {
    let scale = min(
      (size.width - 86) / image.size.width, max(1, size.height - 48) / image.size.height)
    let width = image.size.width * scale + 20
    let height = image.size.height * scale + 24
    return ZStack {
      Button(action: close) {
        Image(uiImage: image).resizable().scaledToFit()
          .frame(width: width - 20, height: height - 24)
          .frame(width: width, height: height)
          .background { Stationery().environment(\.colorScheme, .light) }
          .overlay { lightFall }.printFinish(gloss: 0.1 + 0.04 * light.gold, warmth: light.lamp)
      }
      .accessibilityLabel("Return print \(index+1) to the sheet")
      .modifier(PaperFace(angle: reverse ? -180 : 0))
      .allowsHitTesting(!reverse).accessibilityHidden(reverse)
      ScrollView {
        Text(saved.isEmpty ? " " : saved)
          .font(.custom("Noteworthy-Light", size: 23, relativeTo: .body))
          .lineSpacing(4).foregroundStyle(ink)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(22)
      }
      .frame(
        width: max(width, min(size.width - 36, 270)), height: max(height, min(size.height, 180))
      )
      .background { Stationery().environment(\.colorScheme, .light) }
      .overlay { lightFall }
      .printFinish(gloss: 0.015, warmth: light.lamp).modifier(PaperFace(angle: reverse ? 0 : 180))
      .accessibilityHidden(!reverse).allowsHitTesting(reverse)
    }
    .buttonStyle(.plain)
    .rotationEffect(.degrees(still ? 0 : reverse ? 2 : -3))
    .shadow(color: .black.opacity(0.46), radius: 22, x: -5, y: 16)
    .position(x: size.width / 2, y: size.height / 2)
  }

  private var editor: some View {
    VStack {
      HStack {
        Button("Cancel", action: cancel)
        Spacer()
        Text("\(draft.count)/500").font(.caption)
        Spacer()
        Button("Save") { save(draft) }
          .disabled(
            draft.count > 500 || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }.frame(minHeight: 48)
      TextEditor(text: $draft)
        .font(.custom("Noteworthy-Light", size: 23, relativeTo: .body))
        .scrollContentBackground(.hidden).foregroundStyle(ink)
        .focused($focused).padding(16)
        .background { Stationery() }.environment(\.colorScheme, .light)
        .accessibilityLabel("Words on this photograph")
        .onAppear { focused = true }
      if !saved.isEmpty {
        Button("Remove writing", role: .destructive) { removing = true }.frame(minHeight: 44)
      }
    }.padding()
  }

  var body: some View {
    ZStack {
      Color.black.opacity(writing ? 0.62 : 0.34).ignoresSafeArea().accessibilityHidden(true)
      if writing {
        editor
      } else {
        VStack(spacing: 8) {
          HStack {
            Button("Back", action: close).frame(minHeight: 44)
            Spacer()
            if !still {
              Button {
                if feedback.audible { feedback.silence() } else { feedback.audible = true }
              } label: {
                Image(systemName: feedback.audible ? "speaker.wave.2" : "speaker.slash")
                  .frame(width: 44, height: 44)
              }.accessibilityLabel(feedback.audible ? "Mute paper sound" : "Enable paper sound")
            }
          }.padding(.horizontal, 22)
          GeometryReader { proxy in printView(proxy.size) }
          VStack(spacing: 4) {
            Button(reverse ? "Turn back" : "Turn over", action: turn)
              .padding(.horizontal, 34).frame(minHeight: 48)
              .background(.black.opacity(0.3), in: Capsule()).overlay(Capsule().stroke())
            if reverse {
              Button(saved.isEmpty ? "Write on the back" : "Edit writing") {
                draft = saved
                writing = true
              }.frame(minHeight: 48)
            } else if let store {
              Button(sheet.prints.count == 1 ? "Put away" : "Put collage away") {
                feedback.touch(.land, still: still)
                store()
              }.frame(minHeight: 48)
            } else {
              Button("Return to drawer", action: close).frame(minHeight: 48)
            }
          }.padding(.bottom, 12)
        }
      }
    }
    .foregroundStyle(.white).tint(.white).privacySensitive()
    .accessibilityAction(.escape) { if writing { cancel() } else { close() } }
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
    .alert("Couldn’t save the writing. Try again.", isPresented: $failed) {
      Button("Back", role: .cancel) {}
    }
    .alert("Discard your changes?", isPresented: $discard) {
      Button("Keep editing", role: .cancel) {}
      Button("Discard", role: .destructive) { writing = false }
    }
    .alert("Remove the writing from this print?", isPresented: $removing) {
      Button("Cancel", role: .cancel) {}
      Button("Remove", role: .destructive) { save("") }
    }
  }
}

// Convert the incoming print from the seated camera to the drawer's coordinate space.
// The rails are fully extended before the paper reaches the opening.
nonisolated struct ReturningPrint: View, Animatable {
  let photo: UIImage
  let start: CGPoint
  let end: CGPoint
  let screen: CGSize
  let face: CGFloat
  var progress: Double
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }
  @MainActor var body: some View {
    let p = min(1, max(0, progress / 0.88))
    let t = p * p * (3 - 2 * p)
    let arc = sin(t * .pi)
    let fit = min((screen.width - 86) / photo.size.width, (screen.height - 190) / photo.size.height)
    let w = (photo.size.width * fit + 20) * (1 - t) + face * 0.76 * t
    let h = (photo.size.height * fit + 24) * (1 - t) + face * 0.38 * t
    Image(uiImage: photo).resizable().scaledToFit()
      .padding(10 - 8 * t).frame(width: max(1, w), height: max(1, h))
      .background(Color(red: 1, green: 0.94, blue: 0.82))
      .printFinish(gloss: 0.1 * (1 - t)).rotationEffect(.degrees(-3 * (1 - t) + 6 * arc))
      .shadow(color: .black.opacity(0.48), radius: 18 - 16 * t, y: 10 - 8 * t)
      .position(
        x: start.x + (end.x - start.x) * t,
        y: start.y + (end.y - start.y) * t - 38 * arc
      )
      .opacity(min(1, (1 - p) * 14))
      .privacySensitive()
  }
}
