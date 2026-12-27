import CloudKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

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

struct FamilyRoom: Identifiable {
  let id: CKRecordZone.ID
  let owned: Bool
  let title: String
  let share: CKShare?
  var writable: Bool { owned || share?.currentUserParticipant?.permission == .readWrite }
  func mine(_ record: CKRecord) -> Bool {
    #if DEBUG && targetEnvironment(simulator)
      if CommandLine.arguments.contains("-familyGuideQA") { return owned }
    #endif
    let creator = record.creatorUserRecordID
    return
      creator?.recordName == CKCurrentUserDefaultName
      || (creator != nil && creator == share?.currentUserParticipant?.userIdentity.userRecordID)
  }
  func canDelete(_ record: CKRecord) -> Bool {
    record.recordType == "FamilyMemory" && record.recordID.zoneID == id
      && FamilyPolicy.canDelete(owned: owned, writable: writable, mine: mine(record))
  }
  func sender(_ record: CKRecord) -> String {
    if mine(record) { return "You" }
    let creator = record.creatorUserRecordID
    let participant = share?.participants.first {
      creator != nil && $0.userIdentity.userRecordID == creator
    }
    return FamilyPolicy.signature(record["signature"] as? String)
      ?? FamilyPolicy.signature(participant?.userIdentity.nameComponents?.givenName)
      ?? "A family member"
  }
  func credit(_ record: CKRecord) -> String {
    FamilyPolicy.credit(
      mine: mine(record), signature: record["signature"] as? String,
      givenName: sender(record) == "A family member" ? nil : sender(record))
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

@MainActor @Observable final class FamilyStore {
  #if DEBUG && targetEnvironment(simulator)
    static let demo = CommandLine.arguments.contains("-familyGuideQA")
  #endif
  let container = CKContainer(identifier: FamilyPolicy.container)
  var rooms: [FamilyRoom] = []
  var selected: FamilyRoom? {
    didSet {
      if oldValue?.id != selected?.id {
        entries = []
        index = []
        byID = [:]
        authors = [:]
        years = []
        token = nil
        lit = false
        thumbnails.removeAllObjects()
      }
    }
  }
  var account = ""
  var lit = false
  var index: [FamilyIndexItem] = []
  var authors: [String: String] = [:]
  var years: [Int] = []
  var byID: [String: CKRecord] = [:]
  private var token: CKServerChangeToken?
  let thumbnails = NSCache<NSString, UIImage>()
  init() { thumbnails.countLimit = 64 }

  func toggleCandle(_ room: FamilyRoom) {
    #if DEBUG && targetEnvironment(simulator)
      if Self.demo { return }
    #endif
    run {
      let header = try await self.database(room.owned).record(
        for: .init(recordName: "Room", zoneID: room.id))
      header["candle"] = NSNumber(value: !self.lit)
      if try await self.save(header, in: room) { try await self.read(room) }
    }
  }
  private func rebuild(_ room: FamilyRoom) {
    entries = byID.values.sorted {
      let a = $0.creationDate ?? .distantPast
      let b = $1.creationDate ?? .distantPast
      return a == b ? $0.recordID.recordName < $1.recordID.recordName : a > b
    }
    var names: [String: String] = [:]
    index = entries.map { record in
      let author = record.creatorUserRecordID?.recordName ?? "unknown"
      if names[author] == nil { names[author] = room.sender(record) }
      return FamilyIndexItem(
        id: record.recordID.recordName, author: author, date: record.creationDate,
        kind: record["kind"] as? String ?? "legacy")
    }
    authors = names
    years = Set(index.compactMap { $0.date.map { Calendar.current.component(.year, from: $0) } })
      .sorted(by: >)
  }

  // Older records predate the kind field. Only inspect their photos for a type-specific search.
  func classify(_ room: FamilyRoom) {
    let pending = entries.filter { $0["kind"] == nil }.map(\.recordID)
    guard !pending.isEmpty else { return }
    run {
      for start in stride(from: 0, to: pending.count, by: 8) {
        let ids = Array(pending[start...].prefix(8))
        let batch = try await self.database(room.owned).records(for: ids, desiredKeys: ["picture"])
        guard room.id == self.selected?.id else { return }
        for (id, result) in batch {
          let legacy = try result.get()
          if let picture = legacy["picture"] as? Data {
            self.byID[id.recordName]?["kind"] = "photo"
            if let thumb = await UIImage(data: picture)?.byPreparingThumbnail(
              ofSize: CGSize(width: 140, height: 140))
            {
              self.thumbnails.setObject(thumb, forKey: id.recordName as NSString)
            }
          } else {
            self.byID[id.recordName]?["kind"] = "note"
          }
        }
      }
      self.rebuild(room)
    }
  }
  var entries: [CKRecord] = []
  var message: String?
  private var operation: Task<Void, Never>?
  func invalidate() {
    operation?.cancel()
    selected = nil
    rooms = []
    account = ""
    invite = nil
  }
  var busy = false
  var invite: CKShare?
  func database(_ owned: Bool) -> CKDatabase {
    owned ? container.privateCloudDatabase : container.sharedCloudDatabase
  }
  func run(_ action: @escaping @MainActor () async throws -> Void) {
    guard !busy else { return }
    busy = true
    message = nil
    operation = Task {
      defer {
        busy = false
        operation = nil
      }
      do {
        try Task.checkCancellation()
        try await action()
      } catch {
        guard !Task.isCancelled else { return }
        switch (error as? CKError)?.code {
        case .notAuthenticated:
          invalidate()
          message = "Sign in to iCloud in Settings to use family rooms."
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
    #if DEBUG && targetEnvironment(simulator)
      if Self.demo {
        if rooms.isEmpty && CommandLine.arguments.contains("-familyReader") {
          rooms = [
            FamilyRoom(id: .init(zoneName: "Demo"), owned: false, title: "Sunday tea", share: nil)
          ]
        }
        return
      }
    #endif
    let activeAccount = try await container.userRecordID().recordName
    try Task.checkCancellation()
    guard account.isEmpty || account == activeAccount else {
      invalidate()
      message = "iCloud account changed. Refresh to load rooms."
      return
    }
    account = activeAccount
    var found: [FamilyRoom] = []
    for owned in [true, false] {
      let db = database(owned)
      for zone in try await db.allRecordZones()
      where FamilyPolicy.accepts(zone: zone.zoneID.zoneName) {
        let id = zone.zoneID
        let header = CKRecord.ID(recordName: "Room", zoneID: id)
        let sharing = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: id)
        let records = try await db.records(for: [header, sharing])
        // A room can be interrupted between zone creation and its first header save.
        let title: String
        do {
          guard let record = try records[header]?.get(), let label = record["title"] as? String
          else { continue }
          title = label
        } catch let error as CKError where error.code == .unknownItem { continue }
        guard let shareResult = records[sharing] else { throw CocoaError(.fileReadCorruptFile) }
        let share: CKShare?
        do {
          guard let value = try shareResult.get() as? CKShare else {
            throw CocoaError(.fileReadCorruptFile)
          }
          share = value
        } catch let error as CKError where error.code == .unknownItem { share = nil }
        guard owned || share != nil else { continue }
        found.append(FamilyRoom(id: id, owned: owned, title: title, share: share))
      }
    }
    try Task.checkCancellation()
    rooms = found.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    if let selected {
      self.selected = rooms.first { $0.id == selected.id }
      if let room = self.selected { try await read(room) } else { entries = [] }
    }
  }
  func create(_ name: String) async throws {
    #if DEBUG && targetEnvironment(simulator)
      if Self.demo {
        let room = FamilyRoom(
          id: .init(zoneName: UUID().uuidString), owned: true, title: name, share: nil)
        rooms.append(room)
        selected = room
        return
      }
    #endif
    let db = database(true)
    let zone = try await db.save(CKRecordZone(zoneName: FamilyPolicy.prefix + UUID().uuidString))
    let header = CKRecord(
      recordType: "FamilyRoom", recordID: .init(recordName: "Room", zoneID: zone.zoneID))
    header["title"] = name
    try Task.checkCancellation()
    _ = try await db.save(header)
    try await load()
    selected = rooms.first { $0.id == zone.zoneID }
  }
  func read(_ room: FamilyRoom) async throws {
    #if DEBUG && targetEnvironment(simulator)
      if Self.demo { return }
    #endif
    var cursor = token
    var rows = byID
    var flame = lit
    var changed = false
    repeat {
      do {
        let page = try await database(room.owned).recordZoneChanges(
          inZoneWith: room.id, since: cursor,
          desiredKeys: ["words", "signature", "kind", "candle"], resultsLimit: 100)
        try Task.checkCancellation()
        for (id, result) in page.modificationResultsByID {
          let item = try result.get().record
          if item.recordType == "FamilyMemory" {
            changed = true
            rows[id.recordName] = item
            thumbnails.removeObject(forKey: id.recordName as NSString)
          } else if id.recordName == "Room" {
            flame = (item["candle"] as? NSNumber)?.boolValue ?? false
          }
        }
        for deletion in page.deletions {
          let key = deletion.recordID.recordName
          if rows.removeValue(forKey: key) != nil { changed = true }
          thumbnails.removeObject(forKey: key as NSString)
        }
        cursor = page.changeToken
        if !page.moreComing { break }
      } catch let error as CKError where error.code == .changeTokenExpired && cursor != nil {
        changed = true
        thumbnails.removeAllObjects()
        rows = [:]
        cursor = nil
        flame = false
        continue
      }
    } while true
    guard selected?.id == room.id else { return }
    token = cursor
    lit = flame
    if changed {
      byID = rows
      rebuild(room)
    }
  }
  // Another device may have shared a formerly private zone while this draft was open.
  func save(_ note: CKRecord, in room: FamilyRoom) async throws -> Bool {
    #if DEBUG && targetEnvironment(simulator)
      if Self.demo {
        guard room.writable else { return false }
        byID[note.recordID.recordName] = note
        rebuild(room)
        return true
      }
    #endif
    guard note.recordID.zoneID == room.id, try await checkAccess(room) else { return false }
    _ = try await database(room.owned).save(note)
    return true
  }

  func delete(_ record: CKRecord, in room: FamilyRoom) async throws {
    #if DEBUG && targetEnvironment(simulator)
      if Self.demo { return }
    #endif
    guard room.canDelete(record), selected?.id == room.id else { return }
    let db = database(room.owned)
    let latest = try await db.records(for: [record.recordID], desiredKeys: ["kind"])
    let verified: CKRecord?
    do {
      verified = try latest[record.recordID]?.get()
    } catch let error as CKError where error.code == .unknownItem {
      try await read(room)
      message = "This memory is no longer in the room."
      return
    }
    guard let item = verified, room.canDelete(item),
      FamilyPolicy.matchesRevision(expected: record.recordChangeTag, current: item.recordChangeTag)
    else {
      try await load()
      message = "This memory changed. Review it before deleting."
      return
    }
    guard try await checkAccess(room) else { return }
    _ = try await db.deleteRecord(withID: record.recordID)
    try await read(room)
  }

  private func checkAccess(_ room: FamilyRoom) async throws -> Bool {
    try Task.checkCancellation()
    guard selected?.id == room.id, !account.isEmpty else { return false }
    let activeAccount = try await container.userRecordID().recordName
    try Task.checkCancellation()
    guard activeAccount == account else {
      invalidate()
      message = "iCloud account changed. Refresh to load rooms."
      return false
    }
    let db = database(room.owned)
    let id = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: room.id)
    let current: CKShare?
    do {
      guard let value = try await db.record(for: id) as? CKShare else {
        throw CocoaError(.fileReadCorruptFile)
      }
      current = value
    } catch let error as CKError
      where error.code == .unknownItem && room.owned
    { current = nil }
    try Task.checkCancellation()
    guard room.writable, room.id == selected?.id,
      (current == nil && room.share == nil)
        || FamilyPolicy.matchesRevision(
          expected: room.share?.recordChangeTag, current: current?.recordChangeTag),
      room.owned || current?.currentUserParticipant?.permission == .readWrite
    else {
      try await load()
      message = "Room access changed. Review sharing before trying again."
      return false
    }
    return true
  }
  func manage(_ room: FamilyRoom) async throws {
    #if DEBUG && targetEnvironment(simulator)
      if Self.demo { return }
    #endif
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
    try Task.checkCancellation()
    invite = saved as? CKShare
  }
}

struct FamilyRooms: View {
  @State private var store = FamilyStore()
  @FocusState private var naming: Bool
  @State private var name = ""
  @State private var words = ""
  @State private var signature = ""
  @State private var composing = false
  @State private var shelf = FamilyShelf.recent
  @State private var savedID: String?
  @State private var help = false
  @State private var importing = false
  @State private var clip: FamilyClip?
  @State private var movie: PhotosPickerItem?
  @State private var photo: Data?
  @State private var pick: PhotosPickerItem?
  @State private var preparing = false
  @State private var confirmShare = false
  @State private var removing: CKRecord?
  @State private var showInvite = false
  @Environment(\.dismiss) private var dismiss
  private enum Destination { case rooms, close }
  @State private var discardTarget: Destination?
  private var hasDraft: Bool {
    FamilyPolicy.needsDiscardConfirmation(
      words: words, hasPhoto: photo != nil, hasClip: clip != nil)
  }
  private func leave(_ target: Destination) {
    guard !preparing && !store.busy else { return }
    if hasDraft { discardTarget = target } else { finish(target) }
  }
  private func finish(_ target: Destination) {
    clearDraft()
    if target == .rooms { store.selected = nil } else { dismiss() }
  }
  @Environment(\.scenePhase) private var phase
  @Environment(\.colorScheme) private var scheme
  private var title: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  var body: some View {
    Group {
      if let room = store.selected {
        detail(room)
      } else {
        List {
          if let message = store.message { Text(message).foregroundStyle(.secondary) }
          rooms
        }
      }
    }
    .scrollDismissesKeyboard(.interactively)
    .scrollContentBackground(.hidden)
    .background(FamilyPaper().ignoresSafeArea())
    .listSectionSpacing(12)
    .contentMargins(.top, 6, for: .scrollContent)
    .tint(
      scheme == .dark
        ? Color(red: 0.96, green: 0.76, blue: 0.54) : Color(red: 0.42, green: 0.22, blue: 0.11)
    )
    .disabled(store.busy)
    .overlay {
      if store.busy {
        ProgressView("Updating family rooms…").padding().background(
          .regularMaterial, in: RoundedRectangle(cornerRadius: 16))
      }
    }
    .interactiveDismissDisabled(hasDraft || preparing || store.busy)
    .alert(
      "Discard this unsaved memory?",
      isPresented: Binding(
        get: { discardTarget != nil }, set: { if !$0 { discardTarget = nil } }
      ), presenting: discardTarget
    ) { target in
      Button("Discard memory", role: .destructive) { finish(target) }
      Button("Keep editing", role: .cancel) {}
    }
    .navigationTitle(store.selected?.scope ?? "Family rooms").navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button("Done") { leave(.close) }.disabled(store.busy || preparing)
      }
      ToolbarItem(placement: .primaryAction) {
        Button("Family help", systemImage: "questionmark.circle") { help = true }
      }
      ToolbarItem(placement: .primaryAction) {
        Button("Refresh", systemImage: "arrow.clockwise") { refresh() }.disabled(store.busy)
      }
    }
    .onChange(of: store.selected?.id) { _, _ in
      shelf = .recent
      savedID = nil
      help = false
    }
    .sheet(isPresented: $help) {
      FamilyHelp(
        room: store.selected, shelf: shelf, hasDraft: hasDraft,
        invited: pendingInvite != nil)
    }
    .onAppear { refresh() }
    .onChange(of: phase) { _, next in if next == .active && !showInvite { refresh() } }
    .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged)) { _ in
      Invitations.shared.pending = nil
      signature = ""
      store.invalidate()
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
    .onChange(of: store.selected?.id) { _, _ in
      signature = ""
      clearDraft()
    }
    .privacySensitive()
  }
  private func refresh() {
    let current = store
    current.run { try await current.load() }
  }
  private func clearDraft() {
    discardTarget = nil
    confirmShare = false
    composing = false
    clip = nil
    movie = nil
    words = ""
    photo = nil
    pick = nil
    removing = nil
  }
  private var pendingInvite: CKShare.Metadata? {
    #if DEBUG && targetEnvironment(simulator)
      if FamilyStore.demo { return nil }
    #endif
    return Invitations.shared.pending
  }
  @ViewBuilder private var rooms: some View {
    if let pending = pendingInvite {
      Section("Invitation") {
        Text(pending.share[CKShare.SystemFieldKey.title] as? String ?? "Family room")
        Button("Accept invitation") {
          let current = store
          current.run {
            _ = try await current.container.accept(pending)
            try Task.checkCancellation()
            if Invitations.shared.pending?.share.recordID == pending.share.recordID {
              Invitations.shared.pending = nil
            }
            try await current.load()
          }
        }
        Button("Dismiss", role: .cancel) { Invitations.shared.pending = nil }
      }
    }
    FamilyCover()
      .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
      .listRowSeparator(.hidden)
    if !store.rooms.isEmpty {
      Section("Your rooms") {
        ForEach(store.rooms) { room in
          Button {
            clearDraft()
            store.selected = room
            store.run { try await store.load() }
          } label: {
            HStack(spacing: 14) {
              Image(systemName: room.share == nil ? "lock" : "person.2")
                .frame(width: 40, height: 46)
                .background(.brown.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: room.title).font(.system(.headline, design: .serif)).foregroundStyle(
                  .primary)
                Text(room.scope).font(.subheadline).foregroundStyle(.secondary)
              }
              Spacer()
              Image(systemName: "chevron.right").font(.caption).accessibilityHidden(true)
            }.padding(.vertical, 6).contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityIdentifier("family.room")
        }
      }
    }
    Section {
      TextField("New room name", text: $name)
        .autocorrectionDisabled().focused($naming).submitLabel(.done)
        .onSubmit { naming = false }
      Button("Create private room") {
        let label = title
        store.run {
          try await store.create(label)
          name = ""
        }
      }.disabled(title.isEmpty || title.count > 60)
    } footer: {
      Text(
        "Only the notes, photos, recordings and films you add here go to iCloud. These rooms are separate from your local places and backups."
      )
    }
  }
  @ViewBuilder private func detail(_ room: FamilyRoom) -> some View {
    FamilyLibrary(
      room: room, store: store, remove: { removing = $0 }, shelf: $shelf, savedID: savedID
    ) {
      if let message = store.message { Text(message).foregroundStyle(.secondary) }
      HStack {
        Button("All rooms", systemImage: "chevron.left") {
          leave(.rooms)
        }.disabled(preparing)
        Spacer()
        Button(
          room.owned && room.share == nil ? "Invite family" : "Manage sharing",
          systemImage: "person.badge.plus"
        ) {
          if room.owned && room.share == nil {
            confirmShare = true
          } else {
            store.run { try await store.manage(room) }
          }
        }
      }.font(.subheadline).buttonStyle(.borderless).listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 2))
        .confirmationDialog(
          "Invite people to this entire room?", isPresented: $confirmShare,
          titleVisibility: .visible
        ) {
          Button("Choose people") { store.run { try await store.manage(room) } }
        } message: {
          Text(
            "People you invite can see everything already here and anything added later. You can change access in Manage sharing."
          )
        }
    } composer: {
      if room.writable {
        Section {
          DisclosureGroup(
            hasDraft ? "Continue your memory" : shelf.contribution, isExpanded: $composing
          ) {
            Text(
              room.share == nil
                ? "Only you can see this iCloud room until you invite someone."
                : "Everyone in this room can see and save this memory."
            ).font(.subheadline)
            if shelf == .note { noteField }
            if shelf == .photo || shelf == .video || shelf == .audio { attachments(room) }
            TextField("Display name (optional)", text: $signature)
              .autocorrectionDisabled()
            if let label = FamilyPolicy.signature(signature) {
              Text("Others will see “Added by " + label + "” on this memory.").font(.caption)
            } else if !signature.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
              Text("Use up to 32 characters on one line. Avoid @ and the name “You”.").font(
                .caption)
            } else {
              Text("Without a nickname, others may see your first name from iCloud sharing.")
                .font(.caption)
            }
            if shelf != .note { noteField }
            if let photo, let image = UIImage(data: photo) {
              Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 170)
              Button("Remove photo") { photoReset() }
            }
            if let clip {
              Label(
                clip.kind == "video" ? "Film ready" : "Recording ready",
                systemImage: clip.kind == "video" ? "film" : "waveform")
              Button("Remove recording or film") {
                self.clip = nil
                movie = nil
              }
            }
            if shelf != .photo && shelf != .video && shelf != .audio { attachments(room) }
            if clip != nil {
              Text("The entire file, including embedded metadata, will be shared with this room.")
                .font(.caption)
            }
            Button(
              room.share == nil ? "Save to private iCloud room" : "Add for everyone in this room"
            ) {
              let note = CKRecord(
                recordType: "FamilyMemory",
                recordID: .init(recordName: UUID().uuidString, zoneID: room.id))
              note["signature"] = FamilyPolicy.signature(signature)
              note["words"] = words
              note["picture"] = photo
              note["kind"] = clip?.kind ?? (photo == nil ? "note" : "photo")
              if let photo, let image = UIImage(data: photo) {
                note["thumb"] = image.preparingThumbnail(of: CGSize(width: 140, height: 140))?
                  .jpegData(compressionQuality: 0.7)
              }
              if let clip {
                note["media"] = CKAsset(fileURL: clip.url)
                note["suffix"] = clip.url.pathExtension
              }
              let current = store
              let attachment = clip
              current.run {
                defer { withExtendedLifetime(attachment) {} }
                guard try await current.save(note, in: room), current === store else { return }
                savedID = note.recordID.recordName
                let kind = note["kind"] as? String
                shelf = FamilyShelf.destinations.first { $0.key == kind } ?? .recent
                clearDraft()
                try await current.read(room)
              }
            }.disabled(
              preparing || !FamilyPolicy.valid(text: words, photo: photo, hasClip: clip != nil)
                || (!signature.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                  && FamilyPolicy.signature(signature) == nil)
            )
          }
        } footer: {
          if composing {
            Text(
              room.share == nil
                ? "Private to your iCloud account."
                : "Everyone with access to this room can see and save a copy.")
          }
        }
      }
    }.id(room.id)
      .alert(
        "Delete this memory from the room on all devices?",
        isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
        presenting: removing
      ) { record in
        Button("Delete", role: .destructive) {
          let current = store
          current.run { try await current.delete(record, in: room) }
        }
        Button("Cancel", role: .cancel) {}
      } message: { _ in
        Text(
          "Everyone in this room will lose access to this memory. Recently Deleted and personal backups cannot restore it. Copies already saved elsewhere will remain."
        )
      }
  }
  private var noteField: some View {
    TextField("Write a memory", text: $words, axis: .vertical).lineLimit(2...6)
  }
  private func attachments(_ room: FamilyRoom) -> some View {
    Group {
      if shelf == .audio { filePicker(room) }
      if shelf == .video { filmPicker(room) }
      photoPicker(room)
      if shelf != .video { filmPicker(room) }
      if shelf != .audio { filePicker(room) }
    }.disabled(preparing || photo != nil || clip != nil)
  }
  private func photoPicker(_ room: FamilyRoom) -> some View {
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
      } catch {
        if !Task.isCancelled { store.message = "That photo couldn’t be prepared." }
      }
    }
  }
  private func filmPicker(_ room: FamilyRoom) -> some View {
    PhotosPicker(selection: $movie, matching: .videos) { Text("Choose a film") }
      .task(id: movie) {
        guard let movie else { return }
        preparing = true
        defer { preparing = false }
        do {
          guard let file = try await movie.loadTransferable(type: FamilyClip.self) else {
            throw CocoaError(.fileReadCorruptFile)
          }
          guard !Task.isCancelled, store.selected?.id == room.id else { return }
          clip = file
        } catch {
          if !Task.isCancelled {
            self.movie = nil
            store.message = "Choose a playable film up to 50 MB."
          }
        }
      }
  }
  private func filePicker(_ room: FamilyRoom) -> some View {
    Button("Choose a recording or film from Files") { importing = true }
      .fileImporter(isPresented: $importing, allowedContentTypes: [.audio, .movie]) {
        result in
        guard case .success(let url) = result else { return }
        preparing = true
        let current = store
        Task {
          defer { preparing = false }
          do {
            let file = try await FamilyClip.copy(url)
            guard current === store, store.selected?.id == room.id else { return }
            clip = file
          } catch { current.message = "Choose playable audio or video up to 50 MB." }
        }
      }
  }
  private func photoReset() {
    photo = nil
    pick = nil
  }
}
