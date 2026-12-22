import PhotosUI
import SwiftUI

struct Memories: View {
  let model: Companion
  let write: () -> Void
  let words: () -> Void
  let close: () -> Void
  @Binding var preparingPictures: Bool
  @Environment(\.scenePhase) private var phase
  @State private var picking = false
  @State private var picks: [PhotosPickerItem] = []
  @State private var prints: [Data] = []
  @State private var loading = false
  @State private var loadError = false
  @State private var failed = false
  @State private var selected: MemorySheet?
  @State private var deleting = false

  fileprivate static let grain: UIImage? = {
    guard let wood = UIImage(named: "Walnut")?.cgImage else { return nil }
    let width = Double(wood.width)
    return wood.cropping(
      to: CGRect(x: 0.23 * width, y: 0.32 * width, width: 0.52 * width, height: 0.32 * width)
    ).map { UIImage(cgImage: $0) }
  }()
  private var lining: some View {
    ZStack {
      Color(red: 0.18, green: 0.09, blue: 0.04)
      if let grain = Self.grain { Image(uiImage: grain).resizable() }
      LinearGradient(
        colors: [.black.opacity(0.60), .black.opacity(0.38), .black.opacity(0.70)],
        startPoint: .top, endPoint: .bottom)
    }.ignoresSafeArea()
  }
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          if prints.isEmpty && !loading {
            Button(action: write) {
              option("Written card", "Face down until you open it.", "envelope")
            }
          }
          Button {
            picking = true
          } label: {
            option(
              prints.isEmpty ? "Photo collage" : "Change pictures",
              "Choose 2–4 pictures in the order you want.", "photo.on.rectangle.angled")
          }.disabled(loading)
            .photosPicker(
              isPresented: $picking, selection: $picks, maxSelectionCount: 4,
              selectionBehavior: .ordered, matching: .images, preferredItemEncoding: .current)
          #if DEBUG && targetEnvironment(simulator)
            if CommandLine.arguments.contains("-chairQA")
              && CommandLine.arguments.contains("-memoryQA")
            {
              Button("Sample prints") {
                Task {
                  var copies: [Data] = []
                  for light in Light.allCases {
                    if let source = Light.outlook[light]?.jpegData(compressionQuality: 0.5),
                      let data = try? await ChairPhoto.thumbnail(source)
                    {
                      copies.append(data)
                    }
                  }
                  prints = copies
                }
              }
            }
          #endif
          if loading { ProgressView("Preparing prints…") }
          if loadError {
            Text("One of these pictures couldn’t be opened. Try choosing again.")
          }
          if !prints.isEmpty {
            PrintPreview(prints: prints)
            if prints.count == 1 { Text("Choose at least one more picture.") }
          }
          Text(
            "Anyone who opens the unlocked room can see face-up prints. Small copies stay on this device. Nothing is sent."
          )
          .font(.subheadline).foregroundStyle(.primary.opacity(0.89))
          if !prints.isEmpty {
            Button("Leave face up") { save { try model.bring(prints, onTable: true) } }
              .buttonStyle(.borderedProminent).tint(.brown).controlSize(.large)
              .disabled(prints.count < 2)
            Button("Keep in drawer") { save { try model.bring(prints, onTable: false) } }
              .disabled(prints.count < 2).frame(minHeight: 44)
          } else if model.chair.hasKeepsakes && !loading {
            Divider()
            Text("In the drawer").font(.system(.title2, design: .serif))
            if !model.chair.words.isEmpty {
              Button(action: words) {
                Label("Words I’ve left", systemImage: "envelope.open").frame(minHeight: 44)
              }
            }
            ForEach(model.chair.sheets) { sheet in
              Button {
                selected = sheet
              } label: {
                HStack(spacing: 14) {
                  Image(systemName: "photo.stack")
                  VStack(alignment: .leading, spacing: 4) {
                    Text(sheet.date, format: .dateTime.month().day().year().hour().minute())
                    Text(
                      "\(sheet.prints.count) prints · "
                        + (sheet.id == model.chair.tableSheet?.id
                          ? "On the table" : "In the drawer")
                    )
                    .font(.subheadline).foregroundStyle(.primary.opacity(0.89))
                  }
                  Spacer()
                  Image(systemName: "chevron.right").font(.caption)
                }.frame(minHeight: 50).contentShape(Rectangle())
              }.accessibilityIdentifier("savedCollage")
            }
          }
        }.padding(22).frame(maxWidth: .infinity, alignment: .leading)
      }
      .background(lining).toolbarBackground(.hidden, for: .navigationBar)
      .navigationTitle("Bring a memory").navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back") { close() } } }
      .navigationDestination(item: $selected) { sheet in
        ScrollView {
          VStack(spacing: 20) {
            PrintPreview(prints: sheet.prints)
            if sheet.id == model.chair.tableSheet?.id {
              Button("Put away") { save { try model.putAway() } }.frame(minHeight: 44)
            } else {
              Text("Face-up prints are visible to anyone who opens the unlocked room.")
              Button("Leave face up") { save { try model.display(sheet.id) } }.frame(minHeight: 44)
            }
            Button("Delete collage", role: .destructive) { deleting = true }.frame(minHeight: 44)
          }.padding(22)
        }
        .background(lining).toolbarBackground(.hidden, for: .navigationBar)
        .navigationTitle("Photo collage")
        .alert("Delete this collage from the room and drawer?", isPresented: $deleting) {
          Button("Cancel", role: .cancel) {}
          Button("Delete", role: .destructive) { save { try model.removeSheet(sheet.id) } }
        } message: {
          Text("The originals in Photos will stay.")
        }
      }
    }
    .tint(.primary)
    .clipShape(RoundedRectangle(cornerRadius: 16))
    .padding(12).padding(.bottom, 38)
    .overlay(alignment: .bottom) {
      Button(action: close) {
        Capsule().fill(
          LinearGradient(
            colors: [.brown, .yellow.opacity(0.65), .white, .brown], startPoint: .top,
            endPoint: .bottom)
        ).frame(width: 124, height: 10).shadow(radius: 4, y: 4)
          .frame(width: 160, height: 48).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityLabel("Close drawer")
    }
    .background {
      ZStack {
        Color.brown
        if let grain = Self.grain { Image(uiImage: grain).resizable() }
        LinearGradient(
          colors: [.black.opacity(0.15), .black.opacity(0.54)], startPoint: .top, endPoint: .bottom)
      }.clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(.orange.opacity(0.28)))
        .shadow(color: .black.opacity(0.55), radius: 18, y: 8)
    }
    .padding(.horizontal, 10)
    .environment(\.colorScheme, .dark)
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
    .alert("The collage couldn’t be saved or changed.", isPresented: $failed) {
      Button("Back", role: .cancel) {}
    }
    .onChange(of: picking || loading || !prints.isEmpty || !picks.isEmpty) { _, active in
      preparingPictures = active
    }
    .onDisappear { preparingPictures = false }
    .task(id: picks) {
      let batch = picks
      prints = []
      loading = !batch.isEmpty
      loadError = false
      do {
        var copies: [Data] = []
        for item in batch {
          guard let data = try await item.loadTransferable(type: Data.self) else {
            throw CocoaError(.fileReadUnknown)
          }
          try Task.checkCancellation()
          copies.append(try await ChairPhoto.thumbnail(data))
        }
        try Task.checkCancellation()
        prints = copies
      } catch {
        guard !Task.isCancelled else { return }
        loadError = true
      }
      loading = false
    }
  }

  private func option(_ title: String, _ detail: String, _ icon: String) -> some View {
    HStack(spacing: 16) {
      Image(systemName: icon).font(.title2).frame(width: 32)
      VStack(alignment: .leading, spacing: 6) {
        Text(title).font(.system(.title3, design: .serif))
        Text(detail).font(.subheadline).foregroundStyle(.primary.opacity(0.89))
      }
      Spacer()
    }.multilineTextAlignment(.leading).padding(16)
      .foregroundStyle(Color(red: 0.22, green: 0.11, blue: 0.055)).background {
        Stationery().environment(\.colorScheme, .light)
      }
  }

  private func save(_ change: () throws -> Void) {
    do {
      try change()
      close()
    } catch { failed = true }
  }
}

private struct PrintPreview: View {
  let prints: [Data]
  var body: some View {
    HStack(spacing: 6) {
      ForEach(prints.indices, id: \.self) { i in
        if let image = UIImage(data: prints[i]) {
          Color.clear.aspectRatio(1.10, contentMode: .fit)
            .overlay { Image(uiImage: image).resizable().scaledToFill() }.clipped()
            .accessibilityElement()
            .accessibilityLabel("Print \(i+1) of \(prints.count)")
        }
      }
    }.padding(10).background(Color(red: 1, green: 0.94, blue: 0.82))
      .shadow(color: .black.opacity(0.2), radius: 6, y: 3).privacySensitive()
  }
}

/// Follow the same pinhole projection and near-layer parallax as the room shader.
struct TablePrints: View {
  let sheet: MemorySheet
  let together: Bool
  let motion: SeatMotion?
  let reduced: Bool
  @Binding var opened: Int?
  private func origin(_ index: Int, _ gaze: Gaze) -> UnitPoint? {
    let r = ChairArt.sheetRect(together: together, count: sheet.prints.count)
    let dx = r.width * ((Double(index) + 0.5) / Double(sheet.prints.count) - 0.5)
    let u = (r.midX + dx) / 1600 - (together ? 0.039 * gaze.yaw : 0)
    let v = (r.midY - dx * 0.042) / 2400 + (together ? 0.05 * gaze.pitch : 0)
    let angle = atan((u - 0.5) / (0.84 * 0.94))
    let ray = angle - gaze.yaw
    guard abs(ray) < 0.51 else { return nil }
    return UnitPoint(
      x: 0.5 + 0.94 * tan(ray),
      y: 0.5 + ((v - 0.395) / 1.12 + gaze.pitch) * cos(angle) / cos(ray))
  }

  var body: some View {
    GeometryReader { proxy in
      let gaze = motion?.gaze ?? Gaze()
      let rect = ChairArt.sheetRect(together: together, count: sheet.prints.count)
      let step = rect.width / CGFloat(sheet.prints.count)
      let w = proxy.size.width
      let h = proxy.size.height
      ForEach(sheet.prints.indices, id: \.self) { index in
        if let center = origin(index, gaze) {
          Button {
            opened = index
          } label: {
            Color.clear.contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Open print \(index+1) of \(sheet.prints.count)")
          .accessibilityIdentifier("tablePrint\(index)")
          .frame(width: w * step / 1600 / 0.84, height: 44)
          .position(x: w * center.x, y: h * center.y)
          .accessibilityHidden(opened != nil)
        }
      }
      if let opened, sheet.prints.indices.contains(opened),
        let photo = UIImage(data: sheet.prints[opened])
      {
        Color.black.opacity(0.46).onTapGesture { self.opened = nil }.accessibilityHidden(true)
        Button {
          self.opened = nil
        } label: {
          Image(uiImage: photo).resizable().scaledToFit()
            .padding(12).padding(.bottom, 14)
            .background(Color(red: 1, green: 0.94, blue: 0.82))
            .shadow(color: .black.opacity(0.5), radius: 22, y: 14)
        }.buttonStyle(.plain).privacySensitive()
          .accessibilityLabel("Return print \(opened+1) to the sheet")
          .accessibilityAction(.escape) { self.opened = nil }
          .frame(width: w * 0.87, height: h * 0.76)
          .position(x: w / 2, y: h / 2)
          .transition(
            reduced
              ? .identity
              : .scale(scale: 0.12, anchor: origin(opened, gaze) ?? .center).combined(
                with: .opacity))
      }
    }
    .animation(reduced ? nil : .easeInOut(duration: 0.46), value: opened)
    .ignoresSafeArea()
  }
}

/// Resolve the actual pull in the room's coordinates, including head movement and safe areas.
struct DrawerAnchor: PreferenceKey {
  static var defaultValue: Anchor<CGPoint>? { nil }
  static func reduce(value: inout Anchor<CGPoint>?, nextValue: () -> Anchor<CGPoint>?) {
    value = nextValue() ?? value
  }
}

/// Room and hardware share a single camera transform, including during the return.
nonisolated struct DrawerLean: ViewModifier, Animatable {
  var progress: Double
  let entrance: Bool
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }
  func body(content: Content) -> some View {
    let lean = DrawerTravel(progress: progress).lean
    content.scaleEffect(
      1 + 0.24 * lean, anchor: UnitPoint(x: entrance ? 0.18 : 0.87, y: entrance ? 0.61 : 0.84))
  }
}

/// The cabinet lip stays fixed. Only the exposed length and the front move.
/// The interactive archive is presented separately from the physical drawer.
nonisolated struct CabinetDrawer: View, Animatable {
  var progress: Double
  let width: CGFloat
  let dark: Bool
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  @MainActor var body: some View {
    let slide = DrawerTravel(progress: progress).slide
    let height = width * 0.37
    let depth = width * 0.56 * slide
    let front = width * (1 + 0.12 * slide)
    ZStack(alignment: .top) {
      if slide > 0 {
        RoundedRectangle(cornerRadius: width * 0.035)
          .fill(.black.opacity(0.88)).frame(width: width, height: height)
        Canvas { context, size in
          let inset = (size.width - width) / 2
          var rails = Path()
          rails.move(to: CGPoint(x: inset, y: 0))
          rails.addLine(to: CGPoint(x: size.width - inset, y: 0))
          rails.addLine(to: CGPoint(x: size.width, y: depth))
          rails.addLine(to: CGPoint(x: 0, y: depth))
          rails.closeSubpath()
          context.clip(to: rails)
          context.fill(rails, with: .color(Color(red: 0.28, green: 0.12, blue: 0.05)))
          let card = CGRect(
            x: size.width * 0.16, y: depth - width * 0.43, width: size.width * 0.68,
            height: width * 0.38)
          context.fill(Path(card), with: .color(Color(red: 0.96, green: 0.84, blue: 0.67)))
          context.stroke(rails, with: .color(.brown), lineWidth: width * 0.10)
          context.fill(
            rails,
            with: .linearGradient(
              Gradient(colors: [.black.opacity(0.94), .black.opacity(0.12)]), startPoint: .zero,
              endPoint: CGPoint(x: 0, y: width * 0.44)))
        }.frame(width: front, height: depth)
        RoundedRectangle(cornerRadius: width * 0.035)
          .fill(Color.brown)
          .frame(width: front, height: height)
          .overlay {
            if let grain = Memories.grain {
              Image(uiImage: grain).resizable().clipShape(
                RoundedRectangle(cornerRadius: width * 0.035))
            }
          }
          .overlay {
            Capsule().fill(
              LinearGradient(
                colors: [.brown, Color(red: 1, green: 0.91, blue: 0.62), .brown], startPoint: .top,
                endPoint: .bottom)
            )
            .frame(width: front * 0.64, height: height * 0.26).shadow(
              color: .black, radius: 2, y: 2)
          }
          .overlay(
            RoundedRectangle(cornerRadius: width * 0.035).stroke(.black.opacity(0.65), lineWidth: 1)
          )
          .shadow(color: .black.opacity(0.68), radius: width * 0.06, y: width * 0.07)
          .offset(y: depth)
      }
    }
    .frame(width: width, height: height, alignment: .top)
    .brightness(dark ? -0.12 : 0)
    .opacity(min(1, slide * 16))
  }
}
