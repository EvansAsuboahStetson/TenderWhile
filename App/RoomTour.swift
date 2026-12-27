import AVKit
import SwiftUI

struct RoomTour: View {
  var family = false
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var player: AVPlayer?
  @State private var playing = false
  @State private var finished = false

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Menu("Chapters") {
          if family {
            chapter("Create a room", 0)
            chapter("Find and add memories", 16)
            chapter("Invite and join", 52)
          } else {
            chapter("Finding your way", 0)
            chapter("By the window", 12)
            chapter("Their Things", 24)
            chapter("Letters and memories", 48)
            chapter("Outside", 68)
          }
        }
        Spacer()
        Button("Done") { dismiss() }.accessibilityIdentifier("tour.done")
      }.frame(minHeight: 44).padding(.horizontal)
      if let player {
        TourScreen(player: player)
          .accessibilityLabel(
            "A little tour with written captions. Text instructions are also in Help."
          )
          .onReceive(
            NotificationCenter.default.publisher(
              for: AVPlayerItem.didPlayToEndTimeNotification, object: player.currentItem)
          ) { _ in
            finished = true
            playing = false
          }
        Button {
          if finished {
            jump(0)
          } else if playing {
            pause()
          } else {
            player.play()
            playing = true
          }
        } label: {
          Label(
            finished ? "Replay" : playing ? "Pause" : "Play",
            systemImage: finished ? "arrow.counterclockwise" : playing ? "pause.fill" : "play.fill"
          ).frame(minWidth: 100, minHeight: 44)
        }
      } else {
        ContentUnavailableView(
          "Tour unavailable", systemImage: "film",
          description: Text("Choose Done to read the guide instead."))
      }
    }
    .background(Color.black.ignoresSafeArea()).preferredColorScheme(.dark).tint(.white)
    .onAppear {
      guard
        let url = Bundle.main.url(
          forResource: family ? "FamilyTour" : "RoomTour", withExtension: "mp4")
      else { return }
      player = AVPlayer(url: url)
      player?.isMuted = true
      jump(0)
    }
    .onDisappear {
      pause()
      player = nil
    }
    .onChange(of: phase) { _, next in if next != .active { pause() } }
    .accessibilityAction(.escape) { dismiss() }
  }

  private func chapter(_ title: String, _ seconds: Int) -> some View {
    Button(title) { jump(seconds) }
  }

  private func jump(_ seconds: Int) {
    guard let player else { return }
    finished = false
    player.seek(
      to: CMTime(seconds: Double(seconds), preferredTimescale: 24), toleranceBefore: .zero,
      toleranceAfter: .zero)
    player.play()
    playing = true
  }

  private func pause() {
    player?.pause()
    playing = false
  }
}

// Keep system transport controls off the captions.
private struct TourScreen: UIViewRepresentable {
  let player: AVPlayer
  final class Screen: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
  }
  func makeUIView(context: Context) -> Screen { Screen() }
  func updateUIView(_ view: Screen, context: Context) {
    (view.layer as? AVPlayerLayer)?.player = player
  }
}
