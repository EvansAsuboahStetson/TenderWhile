import ImageIO
import PhotosUI
import SwiftUI

@Observable @MainActor final class Companion {
  private let store: any ChairStore
  private(set) var room = RoomRecord()
  var chair: Chair { room.chair }
  var tray: Tray { room.tray }
  private(set) var unavailable = false
  private(set) var art = ChairArt.make(Chair())
  private(set) var closeArt: UIImage?
  private var scene: Together?
  private(set) var framed = false
  func stage(_ choice: Together?) {
    scene = choice
    var details = chair.details
    #if DEBUG && targetEnvironment(simulator)
      if CommandLine.arguments.contains("-chairQA")
        && CommandLine.arguments.contains("-togetherFilm")
      {
        details = Chair(name: "Mum", photo: Light.outlook[.dusk]?.pngData())
      }
    #endif
    framed = details.photo != nil
    closeArt = choice.map {
      ChairArt.make(
        details, empty: tray.empty, scene: $0, paper: chair.paperID != nil, sheet: chair.tableSheet)
    }
  }
  private let makeID: () -> UUID
  private let now: () -> Date
  init(
    store: any ChairStore, makeID: @escaping () -> UUID = UUID.init,
    now: @escaping () -> Date = Date.init
  ) {
    self.store = store
    self.makeID = makeID
    self.now = now
  }
  func leave(_ text: String, onTable: Bool) throws {
    var next = chair
    try next.leave(text, id: makeID(), at: now(), onTable: onTable)
    try save(next)
  }
  func bring(_ prints: [Data], onTable: Bool) throws {
    var next = chair
    try next.bring(prints, id: makeID(), at: now(), onTable: onTable)
    try save(next)
  }
  func display(_ id: UUID) throws {
    var next = chair
    try next.display(id)
    try save(next)
  }
  func removeSheet(_ id: UUID) throws {
    var next = chair
    next.removeSheet(id)
    try save(next)
  }
  func putAway() throws {
    var next = chair
    next.putAway()
    try save(next)
  }
  func remove(_ id: UUID) throws {
    var next = chair
    next.remove(id)
    try save(next)
  }
  func load() {
    do {
      let value = try store.room()
      if let bytes = value.chair.photo, UIImage(data: bytes) == nil {
        unavailable = true
        return
      }
      update(value)
    } catch { unavailable = true }
  }
  func save(_ value: Chair) throws {
    var next = room
    next.chair = value.normalized
    try commit(next)
  }
  func keep(_ note: StoneNote) throws {
    var next = room
    try next.keep(note, id: makeID(), at: now())
    try commit(next)
  }
  func changeTray(_ change: (inout Tray) -> Void) throws {
    var next = room
    change(&next.tray)
    try commit(next)
  }
  private func commit(_ next: RoomRecord) throws {
    guard !unavailable else { throw CocoaError(.fileReadUnknown) }
    try store.write(next)
    update(next)
  }
  private func update(_ value: RoomRecord) {
    unavailable = false
    if value.chair.details != chair.details || value.tray.empty != tray.empty
      || value.chair.tableSheet?.id != chair.tableSheet?.id
      || (value.chair.paperID == nil) != (chair.paperID == nil)
    {
      art = ChairArt.make(
        value.chair.details, empty: value.tray.empty, paper: value.chair.paperID != nil,
        sheet: value.chair.tableSheet)
      room = value
      stage(scene)
      return
    }
    room = value
  }
}

enum ChairPhoto {
  nonisolated static func thumbnail(_ bytes: Data) async throws -> Data {
    guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(
        source, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: 640,
        ] as CFDictionary), let jpeg = UIImage(cgImage: image).jpegData(compressionQuality: 0.88)
    else { throw CocoaError(.fileReadCorruptFile) }
    return jpeg
  }
}

struct ChairEditor: View {
  let model: Companion
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var draft: Chair
  @State private var naming = false
  @State private var pick: PhotosPickerItem?
  @State private var failed = false
  @State private var removing = false
  @State private var eraseAll = false
  @FocusState private var focus: Bool

  init(model: Companion) {
    self.model = model
    _draft = State(initialValue: model.chair.details)
  }

  var body: some View {
    NavigationStack {
      Form {
        if model.unavailable {
          Text("Your saved chair couldn’t be opened. Try again before making changes.")
          Button("Try again") {
            model.load()
            draft = model.chair.details
          }
        } else {
          Section {
            if naming || !model.chair.details.name.isEmpty {
              TextField("Name", text: $draft.name).focused($focus).autocorrectionDisabled()
                .submitLabel(.done)
                .onChange(of: draft.name) { _, value in draft.name = String(value.prefix(40)) }
              if !draft.name.isEmpty {
                Button("Remove name", role: .destructive) { draft.name = "" }
              }
            } else {
              Button("Give it a name") {
                naming = true
                focus = true
              }
            }
            if let data = draft.photo, let image = UIImage(data: data) {
              Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 142)
                .accessibilityLabel("Selected photograph")
            }
            let photoLabel = draft.photo == nil ? "Add a photograph" : "Change photograph"
            PhotosPicker(selection: $pick, matching: .images) { Text(photoLabel) }
            if pick != nil { ProgressView("Preparing photograph") }
            if draft.photo != nil {
              Button("Remove photograph", role: .destructive) { draft.photo = nil }
            }
            if model.chair.details == Chair() && !model.chair.isUnnamed
              && draft.normalized == Chair() && pick == nil
            {
              Button("Leave it unnamed") { save(.unnamed) }
            }
          } footer: {
            Text(
              "The name and a small copy of the photograph stay on this device. Removing the copy leaves the original in Photos."
            ).foregroundStyle(.primary)
          }
        }
        if model.chair.isUnnamed && !model.unavailable {
          Button("Reset unnamed choice") { removing = true }
        } else if model.chair.details != Chair() && !model.unavailable {
          Button("Remove saved details", role: .destructive) { removing = true }
        }
        if model.chair.hasKeepsakes && !model.unavailable {
          Button("Delete everything from this chair", role: .destructive) { eraseAll = true }
        }
        if failed {
          Text("That didn’t work. Your saved details haven’t changed.").foregroundStyle(.secondary)
        }
      }.scrollContentBackground(.hidden)
        .background(.ultraThinMaterial)
        .navigationTitle(
          model.chair == Chair() && !model.unavailable
            ? "Who is this chair for?" : "About this chair"
        )
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
          ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
              if draft.normalized == Chair() { removing = true } else { save(draft.normalized) }
            }
            .disabled(model.unavailable || pick != nil || draft.normalized == model.chair.details)
          }
        }
        .confirmationDialog(
          removalQuestion,
          isPresented: $removing,
          titleVisibility: .visible
        ) {
          Button(
            model.chair.isUnnamed ? "Reset choice" : "Remove saved details", role: .destructive
          ) { save(Chair()) }
          Button("Cancel", role: .cancel) {}
        }
    }
    .alert(
      "Permanently delete the name, photograph, collages, words and voice notes on this chair? Everything with the stone will stay.",
      isPresented: $eraseAll
    ) {
      Button("Delete everything", role: .destructive) { save(Chair(), erase: true) }
      Button("Cancel", role: .cancel) {}
    }
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
    .tint(.primary)
    .presentationDetents([.medium, .large])
    .task(id: pick) {
      guard let item = pick else { return }
      failed = false
      do {
        guard let data = try await item.loadTransferable(type: Data.self) else {
          throw CocoaError(.fileReadCorruptFile)
        }
        let photo = try await ChairPhoto.thumbnail(data)
        try Task.checkCancellation()
        draft.photo = photo
      } catch { if !Task.isCancelled { failed = true } }
      if !Task.isCancelled { pick = nil }
    }
  }
  private var removalQuestion: String {
    if model.chair.isUnnamed {
      return !model.chair.hasKeepsakes
        ? "Ask who this chair is for next time?"
        : "Reset the unnamed choice? Your saved memories and words will stay."
    }
    return !model.chair.hasKeepsakes
      ? "Remove the name and photograph from this device?"
      : "Remove the name and photograph? Your saved memories and words will stay here."
  }
  private func save(_ value: Chair, erase: Bool = false) {
    do {
      try model.save(erase ? Chair() : model.chair.withDetails(value))
      dismiss()
    } catch { failed = true }
  }
}

struct ChairTarget: View {
  let motion: SeatMotion?
  let together: Bool
  let paper: (() -> Void)?
  let tray: () -> Void
  let edit: () -> Void
  var body: some View {
    GeometryReader { proxy in
      let gaze = motion?.gaze ?? Gaze()
      let table = atan(((together ? 0.8125 : 0.884) - 0.5) / (0.84 * 0.94))
      let direction = table - gaze.yaw
      if abs(direction) < 0.54 {
        Button(action: tray) { Color.clear.contentShape(Rectangle()) }
          .buttonStyle(.plain).accessibilityLabel("Walnut tray")
          .frame(width: proxy.size.width * 0.2, height: 88)
          .position(
            x: proxy.size.width * (0.5 + 0.94 * tan(direction)),
            y: proxy.size.height
              * (0.5 + (((together ? 0.69 : 0.63) - 0.395) / 1.12 + gaze.pitch) * cos(table)
                / cos(direction))
          )
      }
      if let paper {
        let point = ChairArt.paperCenter(together)
        let bearing = atan((point.x / 1600 - 0.5) / (0.84 * 0.94))
        let ray = bearing - gaze.yaw
        if abs(ray) < 0.5 {
          Button(action: paper) { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain).accessibilityLabel("Open folded paper")
            .frame(width: 54, height: 44)
            .position(
              x: proxy.size.width * (0.5 + 0.94 * tan(ray)),
              y: proxy.size.height
                * (0.5 + ((point.y / 2400 - 0.395) / 1.12 + gaze.pitch) * cos(bearing) / cos(ray)))
        }
      }
      let angle = atan(((together ? 0.30 : 0.337) - 0.5) / (0.84 * 0.94))
      let ray = angle - gaze.yaw
      if abs(ray) < 0.63 {
        let x = 0.5 + 0.94 * tan(ray)
        let y = 0.5 + ((0.61 - 0.395) / 1.12 + gaze.pitch) * cos(angle) / cos(ray)
        Button(action: edit) { Color.clear.contentShape(Rectangle()) }
          .buttonStyle(.plain).accessibilityLabel("Second chair")
          .frame(width: proxy.size.width * 0.48, height: proxy.size.height * 0.23)
          .position(x: proxy.size.width * x, y: proxy.size.height * y)
      }
    }
  }
}
