import PhotosUI
import SwiftUI

struct Memories: View {
  let model: Companion
  let write: () -> Void
  let words: () -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var picking = false
  @State private var picks: [PhotosPickerItem] = []
  @State private var prints: [Data] = []
  @State private var loading = false
  @State private var loadError = false
  @State private var failed = false
  @State private var selected: MemorySheet?
  @State private var deleting = false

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
          .font(.subheadline).foregroundStyle(.secondary)
          if !prints.isEmpty {
            Button("Leave face up") { save { try model.bring(prints, onTable: true) } }
              .buttonStyle(.borderedProminent).tint(.brown).controlSize(.large)
              .disabled(prints.count < 2)
            Button("Keep in drawer") { save { try model.bring(prints, onTable: false) } }
              .disabled(prints.count < 2).frame(minHeight: 44)
          } else if model.chair.hasKeepsakes && !loading {
            Divider()
            Text("In this room").font(.system(.title2, design: .serif))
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
                    .font(.subheadline).foregroundStyle(.secondary)
                  }
                  Spacer()
                  Image(systemName: "chevron.right").font(.caption)
                }.frame(minHeight: 50).contentShape(Rectangle())
              }.accessibilityIdentifier("savedCollage")
            }
          }
        }.padding(22).frame(maxWidth: .infinity, alignment: .leading)
      }
      .navigationTitle("Bring a memory").navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back") { dismiss() } } }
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
    .presentationBackground(.thinMaterial)
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
    .alert("The collage couldn’t be saved or changed.", isPresented: $failed) {
      Button("Back", role: .cancel) {}
    }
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
        Text(detail).font(.subheadline).foregroundStyle(.secondary)
      }
      Spacer()
    }.multilineTextAlignment(.leading).padding(16)
      .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
  }

  private func save(_ change: () throws -> Void) {
    do {
      try change()
      dismiss()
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
