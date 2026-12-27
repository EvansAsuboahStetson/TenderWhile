import SwiftUI

struct OutdoorSeat: View {
  @Binding var visit: Visit
  let photo: Data?
  let motion: SeatMotion?
  let audio: WeatherAudio
  let active, reduced, writingAvailable: Bool
  let write, inside, songs: () -> Void
  let player: OurSongs
  let mail: Envelopes
  let envelopeName: String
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
              scene: nil, writingAvailable: writingAvailable, stay: { choices = false },
              write: write,
              go: { visit.send(.back) }
            )
            .frame(maxHeight: 182)
          } else {
            toolbar
            Button("Go inside", action: inside).guideSpot(.inside).font(
              .system(.title3, design: .serif)
            )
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
      .onChange(of: player.issue) { _, issue in if issue != nil { songs() } }
      .onChange(of: spoken) { _, enabled in if enabled { visible = true } }
      .onChange(of: mode) { _, next in if next != .playing { visible = true } }
      .task(id: autoHide) {
        guard autoHide else { return }
        do { try await Task.sleep(for: .seconds(5)) } catch { return }
        visible = false
      }
  }

  private var toolbar: some View {
    HStack(spacing: 10) {
      Button(action: songs) {
        ViewThatFits(in: .horizontal) {
          Label("Our Songs", systemImage: player.playing ? "waveform" : "music.note")
            .font(.subheadline.weight(.medium)).fixedSize().padding(.horizontal, 10)
          Image(systemName: player.playing ? "waveform" : "music.note")
        }.frame(minWidth: 46, minHeight: 46).contentShape(Rectangle())
      }.accessibilityLabel("Our Songs").guideSpot(.music)
      Button {
        visit.send(.toggleEnvironmentSound)
      } label: {
        Image(systemName: visit.environmentAudio ? "speaker.wave.2" : "speaker.slash").frame(
          width: 46, height: 46
        ).contentShape(Rectangle())
      }.accessibilityLabel(visit.environmentAudio ? "Mute outdoor sound" : "Play outdoor sound")
        .guideSpot(.sound)
      if !reduced {
        Button {
          visit.send(.toggleMotion)
        } label: {
          Image(systemName: visit.motionPaused ? "play.fill" : "pause.fill").frame(
            width: 46, height: 46
          ).contentShape(Rectangle())
        }.accessibilityLabel(visit.motionPaused ? "Resume motion" : "Pause motion").guideSpot(
          .pause)
      }
      Button {
        choices = true
      } label: {
        Image(systemName: "ellipsis").frame(width: 46, height: 46).contentShape(Rectangle())
      }
      .accessibilityLabel("Show choices").guideSpot(.choices)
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
      let candleX: CGFloat = 0.844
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
        EnvelopeButton(outside: mode == .playing && !reduced, name: envelopeName, mail: mail)
          .position(x: w * 0.537, y: level + w * 0.012)
        if let portrait {
          frame(portrait, w * 0.88).position(x: w * 0.707, y: level - w * 0.133)
        }
        Button {
          visit.send(.toggleCandle)
        } label: {
          OutdoorCandle(lit: visit.candle, moving: mode == .playing)
            .frame(width: w * 0.089, height: w * 0.112)
            .frame(minWidth: 48, minHeight: 48).contentShape(Rectangle())
        }
        .accessibilityLabel(visit.candle ? "Put out candle" : "Light candle").guideSpot(.candle)
        .position(x: w * candleX, y: level - w * 0.091)
        Button {
          if !reduced && !visit.motionPaused {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
          }
          player.toggle(still: mode != .playing)
        } label: {
          OutdoorPlayer(player: player, still: mode != .playing, lit: visit.candle, world: world)
            .frame(width: w * 0.268, height: max(44, w * 0.121)).contentShape(Rectangle())
        }
        .accessibilityLabel(player.playing ? "Pause record" : "Play record").guideSpot(.record)
        .accessibilityHint("Choose a different record in Our Songs.")
        .position(x: w * 0.744, y: level + w * 0.012)
      }.frame(width: w, height: h)
        .position(x: x, y: y)
    }.clipped()
  }

  private func frame(_ image: UIImage, _ w: CGFloat) -> some View {
    Image(uiImage: image).resizable().scaledToFit()
      .frame(width: w * 0.119, height: w * 0.155)
      .background(Color(white: 0.13)).printFinish(
        gloss: visit.candle ? 0.21 : 0.12, warmth: visit.candle ? 1 : 0
      ).padding(w * 0.006).background(Color(white: 0.9))
      .padding(w * 0.011).background(
        LinearGradient(
          colors: [Color.brown, Color(red: 0.23, green: 0.09, blue: 0.04)], startPoint: .topLeading,
          endPoint: .bottomTrailing)
      )
      .overlay(Rectangle().stroke(.white.opacity(0.29), lineWidth: 1))
      .background(Color(red: 0.21, green: 0.09, blue: 0.04).offset(x: 3, y: 1))
      .overlay(alignment: .trailing) {
        Rectangle().fill(.orange.opacity(visit.candle ? 0.68 : 0.12)).frame(width: 1.5)
      }
      .rotation3DEffect(.degrees(-17), axis: (x: 0, y: 1, z: 0))
      .rotationEffect(.degrees(5)).shadow(color: .black.opacity(0.75), radius: 4, x: 3, y: 4)
      .accessibilityLabel("Their photograph")
  }
}

private struct OutdoorPlayer: View {
  let player: OurSongs
  let still, lit: Bool
  let world: Habitat

  var body: some View {
    GeometryReader { geo in
      let width = geo.size.width
      let depth = width * 0.112
      ZStack {
        Ellipse().fill(.black.opacity(0.55)).frame(width: width * 1.09, height: width * 0.31)
          .blur(radius: width * 0.04).offset(y: depth * 0.66)
        Turntable(player: player, still: still, outside: true, warmth: lit ? 1 : 0.12)
          .frame(width: width, height: width / 2.22)
          .overlay(alignment: .topTrailing) {
            if lit {
              Ellipse().fill(.orange.opacity(0.23)).frame(width: width * 0.4, height: depth * 1.5)
                .blur(radius: width * 0.065).offset(y: depth * 0.78).blendMode(.screen)
            }
          }
      }.frame(width: width, height: geo.size.height)
        .rotationEffect(.degrees(-3))
        .brightness(world == .city ? (lit ? -0.06 : -0.18) : world == .forest ? -0.07 : 0)
        .shadow(color: .black.opacity(0.48), radius: 2, x: -2, y: 3)
    }
  }
}

struct OutdoorCandle: View {
  let lit, moving: Bool
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 24, paused: !moving || !lit)) { tick in
      let time = moving ? tick.date.timeIntervalSinceReferenceDate : 0
      let flutter = sin(time * 8) * 0.05 + cos(time * 13) * 0.04
      GeometryReader { g in
        let w = g.size.width
        let h = g.size.height
        ZStack(alignment: .bottom) {
          Ellipse().fill(.black.opacity(0.5)).frame(width: w, height: h * 0.18).blur(
            radius: w * 0.07
          ).offset(y: h * 0.06)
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
              colors: [
                Color(red: 0.48, green: 0.25, blue: 0.12),
                lit ? Color(red: 1, green: 0.73, blue: 0.37) : .brown,
                lit ? Color(red: 1, green: 0.89, blue: 0.63) : Color(white: 0.86),
                Color(red: 0.61, green: 0.36, blue: 0.18),
              ], startPoint: .leading,
              endPoint: .trailing)
          ).padding(.horizontal, w * 0.08).frame(height: h * 0.4).offset(y: -h * 0.08)
          Ellipse().stroke(.white.opacity(0.48), lineWidth: 1).frame(
            width: w * 0.92, height: h * 0.13)
          Capsule().fill(.white.opacity(0.54)).frame(width: w * 0.045, height: h * 0.57).offset(
            x: -w * 0.38, y: -h * 0.14)
          Ellipse().fill(lit ? Color(red: 1, green: 0.86, blue: 0.58) : Color(white: 0.85)).frame(
            width: w * 0.84,
            height: h * 0.13
          ).offset(y: -h * 0.405)
          Ellipse().stroke(.white.opacity(0.8)).frame(height: h * 0.15).offset(y: -h * 0.73)
          Rectangle().fill(.black).frame(width: 1.5, height: h * 0.12).offset(y: -h * 0.45)
          if lit {
            CandleFlame().fill(
              LinearGradient(
                colors: [.orange, .white, .white, .orange], startPoint: .top, endPoint: .bottom)
            ).frame(width: w * 0.17, height: h * (0.27 + flutter)).shadow(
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

private struct CandleFlame: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    let w = rect.width
    let h = rect.height
    path.move(to: CGPoint(x: w * 0.55, y: 0))
    path.addCurve(
      to: CGPoint(x: w * 0.5, y: h), control1: CGPoint(x: w * 0.4, y: h * 0.34),
      control2: CGPoint(x: -w * 0.55, y: h * 0.88))
    path.addCurve(
      to: CGPoint(x: w * 0.55, y: 0), control1: CGPoint(x: w * 1.36, y: h * 0.97),
      control2: CGPoint(x: w * 0.91, y: h * 0.46))
    return path
  }
}
