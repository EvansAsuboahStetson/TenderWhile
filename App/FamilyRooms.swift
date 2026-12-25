import CloudKit
import PhotosUI
import SwiftUI

@MainActor @Observable final class Invitations {
  static let shared = Invitations()
  var pending: CKShare.Metadata?
  func receive(_ metadata: CKShare.Metadata?) {
    guard let metadata, metadata.containerIdentifier == FamilyPolicy.container,
      metadata.share.recordID.recordName == CKRecordNameZoneWideShare,
      FamilyPolicy.accepts(zone: metadata.share.recordID.zoneID.zoneName)
    else { return }
    pending = metadata
  }
}

final class FamilyAppDelegate: NSObject, UIApplicationDelegate {
  func application(
    _ application: UIApplication, configurationForConnecting session: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    Invitations.shared.receive(options.cloudKitShareMetadata)
    let config = UISceneConfiguration(name: nil, sessionRole: session.role)
    config.delegateClass = FamilySceneDelegate.self
    return config
  }
}

final class FamilySceneDelegate: NSObject, UIWindowSceneDelegate {
  func windowScene(
    _ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata
  ) {
    Invitations.shared.receive(metadata)
  }
}

private struct FamilyRoom: Identifiable {
  let id: CKRecordZone.ID
  let owned: Bool
  let title: String
  let share: CKShare?
  var writable: Bool { owned || share?.currentUserParticipant?.permission == .readWrite }
  func credit(_ record: CKRecord) -> String {
    let creator = record.creatorUserRecordID
    let mine =
      creator?.recordName == CKCurrentUserDefaultName
      || (creator != nil && creator == share?.currentUserParticipant?.userIdentity.userRecordID)
    let participant = share?.participants.first {
      creator != nil && $0.userIdentity.userRecordID == creator
    }
    return FamilyPolicy.credit(
      mine: mine, signature: record["signature"] as? String,
      givenName: participant?.userIdentity.nameComponents?.givenName)
  }
  var scope: String {
    !owned ? "Joined room" : share == nil ? "Private iCloud room" : "Family room"
  }
}

private struct InviteSheet: UIViewControllerRepresentable {
  let share: CKShare
  let container: CKContainer
  func makeUIViewController(context: Context) -> UICloudSharingController {
    let controller = UICloudSharingController(share: share, container: container)
    controller.availablePermissions = [.allowPrivate, .allowReadOnly, .allowReadWrite]
    controller.delegate = context.coordinator
    return controller
  }
  func updateUIViewController(_ uiViewController: UICloudSharingController, context: Context) {}
  let failed: () -> Void
  func makeCoordinator() -> Delegate { Delegate(failed) }
  final class Delegate: NSObject, UICloudSharingControllerDelegate {
    let failed: () -> Void
    init(_ failed: @escaping () -> Void) { self.failed = failed }
    func itemTitle(for csc: UICloudSharingController) -> String? { "TenderWhile family room" }
    func cloudSharingController(
      _ csc: UICloudSharingController, failedToSaveShareWithError error: Error
    ) { failed() }
  }
}

@MainActor @Observable private final class FamilyStore {
  let container = CKContainer(identifier: FamilyPolicy.container)
  var rooms: [FamilyRoom] = []
  var selected: FamilyRoom?
  var entries: [CKRecord] = []
  var message: String?
  var busy = false
  var invite: CKShare?
  func database(_ owned: Bool) -> CKDatabase {
    owned ? container.privateCloudDatabase : container.sharedCloudDatabase
  }
  func run(_ action: @escaping @MainActor () async throws -> Void) {
    guard !busy else { return }
    busy = true
    message = nil
    Task {
      defer { busy = false }
      do { try await action() } catch {
        switch (error as? CKError)?.code {
        case .notAuthenticated: message = "Sign in to iCloud in Settings to use family rooms."
        case .permissionFailure, .zoneNotFound, .unknownItem:
          selected = nil
          entries = []
          rooms = []
          message = "This room or item is unavailable. Refresh to check access."
        case .quotaExceeded: message = "There isn’t enough iCloud space to save this memory."
        default:
          message =
            "Couldn’t finish the iCloud request. Check your connection and refresh before trying again."
        }
      }
    }
  }
  func load() async throws {
    var found: [FamilyRoom] = []
    for owned in [true, false] {
      let db = database(owned)
      for zone in try await db.allRecordZones()
      where FamilyPolicy.accepts(zone: zone.zoneID.zoneName) {
        let id = zone.zoneID
        let header = CKRecord.ID(recordName: "Room", zoneID: id)
        let sharing = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: id)
        let records = try await db.records(for: [header, sharing])
        guard let record = try records[header]?.get(), let title = record["title"] as? String else {
          continue
        }
        let share: CKShare?
        do { share = try records[sharing]?.get() as? CKShare } catch let error as CKError
          where error.code == .unknownItem && owned
        { share = nil }
        guard owned || share != nil else { continue }
        found.append(FamilyRoom(id: id, owned: owned, title: title, share: share))
      }
    }
    rooms = found.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    if let selected {
      self.selected = rooms.first { $0.id == selected.id }
      if let room = self.selected { try await read(room) } else { entries = [] }
    }
  }
  func create(_ name: String) async throws {
    let db = database(true)
    let zone = try await db.save(CKRecordZone(zoneName: FamilyPolicy.prefix + UUID().uuidString))
    let header = CKRecord(
      recordType: "FamilyRoom", recordID: .init(recordName: "Room", zoneID: zone.zoneID))
    header["title"] = name
    _ = try await db.save(header)
    try await load()
    selected = rooms.first { $0.id == zone.zoneID }
  }
  func read(_ room: FamilyRoom) async throws {
    var token: CKServerChangeToken?
    var rows: [CKRecord.ID: CKRecord] = [:]
    repeat {
      let page = try await database(room.owned).recordZoneChanges(inZoneWith: room.id, since: token)
      for (id, result) in page.modificationResultsByID {
        let item = try result.get().record
        if item.recordType == "FamilyMemory" { rows[id] = item }
      }
      for deletion in page.deletions { rows[deletion.recordID] = nil }
      token = page.changeToken
      if !page.moreComing { break }
    } while true
    guard selected?.id == room.id else { return }
    entries = rows.values.sorted {
      ($0.creationDate ?? .distantPast) > ($1.creationDate ?? .distantPast)
    }
  }
  // Another device may have shared a formerly private zone while this draft was open.
  func save(_ note: CKRecord, in room: FamilyRoom) async throws -> Bool {
    let db = database(room.owned)
    let id = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: room.id)
    let current: CKShare?
    do { current = try await db.record(for: id) as? CKShare } catch let error as CKError
      where error.code == .unknownItem && room.owned
    { current = nil }
    guard room.writable, room.id == selected?.id,
      current?.recordChangeTag == room.share?.recordChangeTag,
      room.owned || current?.currentUserParticipant?.permission == .readWrite
    else {
      try await load()
      message = "Room access changed. Review who can see this memory before saving."
      return false
    }
    _ = try await db.save(note)
    return true
  }
  func manage(_ room: FamilyRoom) async throws {
    if let share = room.share {
      invite = share
      return
    }
    guard room.owned else { return }
    let share = CKShare(recordZoneID: room.id)
    share.publicPermission = .none
    share[CKShare.SystemFieldKey.title] = room.title
    let saved = try await database(true).save(share)
    try await load()
    invite = saved as? CKShare
  }
}

struct FamilyRooms: View {
  @State private var store = FamilyStore()
  @State private var name = ""
  @State private var words = ""
  @State private var signature = ""
  @State private var albumOpen = false
  @State private var page = 0
  @State private var photo: Data?
  @State private var pick: PhotosPickerItem?
  @State private var preparing = false
  @State private var confirmShare = false
  @State private var removing: CKRecord?
  @State private var showInvite = false
  @Environment(\.scenePhase) private var phase
  private var title: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  var body: some View {
    List {
      if let message = store.message { Text(message).foregroundStyle(.secondary) }
      if let room = store.selected { detail(room) } else { rooms }
    }
    .disabled(store.busy)
    .overlay { if store.busy { ProgressView() } }
    .navigationTitle("Family rooms").navigationBarTitleDisplayMode(.inline)
    .toolbar {
      Button("Refresh", systemImage: "arrow.clockwise") { refresh() }.disabled(store.busy)
    }
    .onAppear { refresh() }
    .onChange(of: phase) { _, next in if next == .active && !showInvite { refresh() } }
    .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged)) { _ in
      Invitations.shared.pending = nil
      albumOpen = false
      signature = ""
      store = FamilyStore()
      clearDraft()
      name = ""
      showInvite = false
      store.message = "iCloud account changed. Refresh to load rooms."
    }
    .onChange(of: store.invite?.recordID) { _, id in showInvite = id != nil }
    .sheet(
      isPresented: $showInvite,
      onDismiss: {
        store.invite = nil
        refresh()
      }
    ) {
      if let share = store.invite {
        InviteSheet(share: share, container: store.container) {
          store.message = "Couldn’t save the invitation."
        }
      }
    }
    .fullScreenCover(isPresented: $albumOpen) {
      if let room = store.selected, !store.entries.isEmpty {
        FamilyAlbum(title: room.title, records: store.entries, credit: room.credit, page: $page)
          .privacySensitive()
          .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
      } else {
        ProgressView().onAppear { if !store.busy { albumOpen = false } }
      }
    }
    .onChange(of: store.entries.map(\.recordID)) { before, after in
      guard albumOpen else { return }
      guard !after.isEmpty else {
        albumOpen = false
        return
      }
      if before.indices.contains(page), let index = after.firstIndex(of: before[page]) {
        page = index
      } else {
        page = min(page, after.count - 1)
      }
    }
    .onChange(of: store.selected?.id) { _, _ in
      signature = ""
      albumOpen = false
      clearDraft()
    }
    .privacySensitive()
  }
  private func refresh() { store.run { try await store.load() } }
  private func clearDraft() {
    words = ""
    photo = nil
    pick = nil
    removing = nil
  }
  @ViewBuilder private var rooms: some View {
    if let pending = Invitations.shared.pending {
      Section("Invitation") {
        Text(pending.share[CKShare.SystemFieldKey.title] as? String ?? "Family room")
        Button("Accept invitation") {
          store.run {
            _ = try await store.container.accept(pending)
            Invitations.shared.pending = nil
            try await store.load()
          }
        }
        Button("Dismiss", role: .cancel) { Invitations.shared.pending = nil }
      }
    }
    Section {
      TextField("New room name", text: $name)
      Button("Create private room") {
        let label = title
        store.run {
          try await store.create(label)
          name = ""
        }
      }.disabled(title.isEmpty || title.count > 60)
    } footer: {
      Text(
        "Only the notes and photo copies you add here go to iCloud. These rooms are separate from your local places and backups."
      )
    }
    Section("Your rooms") {
      ForEach(store.rooms) { room in
        Button {
          clearDraft()
          store.selected = room
          store.run { try await store.load() }
        } label: {
          VStack(alignment: .leading) {
            Text(room.title)
            Text(room.scope).font(.caption)
          }
        }
      }
    }
  }
  @ViewBuilder private func detail(_ room: FamilyRoom) -> some View {
    Section {
      Button("All rooms") {
        store.selected = nil
        store.entries = []
        clearDraft()
      }.disabled(preparing)
      Text(room.title).font(.headline)
      Text(room.scope)
      Button(room.share == nil ? "Invite family" : "Manage sharing") {
        if room.share == nil {
          confirmShare = true
        } else {
          store.run { try await store.manage(room) }
        }
      }
      .confirmationDialog(
        "Invite people to this entire room?", isPresented: $confirmShare, titleVisibility: .visible
      ) {
        Button("Choose people") { store.run { try await store.manage(room) } }
      } message: {
        Text(
          "People you invite can see everything already here and anything added later. You can change access in Manage sharing."
        )
      }
    }
    if !store.entries.isEmpty {
      Section {
        Button {
          openAlbum(at: 0)
        } label: {
          Label("Open family album", systemImage: "rectangle.stack")
            .font(.system(.headline, design: .serif))
            .frame(maxWidth: .infinity).padding(.vertical, 6)
        }
      }
    }
    if room.writable {
      Section {
        TextField("Display name (optional)", text: $signature)
          .autocorrectionDisabled()
        if let label = FamilyPolicy.signature(signature) {
          Text("Others will see “Added by " + label + "” on this memory.").font(.caption)
        } else if !signature.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          Text("Use up to 32 characters on one line. Avoid @ and the name “You”.").font(.caption)
        } else {
          Text("Without a nickname, others may see your first name from iCloud sharing.")
            .font(.caption)
        }
        TextField("Write a memory", text: $words, axis: .vertical).lineLimit(2...6)
        if let photo, let image = UIImage(data: photo) {
          Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 170)
          Button("Remove photo") { photoReset() }
        }
        PhotosPicker(selection: $pick, matching: .images) { Text("Choose a photo") }.disabled(
          preparing
        )
        .task(id: pick) {
          guard let pick else { return }
          preparing = true
          defer { preparing = false }
          do {
            guard let bytes = try await pick.loadTransferable(type: Data.self) else {
              throw CocoaError(.fileReadCorruptFile)
            }
            let jpeg = try await ChairPhoto.thumbnail(bytes)
            guard !Task.isCancelled, store.selected?.id == room.id else { return }
            guard jpeg.count <= 750000 else { throw CocoaError(.fileWriteOutOfSpace) }
            photo = jpeg
          } catch { if !Task.isCancelled { store.message = "That photo couldn’t be prepared." } }
        }
        Button(room.share == nil ? "Save to private iCloud room" : "Add for everyone in this room")
        {
          let note = CKRecord(
            recordType: "FamilyMemory",
            recordID: .init(recordName: UUID().uuidString, zoneID: room.id))
          note["signature"] = FamilyPolicy.signature(signature)
          note["words"] = words
          note["picture"] = photo
          store.run {
            guard try await store.save(note, in: room) else { return }
            clearDraft()
            try await store.read(room)
          }
        }.disabled(
          preparing || !FamilyPolicy.valid(text: words, photo: photo)
            || (!signature.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              && FamilyPolicy.signature(signature) == nil)
        )
      } footer: {
        Text(
          room.share == nil
            ? "Private to your iCloud account."
            : "Everyone with access to this room can see and save a copy.")
      }
    }
    Section("Memories") {
      ForEach(store.entries, id: \.recordID) { record in
        VStack(alignment: .leading, spacing: 10) {
          if let bytes = record["picture"] as? Data, let image = UIImage(data: bytes) {
            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 290).printFinish()
          }
          if let text = record["words"] as? String, !text.isEmpty { Text(verbatim: text) }
          FamilyCredit(label: room.credit(record), date: record.creationDate)
          Button("View in album", systemImage: "rectangle.expand.vertical") {
            if let index = store.entries.firstIndex(where: { $0.recordID == record.recordID }) {
              openAlbum(at: index)
            }
          }.buttonStyle(.borderless)
          if room.owned
            || record.creatorUserRecordID?.recordName == CKCurrentUserDefaultName && room.writable
          {
            Button("Delete memory", role: .destructive) { removing = record }.buttonStyle(
              .borderless)
          }
        }
      }
    }.confirmationDialog(
      "Delete this memory from the room on all devices?",
      isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
      presenting: removing
    ) { record in
      Button("Delete", role: .destructive) {
        store.run {
          _ = try await store.database(room.owned).deleteRecord(withID: record.recordID)
          try await store.read(room)
        }
      }
    }
  }
  private func openAlbum(at index: Int) {
    page = index
    albumOpen = true
  }
  private func photoReset() {
    photo = nil
    pick = nil
  }
}
