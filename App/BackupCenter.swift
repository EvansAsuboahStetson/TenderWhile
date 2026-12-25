import SwiftUI
import UniformTypeIdentifiers

// This replaces the visit while active so room callbacks cannot write during recovery.
struct BackupCenter: View {
  let places: Places
  private enum Page { case home, create, unlock, review }
  private enum Picker: Identifiable {
    case save(URL)
    case open
    var id: String { if case .save = self { "save" } else { "open" } }
  }

  @Environment(\.scenePhase) private var phase
  @State private var page = Page.home
  @State private var password = ""
  @State private var repeated = ""
  @State private var selection: URL?
  @State private var preview: BackupPreview?
  @State private var currentPlaces: [UUID]?
  @State private var picker: Picker?
  @State private var confirming = false
  @State private var progress: String?
  @State private var message: String?
  @State private var lastExport: Date?
  @State private var interrupted = false
  @FocusState private var editing: Bool

  private var replacementWarning: String {
    guard let currentPlaces, let manifest = preview?.manifest else {
      return "The current places could not be compared with this backup."
    }
    let missing = manifest.placesMissingFromBackup(current: currentPlaces)
    if missing == 0 { return "Changes made after this backup will be lost." }
    if missing == 1 { return "One current place is missing from this backup and will be removed." }
    return "\(missing) current places are missing from this backup and will be removed."
  }

  private var title: String {
    switch page {
    case .home: "Backup & Restore"
    case .create: "Create backup"
    case .unlock: "Open backup"
    case .review: "Review backup"
    }
  }

  var body: some View {
    NavigationStack {
      Form {
        if let message {
          Section { Text(message).accessibilityLabel(message) }
        }
        switch page {
        case .home: home
        case .create, .unlock: credentials
        case .review:
          if let preview { review(preview.manifest) }
        }
      }
      .scrollDismissesKeyboard(.interactively)
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(page == .home ? "Done" : "Cancel") {
            guard progress == nil else { return }
            if page == .home {
              reset()
              places.managingBackups = false
              places.load()
            } else {
              reset()
            }
          }
        }
      }
      .disabled(progress != nil)
      .accessibilityHidden(progress != nil)
      .overlay {
        if let progress {
          ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            ProgressView(progress).accessibilityAddTraits(.isModal).padding(24).background(
              .regularMaterial, in: RoundedRectangle(cornerRadius: 18))
          }
        }
      }
      .sheet(
        item: $picker,
        onDismiss: {
          if page == .create && progress == nil { reset() }
        }
      ) { choice in
        switch choice {
        case .save(let url):
          BackupPicker(export: url) { selected in
            picker = nil
            guard selected != nil else {
              reset("Save canceled. No new backup was recorded.")
              return
            }
            let date = Date()
            do {
              try places.root.recordExport(date)
              lastExport = date
              reset("Backup saved to Files. Keep the password somewhere safe.")
            } catch { reset("Backup saved. The date couldn’t be recorded on this iPhone.") }
          }
        case .open:
          BackupPicker(export: nil) { url in
            picker = nil
            if let url { choose(url) }
          }
        }
      }
      .alert("Replace all places on this iPhone?", isPresented: $confirming) {
        Button("Cancel", role: .cancel) {}
        Button("Replace all places", role: .destructive) { restore() }
      } message: {
        Text(
          "\(replacementWarning) Restoring replaces all personal places and clears Recently Deleted. This cannot be undone. Save a separate backup first to keep current memories."
        )
      }
    }
    .preferredColorScheme(.dark)
    .tint(Color(red: 1, green: 0.76, blue: 0.51))
    .onAppear { lastExport = places.root.lastExport() }
    .onChange(of: phase) { _, value in
      if value == .background {
        editing = false
        password = ""
        repeated = ""
        confirming = false
        if progress != nil { interrupted = true } else if picker == nil && page != .home { reset() }
      }
    }
  }

  @ViewBuilder private var home: some View {
    Section {
      Label("Keep a copy of your memories", systemImage: "lock.shield")
        .font(.title3.weight(.medium))
      Text(
        "Save personal places, belongings, letters, photos, recordings and settings in one password-protected file. Choose a location outside this iPhone to protect against loss."
      )
      .foregroundStyle(.secondary)
      #if FAMILY_CONNECTIONS
        Text("Family rooms stay in iCloud and are excluded from this backup.")
      #endif
      if let lastExport {
        Text(
          "Last saved from this iPhone: \(lastExport.formatted(date: .abbreviated, time: .shortened))"
        )
        .font(.footnote)
        Text(
          "This date records a past export. To check the file, choose Restore from Files, then Check backup. You can finish without restoring."
        ).font(.footnote)
      } else {
        Text("No backup recorded on this iPhone.").font(.footnote)
      }
    }
    Section {
      Button {
        message = nil
        page = .create
      } label: {
        Label("Create backup", systemImage: "square.and.arrow.up")
      }.disabled(places.blocked).accessibilityIdentifier("backup.create")
      Button {
        message = nil
        picker = .open
      } label: {
        Label("Restore from Files", systemImage: "square.and.arrow.down")
      }.accessibilityIdentifier("backup.restore")
    } footer: {
      Text(
        "Backups are manual. Music library tracks are saved as references and may need reconnecting. Recently Deleted and privacy settings are excluded."
      )
    }
  }

  @ViewBuilder private var credentials: some View {
    let creating = page == .create
    Section {
      SecureField(creating ? "New password" : "Backup password", text: $password)
        .accessibilityIdentifier("backup.password")
      if creating {
        SecureField("Repeat password", text: $repeated).accessibilityIdentifier("backup.repeat")
      }
    } header: {
      Text(
        creating ? "Use at least 15 characters" : "Enter the password used to create this backup")
    } footer: {
      if creating {
        Text(
          "Use several unrelated words. TenderWhile can’t recover a forgotten password. Store it separately from the backup."
        )
        if !repeated.isEmpty && password != repeated { Text("The passwords don’t match.") }
      } else {
        Text("Checking the backup won’t change your places.")
      }
    }
    .textInputAutocapitalization(.never).autocorrectionDisabled().focused($editing)
    Section {
      Button(creating ? "Choose save location" : "Check backup") {
        if creating { create() } else { check() }
      }
      .disabled(creating ? !BackupPassword.accepts(password, repeated: repeated) : password.isEmpty)
      .accessibilityIdentifier("backup.submit")
    }
  }

  @ViewBuilder private func review(_ manifest: BackupManifest) -> some View {
    Section("Before you restore") {
      Label(replacementWarning, systemImage: "exclamationmark.triangle")
        .accessibilityIdentifier("backup.impact")
      Text("Recently Deleted will be cleared. Family rooms and app lock settings stay unchanged.")
      Button("Finish checking without restoring") {
        reset("Backup checked. Your places are unchanged.")
      }.accessibilityIdentifier("backup.checkOnly")
    }
    Section("Verified backup") {
      LabeledContent(
        "Created", value: manifest.created.formatted(date: .abbreviated, time: .shortened))
      LabeledContent("App version", value: manifest.appVersion)
      LabeledContent("Personal places", value: String(manifest.places.count))
      LabeledContent(
        "Imported audio files", value: String(manifest.entries.filter { $0.kind == .audio }.count))
      LabeledContent(
        "Saved room records", value: String(manifest.entries.filter { $0.kind == .room }.count))
      LabeledContent(
        "Envelopes", value: String(manifest.entries.filter { $0.kind == .envelope }.count))
      LabeledContent(
        "Saved data",
        value: ByteCountFormatter.string(
          fromByteCount: Int64(manifest.payloadBytes), countStyle: .file))
      if manifest.entries.allSatisfy({ ![.room, .envelope, .sleeve].contains($0.kind) }) {
        Text("This backup has no saved memories. Restoring it will remove your current memories.")
      }
    }
    Section {
      Button("Restore this backup", role: .destructive) { confirming = true }
        .accessibilityIdentifier("backup.replace")
    } footer: {
      Text(
        "Restoring replaces every place, including Just me. Existing reminders will be cleared. You can set them again after restoring."
      )
    }
  }

  private func reset(_ notice: String? = nil) {
    page = .home
    password = ""
    repeated = ""
    preview = nil
    currentPlaces = nil
    selection = nil
    message = notice
    try? places.root.clearTransfer()
  }

  private func work<T: Sendable>(
    _ label: String, operation: @escaping @Sendable (ChairFile) throws -> T,
    completion: @escaping (Result<T, Error>) -> Void
  ) {
    guard progress == nil else { return }
    editing = false
    interrupted = false
    message = nil
    progress = label
    let root = places.root
    Task {
      let result = await Task.detached(priority: .userInitiated) { try operation(root) }.result
      progress = nil
      completion(result)
    }
  }

  private func create() {
    let pass = password
    let version =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1"
    password = ""
    repeated = ""
    work("Creating and checking backup…") { store in
      let url = try store.newExportURL()
      _ = try store.exportBackup(to: url, password: pass, appVersion: version)
      return url
    } completion: { result in
      guard !interrupted else {
        reset("Save interrupted. Please try again.")
        return
      }
      switch result {
      case .success(let url): picker = .save(url)
      case .failure(let error):
        reset(problem(error, fallback: "Couldn’t create a backup. Check free space and try again."))
      }
    }
  }

  private func choose(_ url: URL) {
    work("Opening file…") {
      try $0.importForPreview(url)
    } completion: { result in
      guard !interrupted else {
        reset()
        return
      }
      switch result {
      case .success(let local):
        selection = local
        page = .unlock
      case .failure:
        reset("Couldn’t open this file. Choose a TenderWhile backup available in Files.")
      }
    }
  }

  private func check() {
    guard let url = selection else { return }
    let pass = password
    work("Checking every saved file…") { store in
      let checked = try store.validateBackup(at: url, password: pass)
      return (checked, try? store.places().ids)
    } completion: { result in
      guard !interrupted else {
        reset()
        return
      }
      switch result {
      case .success(let verified):
        preview = verified.0
        currentPlaces = verified.1
        page = .review
      case .failure(let error):
        password = ""
        message = problem(
          error, fallback: "Check your password or try another backup. The file may be damaged.")
      }
    }
  }

  private func restore() {
    guard let url = selection, let verified = preview, !password.isEmpty else { return }
    let pass = password
    password = ""
    let previous = currentPlaces ?? places.book.ids
    work("Restoring your places…") { store in
      try store.restoreBackup(at: url, password: pass, confirming: verified)
    } completion: { result in
      switch result {
      case .success:
        for id in Set(previous + verified.manifest.places) { DayReminder(place: id).cancel() }
        places.blocked = false
        do {
          try places.root.syncShares(collect: true)
          reset("Your places were restored. Tap Done to return.")
        } catch {
          reset("Your places were restored. Some shared items are still waiting for delivery.")
        }
      case .failure(let error):
        reset(
          problem(error, fallback: "Couldn’t finish restoring. Tap Done to reopen your places."))
      }
    }
  }

  private func problem(_ error: Error, fallback: String) -> String {
    switch error {
    case BackupManifest.Failure.unsupportedVersion:
      return "This backup uses a different format. Check for an updated version of TenderWhile."
    case BackupError.tooLarge, BackupManifest.Failure.tooLarge:
      return "This backup exceeds the supported size."
    case CocoaError.fileWriteOutOfSpace:
      return "Free up some space on this iPhone and try again."
    default: return fallback
    }
  }
}

private struct BackupPicker: UIViewControllerRepresentable {
  let export: URL?
  let finish: (URL?) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(finish) }
  func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
    let picker: UIDocumentPickerViewController
    if let export {
      picker = UIDocumentPickerViewController(forExporting: [export], asCopy: true)
    } else {
      let type = UTType(exportedAs: "com.evansasuboah.tenderwhile.backup", conformingTo: .data)
      picker = UIDocumentPickerViewController(forOpeningContentTypes: [type], asCopy: false)
    }
    picker.delegate = context.coordinator
    picker.allowsMultipleSelection = false
    return picker
  }
  func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

  final class Coordinator: NSObject, UIDocumentPickerDelegate {
    let finish: (URL?) -> Void
    init(_ finish: @escaping (URL?) -> Void) { self.finish = finish }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish(nil) }
    func documentPicker(
      _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
    ) {
      finish(urls.first)
    }
  }
}
