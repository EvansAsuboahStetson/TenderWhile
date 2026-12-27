import ImageIO
import PhotosUI
import SwiftUI

@Observable @MainActor final class Companion {
  let store: ChairFile
  let reminder: DayReminder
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
    store: ChairFile, placeID: UUID, makeID: @escaping () -> UUID = UUID.init,
    now: @escaping () -> Date = Date.init
  ) {
    self.store = store
    self.reminder = DayReminder(place: placeID)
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
  func inscribe(_ text: String, sheet: UUID, index: Int) throws {
    var next = chair
    try next.inscribe(text, sheet: sheet, index: index)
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
  func place(_ item: Belonging) throws {
    var next = room
    try next.place(item)
    try commit(next)
  }
  func removeThing(_ id: UUID) throws {
    var next = room
    next.removeThing(id)
    try commit(next)
  }
  private func commit(_ next: RoomRecord) throws {
    guard !unavailable else { throw CocoaError(.fileReadUnknown) }
    try store.writeRecoverably(next)
    update(next)
  }
  private func update(_ value: RoomRecord) {
    unavailable = false
    if value.things != room.things || value.chair.details != chair.details
      || value.tray.empty != tray.empty
      || value.chair.tableSheet?.id != chair.tableSheet?.id
      || (value.chair.paperID == nil) != (chair.paperID == nil)
    {
      art = ChairArt.make(
        value.chair.details, empty: value.tray.empty, paper: value.chair.paperID != nil,
        sheet: value.chair.tableSheet, things: value.things)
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
  let habitat: Habitat
  let light: Illumination
  let still: Bool
  @State private var dayOpen = false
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

  init(model: Companion, habitat: Habitat, light: Illumination, still: Bool) {
    self.habitat = habitat
    self.light = light
    self.still = still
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
              Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 142).padding(4)
                .background(.white).printFinish()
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
        if !model.unavailable {
          Button {
            dayOpen = true
          } label: {
            Label("A day that matters", systemImage: "clock")
          }
        }
        if model.chair.isUnnamed && !model.unavailable {
          Button("Reset unnamed choice") { removing = true }
        } else if model.chair.details != Chair() && !model.unavailable {
          Button("Remove saved details", role: .destructive) { removing = true }
        }
        if (model.chair.hasKeepsakes || model.chair.day != nil) && !model.unavailable {
          Button("Delete everything from this chair", role: .destructive) { eraseAll = true }
        }
        if failed {
          Text("That didn’t work. Your saved details haven’t changed.").foregroundStyle(.secondary)
        }
      }.scrollContentBackground(.hidden)
        .background(.ultraThinMaterial)
        .navigationTitle(
          !model.chair.hasChosenSeat && !model.unavailable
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
    .fullScreenCover(isPresented: $dayOpen) {
      DayView(model: model, habitat: habitat, light: light, still: still)
    }
    .alert("Delete everything from this chair?", isPresented: $eraseAll) {
      Button("Cancel", role: .cancel) {}
      Button("Delete chair contents", role: .destructive) { save(Chair(), erase: true) }
    } message: {
      Text(model.chair.deletionWarning())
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
      if erase { model.reminder.cancel() }
      dismiss()
    } catch { failed = true }
  }
}

struct ChairTarget: View {
  let motion: SeatMotion?
  let scene: Together?
  let chair: Chair
  let things: [Belonging]
  let inspect: (Belonging) -> Void
  let telephone: (() -> Void)?
  let paper, tray, drawer, openChair, edit: () -> Void
  private var together: Bool { scene != nil }

  var body: some View {
    GeometryReader { proxy in
      let gaze = motion?.gaze ?? Gaze()
      let w = proxy.size.width
      let h = proxy.size.height
      let center = ChairArt.drawerCenter(together)
      let page = ChairArt.paperCenter(together)
      let folded = chair.paperID != nil
      let framed = scene == .morning
      let sheet = chair.tableSheet != nil
      Group {
        Color.clear.contentShape(Rectangle())
          .gesture(
            LongPressGesture().exclusively(before: TapGesture()).onEnded { action in
              switch action {
              case .first: edit()
              case .second: openChair()
              }
            }
          )
          .accessibilityElement()
          .accessibilityAddTraits(.isButton)
          .accessibilityLabel("Second chair").guideSpot(.second)
          .accessibilityHint(
            chair.hasChosenSeat ? "Open chair options. Touch and hold to edit." : "About this chair"
          )
          .accessibilityAction { openChair() }
          .accessibilityAction(named: "About this chair", edit)
          .frame(width: w * 0.41, height: h * 0.22)
          .position(project(together ? 456 : 540, 1464, gaze, proxy.size))
        if !together {
          ForEach(things.sorted { $0.restingPoint.y < $1.restingPoint.y }) { item in
            Button {
              inspect(item)
            } label: {
              Color.clear.contentShape(Rectangle())
            }
            .accessibilityLabel(item.title).accessibilityHint(
              "Read the story or edit this belonging"
            )
            .frame(
              width: max(44, w * item.displaySpan / 1344),
              height: max(44, h * item.displaySpan / 2688)
            )
            .position(project(item.objectCenter.x, item.objectCenter.y, gaze, proxy.size))
          }
        }
        if !together, let telephone {
          Button(action: telephone) {
            RotaryPhone().frame(width: w * 0.125, height: w * 0.084)
              .background(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 2).fill(
                  .linearGradient(
                    colors: [.brown, Color(red: 0.24, green: 0.10, blue: 0.03)], startPoint: .top,
                    endPoint: .bottom)
                )
                .frame(width: w * 0.16, height: w * 0.016).offset(y: 3).shadow(radius: 2, y: 3)
              }.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
          }.accessibilityLabel("Telephone").guideSpot(.phone).position(
            project(282, 823, gaze, proxy.size))
        }
        if chair.photo != nil {
          Button(action: drawer) { Color.clear.contentShape(Rectangle()) }
            .accessibilityLabel("Photograph")
            .accessibilityHint("Bring a memory or open the drawer")
            .frame(width: together ? 68 : 44, height: together ? 78 : 44)
            .position(
              project(
                together ? (framed ? 835 : 920) : 1236, together ? (framed ? 1510 : 1456) : 1460,
                gaze, proxy.size))
        }
        Button(action: tray) { Color.clear.contentShape(Rectangle()) }
          .accessibilityLabel("Walnut tray").guideSpot(.tray)
          .frame(width: together ? 74 : 46, height: 46)
          .position(
            project(
              together ? (sheet ? 1340 : 1300) : 1410, together ? (sheet ? 1580 : 1640) : 1498,
              gaze, proxy.size))
        Button(action: drawer) { Color.clear.contentShape(Rectangle()) }
          .accessibilityLabel("Open drawer").guideSpot(.drawer)
          .accessibilityHint("Bring a memory or revisit words and pictures")
          .frame(width: 86, height: 52)
          .anchorPreference(key: DrawerAnchor.self, value: .center) { $0 }
          .position(project(center.x, center.y, gaze, proxy.size))
        if !sheet {
          Button(action: paper) { Color.clear.contentShape(Rectangle()) }
            .accessibilityLabel(folded ? "Open folded paper" : "Blank paper").guideSpot(.paper)
            .accessibilityHint(folded ? "Read the letter" : "Leave some words")
            .frame(width: together ? 68 : 46, height: 44)
            .position(project(page.x, page.y, gaze, proxy.size))
        }
      }.buttonStyle(.plain)
    }
  }

  private func project(_ x: Double, _ y: Double, _ gaze: Gaze, _ size: CGSize) -> CGPoint {
    let u = x / 1600 - (together ? 0.039 * gaze.yaw : 0)
    let v = y / 2400 + (together ? 0.05 * gaze.pitch : 0)
    let angle = atan((u - 0.5) / (0.84 * 0.94))
    let ray = angle - gaze.yaw
    guard abs(ray) < 0.72 else { return CGPoint(x: -1000, y: -1000) }
    return CGPoint(
      x: size.width * (0.5 + 0.94 * tan(ray)),
      y: size.height * (0.5 + ((v - 0.395) / 1.12 + gaze.pitch) * cos(angle) / cos(ray)))
  }
}

struct EntranceTargets: View {
  let sit, hold, drawer: () -> Void
  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let layout = RoomLayout(width: size.width, height: size.height)
      let x = size.width / 2 - layout.side * 0.266
      Group {
        Button(action: sit) { Color.clear.contentShape(Rectangle()) }
          .accessibilityLabel("Your chair").guideSpot(.chair).accessibilityHint("Just sit")
          .frame(width: layout.side * 0.46, height: layout.side * 0.46)
          .position(x: size.width / 2 + layout.side * 0.11, y: layout.top + layout.side * 0.65)
        Button(action: hold) { Color.clear.contentShape(Rectangle()) }
          .accessibilityLabel("Hold the stone").guideSpot(.tray)
          .frame(width: 64, height: 44)
          .position(x: x, y: layout.top + layout.side * 0.62)
        Button(action: drawer) { Color.clear.contentShape(Rectangle()) }
          .accessibilityLabel("Open drawer").guideSpot(.drawer).accessibilityHint(
            "Bring a memory or revisit words and pictures"
          )
          .frame(width: 78, height: 52)
          .anchorPreference(key: DrawerAnchor.self, value: .center) { $0 }
          .position(x: x, y: layout.top + layout.side * 0.718)
      }.buttonStyle(.plain)
    }
  }
}
