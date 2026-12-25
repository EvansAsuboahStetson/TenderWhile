import AVKit
import CloudKit
import CoreTransferable
@preconcurrency import GroupActivities
import SwiftUI
import UniformTypeIdentifiers

// The file stays alive for as long as the draft or player holds it.
final class FamilyClip: Transferable, Sendable {
  let url: URL
  let kind: String
  private init(_ url: URL, kind: String) {
    self.url = url
    self.kind = kind
  }
  deinit { try? FileManager.default.removeItem(at: url) }
  static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(importedContentType: .movie) { file in try await copy(file.file) }
  }
  static func copy(_ source: URL, suffix: String? = nil) async throws -> FamilyClip {
    let access = source.startAccessingSecurityScopedResource()
    defer { if access { source.stopAccessingSecurityScopedResource() } }
    let ext = suffix ?? source.pathExtension
    guard let type = UTType(filenameExtension: ext),
      type.conforms(to: .audio) || type.conforms(to: .movie),
      let bytes = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize,
      (1...50_000_000).contains(bytes),
      let safe = type.preferredFilenameExtension
    else { throw CocoaError(.fileReadCorruptFile) }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      .appendingPathExtension(safe)
    let clip = FamilyClip(url, kind: type.conforms(to: .movie) ? "video" : "audio")
    try FileManager.default.copyItem(at: source, to: url)
    try FileManager.default.setAttributes(
      [.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
    let asset = AVURLAsset(url: url)
    guard try await asset.load(.isPlayable),
      try await !asset.loadTracks(withMediaType: clip.kind == "video" ? .video : .audio).isEmpty
    else { throw CocoaError(.fileReadCorruptFile) }
    return clip
  }
}

struct FamilyThumbnail: View {
  let record: CKRecord
  let store: FamilyStore
  let room: FamilyRoom
  @State private var image: UIImage?
  var body: some View {
    let kind = record["kind"] as? String
    ZStack {
      if let image {
        Image(uiImage: image).resizable().scaledToFill().frame(width: 50, height: 54).clipped()
      } else {
        Image(systemName: FamilyShelf.allCases.first(where: { $0.key == kind })?.icon ?? "envelope")
          .foregroundStyle(.brown)
      }
    }.frame(width: 56, height: 60).background(
      Color.brown.opacity(0.11), in: RoundedRectangle(cornerRadius: 5)
    )
    .accessibilityHidden(true)
    .task(id: record.recordChangeTag) {
      image = nil
      guard kind == nil || kind == "photo" else { return }
      let key = record.recordID.recordName as NSString
      if let cached = store.thumbnails.object(forKey: key) {
        image = cached
        return
      }
      let field = kind == nil || record.changedKeys().contains("kind") ? "picture" : "thumb"
      guard
        let result = try? await store.database(room.owned).records(
          for: [record.recordID], desiredKeys: [field]),
        let item = try? result[record.recordID]?.get(), let bytes = item[field] as? Data,
        let thumb = await UIImage(data: bytes)?.byPreparingThumbnail(
          ofSize: CGSize(width: 140, height: 140)),
        !Task.isCancelled, store.selected?.id == room.id
      else { return }
      store.thumbnails.setObject(thumb, forKey: key)
      image = thumb
    }
  }
}

// A session shares only random room and memory keys. Playback still requires CloudKit access.
struct FamilyScreening: GroupActivity {
  static let activityIdentifier = "com.evansasuboah.tenderwhile.dev.screening"
  let zone: String
  let memory: String
  var metadata: GroupActivityMetadata {
    var info = GroupActivityMetadata()
    info.title = "Watch a family film"
    info.subtitle = "Open the same film in your family room to join."
    info.type = .watchTogether
    info.supportsContinuationOnTV = false
    return info
  }
}

// The same film has a different protected file URL on each phone.
private final class ScreeningIdentity: NSObject, AVPlayerPlaybackCoordinatorDelegate {
  let memory: String
  init(_ memory: String) { self.memory = memory }
  func playbackCoordinator(
    _ coordinator: AVPlayerPlaybackCoordinator,
    identifierFor playerItem: AVPlayerItem
  ) -> String { memory }
}

struct FamilyMediaPage: View {
  let record: CKRecord
  let store: FamilyStore
  let room: FamilyRoom
  let active: Bool
  let height: CGFloat
  @State private var photo: UIImage?
  @State private var clip: FamilyClip?
  @State private var player: AVPlayer?
  @State private var failed = false
  @State private var retry = 0
  @State private var session: GroupSession<FamilyScreening>?
  @State private var identity: ScreeningIdentity?
  @State private var legacyNote = false
  @State private var joined = false
  @State private var watch: WatchRequest?
  @State private var unavailable = false
  @Environment(\.scenePhase) private var phase
  var body: some View {
    let kind = record["kind"] as? String
    VStack(alignment: .leading, spacing: 12) {
      if let photo {
        Image(uiImage: photo).resizable().scaledToFit().frame(
          maxWidth: .infinity, maxHeight: height * 0.62
        ).accessibilityLabel("Family photograph")
      } else if let player {
        VideoPlayer(player: player).frame(height: kind == "audio" ? 120 : height * 0.44).clipShape(
          RoundedRectangle(cornerRadius: 6))
        if kind == "video" {
          if room.share != nil && room.writable && !joined {
            Button("Watch Together", systemImage: "person.2.fill") {
              player.pause()
              watch = WatchRequest(film: record.recordID.recordName, invitation: nil, clip: clip)
            }.buttonStyle(.borderedProminent).tint(.brown)
            Text("Opens a screening for everyone in this room. No FaceTime call needed.").font(
              .caption)
          } else if room.share == nil {
            Text("Invite family to this room to watch together.").font(.caption)
          }
          if let session {
            Button(joined ? "Leave screening" : "Join screening", systemImage: "shareplay") {
              if joined {
                session.leave()
                self.session = nil
                joined = false
                player.pause()
              } else {
                player.playbackCoordinator.coordinateWithSession(session)
                session.join()
                joined = true
              }
            }
          } else {
            Button("Watch together on FaceTime", systemImage: "shareplay") {
              Task {
                do {
                  let activity = FamilyScreening(
                    zone: room.id.zoneName, memory: record.recordID.recordName)
                  if try await !activity.activate() { unavailable = true }
                } catch { unavailable = true }
              }
            }
          }
          if unavailable {
            Text("Start a FaceTime call and open this film on both phones, then try again.").font(
              .footnote)
          }
        }
      } else if failed {
        Button("Couldn’t load memory. Try again") { retry += 1 }
      } else if kind == "note" || legacyNote {
        Image(systemName: "quote.opening").font(.largeTitle).foregroundStyle(.brown)
          .accessibilityHidden(true)
      } else {
        ProgressView().frame(maxWidth: .infinity, minHeight: 120)
      }
    }
    .fullScreenCover(item: $watch) { request in
      WatchCinema(channel: WatchRoom(room: room, store: store), request: request)
    }
    .task(id: "\(active)-\(retry)-\(record.recordChangeTag ?? "")") {
      guard active else {
        stop()
        return
      }
      failed = false
      guard kind != "note" else { return }
      do {
        let item = try await store.database(room.owned).record(for: record.recordID)
        try Task.checkCancellation()
        if let bytes = item["picture"] as? Data, let picture = UIImage(data: bytes) {
          photo = picture
        } else if let url = (item["media"] as? CKAsset)?.fileURL {
          let copy = try await FamilyClip.copy(url, suffix: item["suffix"] as? String)
          try Task.checkCancellation()
          clip = copy
          let key = ScreeningIdentity(record.recordID.recordName)
          identity = key
          let movie = AVPlayer()
          movie.playbackCoordinator.delegate = key
          movie.replaceCurrentItem(with: AVPlayerItem(url: copy.url))
          player = movie
        } else if kind == nil {
          legacyNote = true
        } else {
          failed = true
        }
      } catch { if !Task.isCancelled { failed = true } }
    }
    .task(id: active) {
      guard active, kind == "video" else { return }
      for await offer in FamilyScreening.sessions() {
        guard !Task.isCancelled else { return }
        guard offer.activity.zone == room.id.zoneName,
          offer.activity.memory == record.recordID.recordName
        else { continue }
        session = offer
        unavailable = false
      }
    }
    .task(id: session?.id) {
      guard let session else { return }
      for await state in session.$state.values {
        if case .invalidated = state {
          self.session = nil
          joined = false
          player?.pause()
          return
        }
      }
    }
    .onChange(of: phase) { _, value in if value != .active { player?.pause() } }
    .onDisappear { stop() }
  }
  private func stop() {
    player?.pause()
    if joined { session?.leave() }
    session = nil
    joined = false
    player = nil
    identity = nil
    clip = nil
    photo = nil
  }
}
