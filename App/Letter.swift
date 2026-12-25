import AVFoundation
import SwiftUI

/// Fixed fibres keep the sheet still when the keyboard changes its height.
struct Stationery: View {
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    LinearGradient(
      colors: [
        Color(red: 1, green: 0.965, blue: 0.874),
        Color(red: 0.954, green: 0.893, blue: 0.764),
        Color(red: 0.993, green: 0.942, blue: 0.835),
      ], startPoint: .topLeading, endPoint: .bottomTrailing
    )
    .overlay {
      Canvas { context, size in
        var seed: UInt64 = 349
        func sample() -> CGFloat {
          seed = seed &* 6_364_136_223_846_793_005 &+ 1
          return CGFloat(seed >> 48) / 65536
        }
        var fibres = Path()
        for _ in 0..<6500 {
          let x = sample() * 620
          let y = sample() * 900
          fibres.move(to: CGPoint(x: x, y: y))
          fibres.addLine(to: CGPoint(x: x + sample() * 4, y: y + sample() - 0.5))
        }
        context.stroke(fibres, with: .color(.brown.opacity(0.17)), lineWidth: 0.55)
      }.allowsHitTesting(false)
    }
    .overlay(Color.brown.opacity(scheme == .dark ? 0.19 : 0))
    .clipShape(RoundedRectangle(cornerRadius: 3)).printFinish(gloss: 0.015)
    .shadow(color: .black.opacity(0.32), radius: 14, y: 9)
  }
}

struct WordPage: View {
  let model: Companion
  let start: String
  let finish: () -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.dynamicTypeSize) private var type
  @State private var sound = false
  @State private var player: AVAudioPlayer?
  private func rustle() {
    guard sound, phase == .active,
      let url = Bundle.main.url(forResource: "Paper", withExtension: "wav")
    else { return }
    do {
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      player = try AVAudioPlayer(contentsOf: url)
      player?.play()
    } catch { player = nil }
  }
  @State private var text: String
  @State private var discard = false
  @State private var failed = false
  @State private var destination: Destination?
  @State private var folded = false
  @State private var tucked = false
  @FocusState private var focused: Bool
  private enum Destination { case table, drawer }
  private let ink = Color(red: 0.19, green: 0.115, blue: 0.064)
  init(model: Companion, start: String, finish: @escaping () -> Void) {
    self.model = model
    self.start = start
    self.finish = finish
    _text = State(initialValue: start)
  }
  private var blank: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
  private func save(_ target: Destination) {
    guard !blank, destination == nil else { return }
    do {
      try model.leave(text, onTable: target == .table)
      focused = false
      destination = target
    } catch { failed = true }
  }
  var body: some View {
    VStack(spacing: 12) {
      if destination == nil {
        HStack {
          Button("Cancel") { if text == start || blank { dismiss() } else { discard = true } }
          Spacer()
          Menu {
            Button("Save in drawer") { save(.drawer) }.disabled(blank)
            Toggle("Paper sound", isOn: $sound)
            Button("Let go", role: .destructive) { discard = true }
          } label: {
            Image(systemName: "ellipsis.circle").font(.title2).frame(width: 44, height: 44)
          }.accessibilityLabel("More options")
        }.foregroundStyle(.white).padding(.horizontal, 8)
        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Text(model.chair.name.isEmpty ? "Unsent words" : model.chair.name)
              .font(.system(.headline, design: .serif)).lineLimit(1)
            Spacer()
            if blank {
              Menu("Opening lines") {
                ForEach(
                  ["I miss you", "Something happened today", "I wish I could tell you"], id: \.self
                ) { line in
                  Button(line) {
                    text = line + " "
                    focused = true
                  }
                }
              }.font(.subheadline)
            }
          }.padding(.horizontal, 5)
          Rectangle().fill(ink.opacity(0.24)).frame(height: 1)
          TextEditor(text: $text)
            .font(.system(.title3, design: .serif)).lineSpacing(6)
            .environment(\.colorScheme, .light)
            .scrollContentBackground(.hidden).autocorrectionDisabled()
            .textInputAutocapitalization(.sentences)
            .accessibilityLabel("Unsent words").focused($focused).privacySensitive()
            .scrollDismissesKeyboard(.interactively)
            .frame(minHeight: 85)
            .overlay(alignment: .topLeading) {
              if text.isEmpty {
                Text("Leave some words…").font(.system(.title3, design: .serif))
                  .foregroundStyle(ink.opacity(0.68)).padding(.horizontal, 5).padding(.top, 8)
                  .allowsHitTesting(false).accessibilityHidden(true)
              }
            }
        }
        .foregroundStyle(ink).tint(ink).padding(20).background { Stationery() }

        if !type.isAccessibilitySize || !focused {
          Text("These words stay on this device. Nothing is sent.")
            .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.white).shadow(
              color: .black, radius: 2, y: 1)
        }
        Button {
          save(.table)
        } label: {
          Label("Save on table", systemImage: "envelope").font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(ink).background(Color(red: 1, green: 0.93, blue: 0.79), in: Capsule())
        }.disabled(blank).opacity(blank ? 0.57 : 1)
          .accessibilityHint("Fold the sheet and leave it on the table.")
      } else {
        GeometryReader { bounds in
          let h = min(bounds.size.height * 0.32, bounds.size.width * 0.57)
          ZStack {
            VStack(spacing: 0) {
              Stationery()
                .overlay(
                  LinearGradient(
                    colors: [.clear, .brown.opacity(0.16)], startPoint: .top, endPoint: .bottom)
                )
                .rotation3DEffect(
                  .degrees(folded ? -180 : 0), axis: (1, 0, 0), anchor: .bottom, perspective: 0.42
                )
                .zIndex(1)
              Stationery()
            }.frame(height: h * 2)
              .scaleEffect(tucked ? 0.22 : 1)
              .rotationEffect(.degrees(tucked ? -6 : 0))
              .offset(y: tucked ? bounds.size.height * 0.31 : -h * 0.23)
              .opacity(tucked ? 0 : 1)
            if destination == .drawer {
              VStack(spacing: 0) {
                Color.black.opacity(0.82).frame(height: tucked ? 2 : 34)
                Image("Walnut").resizable().scaledToFill().frame(height: 84).clipped()
                  .overlay {
                    Capsule().fill(
                      LinearGradient(
                        colors: [.yellow.opacity(0.65), .brown], startPoint: .top, endPoint: .bottom
                      )
                    )
                    .frame(width: 72, height: 10).shadow(radius: 3, y: 4)
                  }
              }.clipShape(RoundedRectangle(cornerRadius: 6)).shadow(radius: 12)
                .offset(y: bounds.size.height * 0.32)
            }
          }.frame(width: bounds.size.width, height: bounds.size.height)
        }.accessibilityHidden(true)
      }
    }
    .padding(.horizontal, 24).padding(.vertical, 12)
    .frame(maxHeight: 690)
    .frame(maxHeight: .infinity, alignment: .bottom)
    .background(Color.black.opacity(destination == nil ? 0.29 : 0.12).ignoresSafeArea())
    .presentationBackground(.clear)
    .presentationDragIndicator(.hidden)
    .interactiveDismissDisabled(destination != nil || (text != start && !blank))
    .onAppear { focused = true }
    .task(id: destination) {
      guard destination != nil else { return }
      if !reduced {
        do {
          try await Task.sleep(for: .milliseconds(220))
          rustle()
          withAnimation(.easeInOut(duration: 0.52)) { folded = true }
          try await Task.sleep(for: .milliseconds(560))
          withAnimation(.easeInOut(duration: 0.48)) { tucked = true }
          try await Task.sleep(for: .milliseconds(480))
        } catch { return }
      }
      finish()
    }
    .onChange(of: phase) { _, next in if next != .active { player?.stop() } }
    .onDisappear { player?.stop() }
    .alert("Discard these unsaved words?", isPresented: $discard) {
      Button("Discard", role: .destructive) { dismiss() }
      Button("Keep writing", role: .cancel) {}
    }
    .alert("Your words couldn’t be saved.", isPresented: $failed) {
      Button("Keep writing", role: .cancel) {}
    }
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
  }
}
