import SwiftUI

struct OutdoorSeat: View {
  @Binding var visit: Visit
  let photo: Data?
  let motion: SeatMotion?
  let audio: WeatherAudio
  let active, reduced, writingAvailable: Bool
  let write, inside, songs: () -> Void
  let playing: Bool
  @Environment(\.accessibilityVoiceOverEnabled) private var spoken
  @State private var visible = true
  @State private var choices = false
  @State private var portrait: UIImage?
  private var world: Habitat { visit.preferences.environment }
  private var mode: Ambience { visit.ambience(active: active, reduced: reduced) }
  private var autoHide: Bool { active && !spoken && mode == .playing && !choices && visible }

  var body: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      vista.ignoresSafeArea()
      if visible {
        VStack {
          HStack {
            Button("Help") { visit.send(.help) }.frame(minWidth: 48, minHeight: 48)
            Spacer()
            Button("Leave") { visit.send(.leave) }.frame(minWidth: 48, minHeight: 48)
          }.padding(.horizontal, 24)
          Spacer()
          if choices {
            QuietChoice(
              writingAvailable: writingAvailable, stay: { choices = false }, write: write,
              go: { visit.send(.back) }
            )
            .frame(maxHeight: 182)
          } else {
            toolbar
            Button("Go inside", action: inside).font(.system(.title3, design: .serif))
              .padding(.horizontal, 34).frame(minHeight: 48).contentShape(Capsule()).overlay(
                Capsule().stroke(.white.opacity(0.7)))
          }
        }
        .padding(.bottom, 14).foregroundStyle(.white).shadow(color: .black, radius: 3)
        .background(
          LinearGradient(
            stops: [
              .init(color: .black.opacity(0.68), location: 0), .init(color: .clear, location: 0.19),
              .init(color: .clear, location: 0.72), .init(color: .black.opacity(0.8), location: 1),
            ], startPoint: .top, endPoint: .bottom
          ).ignoresSafeArea().allowsHitTesting(false)
        )
        .transition(.opacity)
      }
    }.buttonStyle(.plain)
      .statusBarHidden(!visible)
      .accessibilityAction(.escape) { visit.send(.back) }
      .animation(reduced ? nil : .easeInOut(duration: 0.46), value: visible)
      .onAppear {
        portrait = photo.flatMap { UIImage(data: $0) }
      }
      .onChange(of: spoken) { _, enabled in if enabled { visible = true } }
      .onChange(of: mode) { _, next in if next != .playing { visible = true } }
      .task(id: autoHide) {
        guard autoHide else { return }
        do { try await Task.sleep(for: .seconds(5)) } catch { return }
        visible = false
      }
  }

  private var toolbar: some View {
    HStack(spacing: 16) {
      Button(action: songs) {
        Image(systemName: playing ? "waveform" : "music.note").frame(width: 46, height: 46)
          .contentShape(Rectangle())
      }.accessibilityLabel("Our Songs")
      Button {
        visit.send(.toggleEnvironmentSound)
      } label: {
        Image(systemName: visit.environmentAudio ? "speaker.wave.2" : "speaker.slash").frame(
          width: 46, height: 46
        ).contentShape(Rectangle())
      }.accessibilityLabel(visit.environmentAudio ? "Mute outdoor sound" : "Play outdoor sound")
      if !reduced {
        Button {
          visit.send(.toggleMotion)
        } label: {
          Image(systemName: visit.motionPaused ? "play.fill" : "pause.fill").frame(
            width: 46, height: 46
          ).contentShape(Rectangle())
        }.accessibilityLabel(visit.motionPaused ? "Resume motion" : "Pause motion")
      }
      Button {
        choices = true
      } label: {
        Image(systemName: "ellipsis").frame(width: 46, height: 46).contentShape(Rectangle())
      }
      .accessibilityLabel("Show choices")
    }
  }

  private var vista: some View {
    GeometryReader { geo in
      let w = max(geo.size.width * 1.09, geo.size.height * 0.54)
      let h = max(geo.size.height * 1.055, w * 1.72)
      let gaze = motion?.gaze ?? Gaze()
      let x = geo.size.width / 2 - (w - geo.size.width) * 0.43 * tanh(gaze.yaw * 1.4)
      let y = geo.size.height / 2 + (h - geo.size.height) * 0.43 * tanh(gaze.pitch * 8)
      let level = h * (world == .lake ? 0.686 : world == .city ? 0.699 : 0.694)
      let candleX: CGFloat = portrait == nil ? 0.758 : 0.692
      ZStack(alignment: .topLeading) {
        Image(world.outdoorAsset).resizable().accessibilityHidden(true)
        OutdoorLandscape(
          world: world, mode: mode, motion: motion, audio: audio,
          candle: visit.candle ? Float(candleX) : nil
        )
        .allowsHitTesting(false).accessibilityHidden(true)
        Button {
          if spoken || reduced {
            choices.toggle()
            visible = true
          } else {
            choices = false
            visible.toggle()
          }
        } label: {
          Color.clear.contentShape(Rectangle())
        }
        .accessibilityLabel("Outdoor view").accessibilityHint("Show or hide controls")
        if let portrait {
          frame(portrait, w).position(x: w * 0.829, y: level - w * 0.098)
        }
        Button {
          visit.send(.toggleCandle)
        } label: {
          OutdoorCandle(lit: visit.candle, moving: mode == .playing)
            .frame(width: w * 0.089, height: w * 0.112)
            .frame(minWidth: 48, minHeight: 48).contentShape(Rectangle())
        }
        .accessibilityLabel(visit.candle ? "Put out candle" : "Light candle")
        .position(x: w * candleX, y: level - w * 0.041)
      }.frame(width: w, height: h)
        .position(x: x, y: y)
    }.clipped()
  }

  private func frame(_ image: UIImage, _ w: CGFloat) -> some View {
    Image(uiImage: image).resizable().scaledToFit()
      .frame(width: w * 0.119, height: w * 0.155)
      .background(Color(white: 0.13)).padding(w * 0.006).background(Color(white: 0.9))
      .padding(w * 0.011).background(
        LinearGradient(
          colors: [Color.brown, Color(red: 0.23, green: 0.09, blue: 0.04)], startPoint: .topLeading,
          endPoint: .bottomTrailing)
      )
      .overlay(Rectangle().stroke(.white.opacity(0.29), lineWidth: 1))
      .rotation3DEffect(.degrees(-17), axis: (x: 0, y: 1, z: 0))
      .rotationEffect(.degrees(5)).shadow(color: .black.opacity(0.75), radius: 4, x: 3, y: 4)
      .accessibilityLabel("Their photograph")
  }
}

private struct OutdoorCandle: View {
  let lit, moving: Bool
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 24, paused: !moving || !lit)) { tick in
      let time = moving ? tick.date.timeIntervalSinceReferenceDate : 0
      let flutter = sin(time * 8) * 0.05 + cos(time * 13) * 0.04
      GeometryReader { g in
        let w = g.size.width
        let h = g.size.height
        ZStack(alignment: .bottom) {
          if lit {
            Circle().fill(.orange.opacity(0.45)).blur(radius: w * 0.46).offset(y: -h * 0.23)
          }
          RoundedRectangle(cornerRadius: w * 0.14).fill(
            LinearGradient(
              colors: [
                .white.opacity(0.44), .black.opacity(0.17), .white.opacity(0.1),
                .white.opacity(0.55),
              ], startPoint: .leading, endPoint: .trailing)
          )
          .frame(height: h * 0.82).overlay(
            RoundedRectangle(cornerRadius: w * 0.14).stroke(.white.opacity(0.55)))
          RoundedRectangle(cornerRadius: w * 0.11).fill(
            LinearGradient(
              colors: [lit ? .yellow : .white, lit ? .orange : .brown], startPoint: .top,
              endPoint: .bottom)
          ).padding(.horizontal, w * 0.08).frame(height: h * 0.4).offset(y: -h * 0.08)
          Ellipse().stroke(.white.opacity(0.8)).frame(height: h * 0.15).offset(y: -h * 0.73)
          Rectangle().fill(.black).frame(width: 1.5, height: h * 0.12).offset(y: -h * 0.45)
          if lit {
            Ellipse().fill(.white).frame(width: w * 0.14, height: h * (0.27 + flutter)).shadow(
              color: .yellow, radius: 3
            ).shadow(color: .orange, radius: 6).rotationEffect(
              .degrees(flutter * 85), anchor: .bottom
            ).offset(y: -h * 0.51)
          }
        }.frame(width: w, height: h, alignment: .bottom).shadow(
          color: .black.opacity(0.43), radius: 3, y: 3)
      }
    }
  }
}
