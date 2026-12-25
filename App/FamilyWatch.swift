import AVKit
import CloudKit
import SwiftUI

// Each room has one small, versioned record. The media stays on its original memory.
@MainActor struct WatchRoom {
  let room: FamilyRoom
  let store: FamilyStore
  var database: CKDatabase { store.database(room.owned) }
  var key: CKRecord.ID { .init(recordName: "WatchTogether", zoneID: room.id) }

  func film(_ request: WatchRequest) async throws -> FamilyClip {
    let clip: FamilyClip?
    let id = CKRecord.ID(recordName: request.film, zoneID: room.id)
    if let cached = request.clip {
      let headers = try await database.records(for: [id], desiredKeys: ["kind"])
      guard let header = try headers[id]?.get(), header.recordType == "FamilyMemory",
        header["kind"] as? String == "video"
      else { throw WatchTimeline.Failure.invalid }
      clip = cached
    } else {
      let item = try await database.record(for: id)
      guard item.recordType == "FamilyMemory", item["kind"] as? String == "video",
        let url = (item["media"] as? CKAsset)?.fileURL
      else { throw WatchTimeline.Failure.invalid }
      clip = try await FamilyClip.copy(url, suffix: item["suffix"] as? String)
    }
    guard let clip, clip.kind == "video" else { throw WatchTimeline.Failure.invalid }
    return clip
  }
  func fetch() async throws -> (CKRecord, WatchTimeline?) {
    guard store.selected?.id == room.id else { throw WatchTimeline.Failure.expired }
    let record: CKRecord
    do { record = try await database.record(for: key) } catch let error as CKError
      where error.code == .unknownItem
    {
      return (CKRecord(recordType: "FamilyWatch", recordID: key), nil)
    }
    guard record.recordType == "FamilyWatch" else { throw WatchTimeline.Failure.invalid }
    guard let bytes = record["timeline"] as? Data else { return (record, nil) }
    let state = try JSONDecoder().decode(WatchTimeline.self, from: bytes)
    return (record, state.live(at: Date()) ? state : nil)
  }

  func write(_ state: WatchTimeline, record: CKRecord) async throws -> CKRecord {
    try Task.checkCancellation()
    guard room.writable, room.share != nil, store.selected?.id == room.id else {
      throw WatchTimeline.Failure.readOnly
    }
    record["timeline"] = try JSONEncoder().encode(state)
    let memory = CKRecord.ID(recordName: state.film, zoneID: room.id)
    record["film"] = CKRecord.Reference(recordID: memory, action: .deleteSelf)
    // A concurrent edit must win over an older seek or a stale invitation.
    return try await database.save(record)
  }

  func retryDelay(_ error: Error, minimum: Double) -> Double {
    max(minimum, (error as? CKError)?.retryAfterSeconds ?? 0)
  }
}

struct WatchRequest: Identifiable {
  let id = UUID()
  let film: String
  let invitation: UUID?
  var clip: FamilyClip?
}

// Visible only inside the shared room. No automatic join or background playback.
struct WatchInvitation: View {
  let channel: WatchRoom
  @State private var offer: WatchTimeline?
  @State private var request: WatchRequest?
  @Environment(\.scenePhase) private var phase
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let offer {
        Button {
          request = WatchRequest(film: offer.film, invitation: offer.id)
        } label: {
          HStack {
            Image(systemName: "film.stack").font(.title2)
            VStack(alignment: .leading) {
              Text("Your family cinema is open").font(.headline)
              Text("Join the screening").font(.subheadline)
            }
            Spacer()
            Image(systemName: "play.circle.fill").font(.title)
          }.padding(14).foregroundStyle(.white).background(
            Color(red: 0.30, green: 0.12, blue: 0.09), in: RoundedRectangle(cornerRadius: 16))
        }.buttonStyle(.plain)
      }
    }
    .task(id: phase == .active && request == nil) {
      guard phase == .active, request == nil else { return }
      while !Task.isCancelled {
        var wait = 8.0
        do {
          let (_, next) = try await channel.fetch()
          try Task.checkCancellation()
          offer = next
        } catch {
          offer = nil
          wait = channel.retryDelay(error, minimum: 15)
        }
        try? await Task.sleep(for: .seconds(wait))
      }
    }
    .fullScreenCover(item: $request) { WatchCinema(channel: channel, request: $0) }
  }
}

@MainActor @Observable final class WatchPlayback {
  let player = AVPlayer()
  var timeline: WatchTimeline?
  var duration = 0.0
  var aspect: CGFloat = 16 / 9
  var message: String?
  var busy = false
  var ended = false
  private var record: CKRecord?
  private var clip: FamilyClip?
  private var active = true
  private var foreground = true

  func setForeground(_ value: Bool) {
    foreground = value
    if !value { player.pause() } else if message == nil { align() }
  }
  private var update = 0
  private var nextRead = Date.distantPast
  private let signal = WatchSignal()

  func connect(_ channel: WatchRoom, _ request: WatchRequest) async {
    guard !busy, !ended else { return }
    active = true
    message = nil
    busy = true
    do {
      guard UUID(uuidString: request.film) != nil else { throw WatchTimeline.Failure.invalid }
      let clip = try await channel.film(request)
      self.clip = clip
      let asset = AVURLAsset(url: clip.url)
      if let track = try await asset.loadTracks(withMediaType: .video).first {
        let size = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let display = size.applying(transform)
        if abs(display.height) > 0 {
          aspect = max(0.55, min(2.4, abs(display.width / display.height)))
        }
      }
      duration = try await asset.load(.duration).seconds
      guard duration.isFinite, duration > 0 else { throw WatchTimeline.Failure.invalid }
      let (version, existing) = try await channel.fetch()
      try Task.checkCancellation()
      guard active else { throw CancellationError() }
      let state: WatchTimeline
      if let invited = request.invitation {
        guard let existing, existing.id == invited, existing.film == request.film else {
          throw WatchTimeline.Failure.expired
        }
        state = existing
        record = version
      } else if let existing {
        guard existing.film == request.film else { throw WatchTimeline.Failure.conflict }
        state = existing
        record = version
      } else {
        state = WatchTimeline(film: request.film, now: Date())
        record = try await channel.write(state, record: version)
      }
      try Task.checkCancellation()
      guard active else { throw CancellationError() }
      player.replaceCurrentItem(with: AVPlayerItem(asset: asset))
      timeline = state
      busy = false
      align()
      signal.listen(state.id) { [weak self] in
        guard let self else { return }
        await self.refresh(channel)
      }
    } catch {
      busy = false
      fail(error, channel)
      return
    }

    while !Task.isCancelled && active && !ended {
      try? await Task.sleep(for: .seconds(signal.connected ? 8 : 2))
      guard !Task.isCancelled, active else { return }
      await refresh(channel)
    }
  }

  private func refresh(_ channel: WatchRoom) async {
    guard active, foreground, !busy, !ended, let previous = timeline, Date() >= nextRead else {
      return
    }
    let ticket = update
    do {
      let (version, current) = try await channel.fetch()
      if player.currentItem?.status == .failed { throw WatchTimeline.Failure.invalid }
      guard !Task.isCancelled, active, ticket == update, !busy, !ended else { return }
      guard let current, current.id == previous.id, current.film == previous.film else {
        throw WatchTimeline.Failure.expired
      }
      update += 1
      record = version
      timeline = current
      message = nil
      align()
      if channel.room.writable && current.expires.timeIntervalSinceNow < 60 {
        await send(.renew, channel)
      }
    } catch {
      if ticket == update && active { fail(error, channel) }
    }
  }

  func send(_ action: WatchTimeline.Action, _ channel: WatchRoom) async {
    guard active, !busy, !ended, let timeline, let record, Date() >= nextRead else { return }
    busy = true
    update += 1
    defer { busy = false }
    do {
      let next = try timeline.updating(
        action, session: timeline.id, writable: channel.room.writable, duration: duration,
        now: Date())
      let saved = try await channel.write(next, record: record)
      signal.notify()
      guard active else { return }
      self.record = saved
      self.timeline = next
      message = nil
      if action == .end { finish("The screening has ended.") } else { align() }
    } catch { fail(error, channel) }
  }

  private func align() {
    guard active, foreground, !ended, let timeline else { return }
    let target = timeline.target(at: Date(), duration: duration)
    let play = timeline.playing && target < duration
    let drift = abs(player.currentTime().seconds - target)
    if !play { player.pause() }
    if !drift.isFinite || drift > (play ? 0.55 : 0.08) {
      player.seek(
        to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero,
        toleranceAfter: .zero)
    }
    if play && player.rate == 0 { player.play() }
  }

  private func fail(_ error: Error, _ channel: WatchRoom) {
    if error is CancellationError { return }
    if let failure = error as? WatchTimeline.Failure {
      switch failure {
      case .conflict: finish("Another film is showing. Join it from the family room.")
      case .expired: finish("This invitation has ended.")
      default: finish("This film isn’t available for shared playback.")
      }
      return
    }
    if let cloud = error as? CKError, cloud.code == .serverRecordChanged,
      let server = cloud.serverRecord, let data = server["timeline"] as? Data,
      let current = try? JSONDecoder().decode(WatchTimeline.self, from: data),
      current.id == timeline?.id, current.film == timeline?.film, current.live(at: Date())
    {
      record = server
      timeline = current
      message = nil
      align()
      return
    }
    switch (error as? CKError)?.code {
    case .permissionFailure, .notAuthenticated, .zoneNotFound, .unknownItem:
      finish("This room or film is no longer available.")
    default:
      player.pause()
      nextRead = Date().addingTimeInterval(channel.retryDelay(error, minimum: 1))
      if timeline == nil {
        finish("Couldn’t open the cinema. Check iCloud and try again.")
      } else {
        message = "Reconnecting to the family room…"
      }
    }
  }
  private func finish(_ reason: String) {
    message = reason
    ended = true
    stop()
  }
  func stop() {
    active = false
    update += 1
    signal.stop()
    player.pause()
    player.replaceCurrentItem(with: nil)
    clip = nil
  }
}

private struct CinemaPicture: UIViewRepresentable {
  let player: AVPlayer
  final class Screen: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
  }
  func makeUIView(context: Context) -> Screen { Screen() }
  func updateUIView(_ view: Screen, context: Context) {
    (view.layer as? AVPlayerLayer)?.player = player
  }
}

struct WatchCinema: View {
  let channel: WatchRoom
  let request: WatchRequest
  @State private var playback = WatchPlayback()
  @State private var scrub: Double?
  @State private var confirm = false
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase

  var body: some View {
    VStack(spacing: 18) {
      HStack {
        Label("Family cinema", systemImage: "film").font(.system(.title2, design: .serif))
        Spacer()
        Button("Leave") {
          playback.stop()
          dismiss()
        }.buttonStyle(.bordered)
      }
      Spacer()
      if playback.timeline != nil && !playback.ended {
        Label("Screening open to this room", systemImage: "person.2.fill")
          .font(.subheadline.weight(.medium)).foregroundStyle(Color(red: 1, green: 0.8, blue: 0.52))
        Color.black.aspectRatio(playback.aspect, contentMode: .fit)
          .overlay { CinemaPicture(player: playback.player) }
          .clipShape(RoundedRectangle(cornerRadius: 8))
          .overlay(RoundedRectangle(cornerRadius: 8).stroke(.orange.opacity(0.28)))
          .accessibilityLabel("Shared family film")
        TimelineView(.periodic(from: .now, by: 0.4)) { tick in
          controls(tick.date)
        }
      } else if !playback.ended {
        ProgressView("Preparing your film…")
      }
      if let message = playback.message { Text(message).multilineTextAlignment(.center) }
      Spacer()
      if channel.room.writable && playback.timeline != nil && !playback.ended {
        Button("End for everyone", role: .destructive) { confirm = true }
          .disabled(playback.busy || playback.message != nil)
          .confirmationDialog(
            "End the film for everyone?", isPresented: $confirm, titleVisibility: .visible
          ) {
            Button("End screening", role: .destructive) { act(.end) }
          }
      }
    }
    .padding().frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(
      RadialGradient(
        colors: [Color(red: 0.25, green: 0.12, blue: 0.09), .black], center: .center,
        startRadius: 30, endRadius: 550
      ).ignoresSafeArea()
    )
    .foregroundStyle(.white).preferredColorScheme(.dark).tint(.orange).privacySensitive()
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
    .task { await playback.connect(channel, request) }
    .onChange(of: phase) { _, next in
      if next == .background {
        playback.stop()
        dismiss()
      } else {
        playback.setForeground(next == .active)
      }
    }
    .onDisappear { playback.stop() }
  }

  private func act(_ action: WatchTimeline.Action) {
    Task { await playback.send(action, channel) }
  }
  private func time(_ value: Double) -> String {
    let seconds = Int(max(0, min(999999, value)))
    return String(format: "%d:%02d", seconds / 60, seconds % 60)
  }
  @ViewBuilder private func controls(_ now: Date) -> some View {
    if let state = playback.timeline {
      let position = state.target(at: now, duration: playback.duration)
      let running = state.playing && position < playback.duration
      VStack(spacing: 14) {
        Slider(
          value: Binding(get: { scrub ?? position }, set: { scrub = $0 }), in: 0...playback.duration
        ) { editing in
          if !editing, let value = scrub {
            scrub = nil
            act(.seek(value))
          }
        }.accessibilityLabel("Film position")
        HStack {
          Text(time(scrub ?? position))
          Spacer()
          Text(time(playback.duration))
        }.monospacedDigit()
        if channel.room.writable {
          HStack(spacing: 35) {
            Button("Back ten seconds", systemImage: "gobackward.10") { act(.seek(position - 10)) }
            Button(
              running ? "Pause" : "Play",
              systemImage: running ? "pause.circle.fill" : "play.circle.fill"
            ) {
              act(running ? .pause : .play)
            }.font(.system(size: 52))
            Button("Forward ten seconds", systemImage: "goforward.10") { act(.seek(position + 10)) }
          }.font(.title).labelStyle(.iconOnly)
        }
      }.disabled(!channel.room.writable || playback.busy || playback.message != nil)
      Text(
        channel.room.writable
          ? "Your controls change playback for everyone." : "Following the family’s playback."
      )
      .font(.footnote).foregroundStyle(.white.opacity(0.8))
    }
  }
}
