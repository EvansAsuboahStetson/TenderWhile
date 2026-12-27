import AVFoundation
import PhotosUI
import SwiftUI

struct ThingsPanel: Identifiable {
  let id = UUID()
  var item: Belonging?
  var firstVisit = false
}

struct TheirThings: View {
  let model: Companion
  let panel: ThingsPanel
  let habitat: Habitat
  let illumination: Illumination
  @Environment(\.dismiss) private var dismiss
  @State private var draft: Belonging?
  @State private var selection: PhotosPickerItem?
  @State private var camera = false
  @State private var photo: BelongingPhoto?
  @State private var loading = false
  @State private var error: String?
  @State private var request: Task<Void, Never>?

  private var available: Belonging.Spot? {
    Belonging.Spot.allCases.first { spot in !model.room.things.contains { $0.spot == spot } }
  }

  var body: some View {
    NavigationStack {
      List {
        if !model.room.things.isEmpty {
          Section("In this room") {
            ForEach(model.room.things) { item in
              Button {
                draft = item
              } label: {
                HStack(spacing: 16) {
                  thumbnail(item).frame(width: 48, height: 48)
                  VStack(alignment: .leading) {
                    Text(item.title).font(.headline)
                    Text(item.surface?.rawValue ?? "Custom position").font(
                      .subheadline
                    ).foregroundStyle(.secondary)
                  }
                  Spacer()
                  Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                }
              }.foregroundStyle(.primary)
            }
          }
        }
        if let spot = available {
          Section {
            PhotosPicker(selection: $selection, matching: .images) {
              Label("Choose a photo", systemImage: "photo")
            }
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
              Button("Take a photo", systemImage: "camera") {
                Task {
                  if await AVCaptureDevice.requestAccess(for: .video) {
                    camera = true
                  } else {
                    error = "Allow camera access in Settings or choose a photo instead."
                  }
                }
              }
            }
            if loading { ProgressView("Finding the object…") }
          } header: {
            Text(panel.firstVisit ? "Bring something meaningful" : "Add a belonging")
          } footer: {
            if panel.firstVisit {
              Text("Place a watch or a favourite cup by your chair. Add a story if you like.")
            }
            Text("Choose a clear photo of one object. Background removal happens on this device.")
          }.disabled(loading)
          Section("Choose a keepsake") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 12)], spacing: 12) {
              ForEach(Belonging.Keepsake.allCases, id: \.self) { kind in
                let item = Belonging(spot: spot, source: .keepsake(kind))
                Button {
                  draft = item
                } label: {
                  VStack(spacing: 10) {
                    thumbnail(item).frame(height: 62)
                    Text(kind.rawValue).font(.system(.body, design: .serif))
                  }.frame(maxWidth: .infinity, minHeight: 108).padding(8)
                    .background(Color.brown.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
                }.buttonStyle(.plain)
              }
            }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
          }.disabled(loading)
        } else {
          Text("Every spot is taken. Remove a belonging to make room for another.")
        }
        Text("Sit in the indoor chair to see your belongings. Tap one to read its story.")
          .font(.footnote).foregroundStyle(.secondary)
      }
      .navigationTitle(panel.firstVisit ? "Give it a place" : "Their Things")
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
      .onAppear { if let item = panel.item { draft = item } }
      .onChange(of: selection) { _, choice in
        if let choice { prepare { try await choice.loadTransferable(type: Data.self) } }
      }
      .fullScreenCover(isPresented: $camera) {
        BelongingCamera { data in
          camera = false
          if let data { prepare { data } }
        }.ignoresSafeArea()
      }
      .sheet(
        item: $draft,
        onDismiss: {
          photo = nil
          if panel.item != nil || (panel.firstVisit && !model.room.things.isEmpty) { dismiss() }
        }
      ) { item in
        ThingEditor(
          model: model, habitat: habitat, illumination: illumination,
          original: item, photo: photo, item: item)
      }
      .alert(
        "Couldn’t add a photo",
        isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })
      ) {
        Button("OK") { error = nil }
      } message: {
        Text(error ?? "")
      }
    }.tint(.brown).onDisappear { request?.cancel() }
  }

  @ViewBuilder private func thumbnail(_ item: Belonging) -> some View {
    if let image = item.picture {
      Image(uiImage: image).resizable().scaledToFit().accessibilityHidden(true)
    }
  }

  private func prepare(_ load: @escaping @MainActor () async throws -> Data?) {
    guard let spot = available else { return }
    loading = true
    request = Task {
      defer {
        loading = false
        selection = nil
      }
      do {
        guard let bytes = try await load() else { throw CocoaError(.fileReadCorruptFile) }
        let result = try await Task.detached(priority: .userInitiated) {
          try BelongingPhoto.prepare(bytes)
        }.value
        guard !Task.isCancelled else { return }
        photo = result
        draft = Belonging(spot: spot, source: .photo(result.cutout ?? result.original))
      } catch {
        if !Task.isCancelled { self.error = "Please try a different photo." }
      }
    }
  }
}

private struct ThingEditor: View {
  let model: Companion
  let habitat: Habitat
  let illumination: Illumination
  let original: Belonging
  let photo: BelongingPhoto?
  @State var item: Belonging
  @State private var before = false
  @State private var preview: UIImage?
  @State private var backdrop: UIImage?
  @GestureState private var translation: CGSize?
  private let previewSize = CGSize(width: 280, height: 400)
  @State private var removing = false
  @State private var failed = false
  @State private var audio = WeatherAudio()
  @Environment(\.dismiss) private var dismiss
  @State private var closer = false
  @State private var snap = true
  private var movingItem: Belonging {
    guard let translation else { return item }
    return dragged(translation)
  }

  private func dragged(_ delta: CGSize) -> Belonging {
    let moved = item.translated(by: delta, in: previewSize)
    return snap ? moved.settling(nearby: others) : moved
  }
  private var existing: Bool { model.room.things.contains { $0.id == item.id } }
  private var others: [Belonging] { model.room.things.filter { $0.id != item.id } }
  private var visual: Belonging {
    var value = item
    // Size, colour and angle of the 3D models are shader inputs.
    if value.dimensional {
      value.scale = 1
      value.tint = .clay
      value.rotation = nil
    }
    value.name = ""
    value.story = ""
    return value
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          roomPreview
          if let photo {
            if let cutout = photo.cutout {
              Toggle(
                "Remove background",
                isOn: Binding(
                  get: { item.source == .photo(cutout) },
                  set: {
                    item.source = .photo($0 ? cutout : photo.original)
                    before = false
                  }))
            } else {
              Text(
                "We couldn’t separate the object. Save the full photo or cancel and try a different one."
              )
              .font(.footnote)
            }
          }
          if existing { details }
          placement
          if !existing { details }
          if existing {
            Button("Remove belonging", role: .destructive) { removing = true }
              .frame(maxWidth: .infinity, minHeight: 46)
          }
        }.padding()
      }
      .scrollDismissesKeyboard(.interactively)
      .navigationTitle(existing ? original.title : "Place a belonging")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button(existing ? "Save" : "Place") {
            do {
              try model.place(item)
              dismiss()
            } catch { failed = true }
          }.disabled(!item.valid || preview == nil)
        }
      }
      .confirmationDialog(
        "Move this belonging and its story to Recently Deleted?",
        isPresented: $removing, titleVisibility: .visible
      ) {
        Button("Move to Recently Deleted", role: .destructive) {
          do {
            try model.removeThing(item.id)
            dismiss()
          } catch { failed = true }
        }
      }
      .alert("Couldn’t save the change. Your room is unchanged.", isPresented: $failed) {
        Button("OK", role: .cancel) {}
      }
    }
    .interactiveDismissDisabled(item != original)
  }

  private var roomPreview: some View {
    VStack(spacing: 12) {
      Atmosphere(
        scene: nil, returning: false, fromSeat: false, framed: model.chair.photo != nil,
        weather: nil, weatherAudio: audio, habitat: habitat,
        things: before ? model.room.things : others + [movingItem],
        furniture: before ? model.art : (translation == nil ? preview : backdrop) ?? model.art,
        closeArt: nil, motion: nil, light: illumination.light, stone: false, walkStart: nil,
        seated: true, ambience: .paused, illumination: illumination
      )
      .frame(width: previewSize.width, height: previewSize.height)
      .overlay {
        if !before && !closer { dragLayer }
      }
      .scaleEffect(
        closer ? 2.2 : 1,
        anchor: UnitPoint(
          x: 0.5 + (item.objectCenter.x / 1600 - 0.5) / 0.84,
          y: 0.5 + (item.objectCenter.y / 2400 - 0.395) / 1.12)
      )
      .clipShape(RoundedRectangle(cornerRadius: 20))
      .accessibilityHidden(true)
      .overlay(alignment: .topTrailing) {
        Button {
          closer.toggle()
        } label: {
          Image(systemName: closer ? "minus.magnifyingglass" : "plus.magnifyingglass")
            .frame(width: 44, height: 44).background(.regularMaterial, in: Circle())
        }.accessibilityLabel(closer ? "Show room" : "Look closer").padding(6)
      }
      if !before && !closer {
        Text("Drag in the room to move your belonging.").font(.footnote)
        surfaceControls
        if item.position != nil || item.rotation != nil {
          Button("Reset to " + item.spot.rawValue) {
            item.position = nil
            item.attachment = nil
            item.rotation = nil
          }
          .frame(minHeight: 44)
        }
      }
      Picker("Room preview", selection: $before) {
        Text("Before").tag(true)
        Text("After").tag(false)
      }.pickerStyle(.segmented)
    }.frame(maxWidth: .infinity)
      .onChange(of: item.rotation) { _, _ in before = false }
      .onChange(of: item.scale) { _, _ in before = false }
      .onChange(of: item.tint) { _, _ in before = false }
      .task(id: visual) {
        before = false
        if backdrop == nil {
          backdrop = ChairArt.make(
            model.chair.details, empty: model.tray.empty, paper: model.chair.paperID != nil,
            sheet: model.chair.tableSheet, things: others)
        }
        if !item.dimensional {
          try? await Task.sleep(for: .milliseconds(28))
        } else if item.position == nil {
          try? await Task.sleep(for: .milliseconds(85))
        }
        guard !Task.isCancelled else { return }
        if item.dimensional
          && (item.surface == .chair || item.surface == .rug || item.surface == nil)
        {
          preview = backdrop
          return
        }
        preview = ChairArt.make(
          model.chair.details, empty: model.tray.empty, paper: model.chair.paperID != nil,
          sheet: model.chair.tableSheet, things: others + [item])
      }
  }

  @ViewBuilder private var surfaceControls: some View {
    Toggle(isOn: $snap) {
      VStack(alignment: .leading, spacing: 3) {
        Text("Snap to surfaces")
        Text(movingItem.surface?.rawValue ?? "Free placement")
          .font(.footnote).foregroundStyle(.secondary)
      }
    }
    HStack {
      Image(systemName: "rotate.3d").accessibilityHidden(true)
      Slider(
        value: Binding(get: { item.angle }, set: { item.rotation = $0 }),
        in: item.rotationRange, step: 1
      )
      .accessibilityLabel("Rotation")
      .accessibilityValue("\(Int(item.angle)) degrees")
      Text("\(Int(item.angle))°").monospacedDigit().font(.footnote)
        .frame(minWidth: 46, alignment: .trailing).accessibilityHidden(true)
    }
  }

  // Keep the room texture still during a drag. Only the small image follows the finger.
  private var dragLayer: some View {
    ZStack {
      Color.clear
      if translation != nil, !item.dimensional {
        let moved = movingItem
        let image = moved.dragPreview()
        Image(uiImage: image).resizable()
          .frame(
            width: image.size.width * previewSize.width / 1344,
            height: image.size.height * previewSize.height / 2688
          )
          .position(
            x: previewSize.width * (0.5 + (moved.restingPoint.x - 800) / 1344),
            y: previewSize.height * (0.5 + (moved.restingPoint.y - 948) / 2688))
      }
    }
    .frame(width: previewSize.width, height: previewSize.height).clipShape(
      RoundedRectangle(cornerRadius: 20)
    )
    .contentShape(Rectangle())
    .highPriorityGesture(
      DragGesture(minimumDistance: 3)
        .updating($translation) { value, state, _ in state = value.translation }
        .onEnded { value in
          let placed = dragged(value.translation)
          if snap, let surface = placed.surface, surface != item.surface {
            UISelectionFeedbackGenerator().selectionChanged()
          }
          item = placed
        }
    )
  }

  @ViewBuilder private var placement: some View {
    HStack {
      Text(item.position == nil ? "Spot" : "Starting spot")
      Spacer()
      Picker("Spot", selection: $item.spot) {
        ForEach(Belonging.Spot.allCases, id: \.self) { spot in
          if !others.contains(where: { $0.spot == spot }) { Text(spot.rawValue).tag(spot) }
        }
      }.labelsHidden().onChange(of: item.spot) { _, _ in
        item.position = nil
        item.offset = 0
        item.attachment = nil
      }
    }
    if case .keepsake = item.source {
      HStack {
        Text("Colour")
        Spacer()
        Circle().fill(Color(uiColor: item.tint.color)).frame(width: 18, height: 18)
        Picker("Colour", selection: $item.tint) {
          ForEach(Belonging.Tint.allCases, id: \.self) { tint in
            Text(tint.rawValue).tag(tint)
          }
        }.pickerStyle(.menu)
      }
    }
    VStack(alignment: .leading) {
      Text("Size")
      Slider(value: $item.scale, in: 0.65...1.2, step: 0.05).accessibilityLabel("Size")
      Text("Left to right")
      Slider(
        value: Binding(
          get: { item.restingPoint.x },
          set: { item.move(to: CGPoint(x: $0, y: item.restingPoint.y)) }),
        in: Belonging.Position.horizontal
      ).accessibilityLabel("Left to right")
      Text("Top to bottom")
      Slider(
        value: Binding(
          get: { item.restingPoint.y },
          set: { item.move(to: CGPoint(x: item.restingPoint.x, y: $0)) }),
        in: Belonging.Position.vertical
      ).accessibilityLabel("Top to bottom")
    }
  }

  private var details: some View {
    VStack(alignment: .leading, spacing: 10) {
      TextField("Name (optional)", text: $item.name).textFieldStyle(.roundedBorder)
      if item.name.count > 60 { Text("Use up to 60 characters.").foregroundStyle(.red) }
      Text("The story").font(.headline)
      TextField("What do you remember?", text: $item.story, axis: .vertical)
        .lineLimit(3...20).textFieldStyle(.roundedBorder)
      if item.story.count > 2000 { Text("Use up to 2,000 characters.").foregroundStyle(.red) }
    }
  }
}
