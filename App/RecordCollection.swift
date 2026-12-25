import MediaPlayer
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct RecordCollection: View {
  @Bindable var player: OurSongs
  let still: Bool
  let illumination: Illumination
  @Environment(\.dismiss) private var dismiss
  @State private var picking = false
  @State private var library = false
  @State private var sleeve: RoomSong?
  @State private var removing = false
  @State private var arrived = false
  private var song: RoomSong { player.current }
  private let gold = Color(red: 0.95, green: 0.78, blue: 0.54)
  private var canRemove: Bool { song.source != .instrumental || song != .included }
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 18) {
          Button(action: toggle) {
            Turntable(
              player: player, still: still, warmth: illumination.lamp, sun: illumination.sun
            )
            .shadow(color: .black.opacity(0.68), radius: 14, y: 13)
            .rotation3DEffect(.degrees(arrived ? 0 : 48), axis: (x: 1, y: 0, z: 0))
            .scaleEffect(arrived ? 1 : 0.72)
          }.buttonStyle(.plain).accessibilityLabel(player.playing ? "Lift needle" : "Lower needle")
            .padding(.vertical, 8)
          VStack(spacing: 6) {
            Text(song.title).font(.system(.title2, design: .serif)).multilineTextAlignment(.center)
            HStack(spacing: 8) {
              Text(song.origin)
              if player.playing || player.offset > 0 {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                  let elapsed = Int(max(0, player.time))
                  Text(String(format: "%d:%02d", elapsed / 60, elapsed % 60)).monospacedDigit()
                    .accessibilityLabel("Elapsed time")
                }
              }
            }.foregroundStyle(.secondary).font(.subheadline)
          }
          HStack(spacing: 26) {
            Button {
              sleeve = song
            } label: {
              Image(systemName: "rectangle.portrait.on.rectangle.portrait").frame(
                width: 44, height: 44)
            }.accessibilityLabel("Open sleeve").disabled(!player.ready)
            Button(action: toggle) {
              Image(systemName: player.playing ? "pause.fill" : "play.fill").font(.title3)
                .foregroundStyle(.black).frame(width: 58, height: 58).background(gold, in: Circle())
            }.accessibilityLabel(player.playing ? "Pause record" : "Play record")
            Button {
              player.stop()
            } label: {
              Image(systemName: "stop.fill").frame(width: 44, height: 44)
            }.accessibilityLabel("Stop record").disabled(!player.playing && player.offset == 0)
          }
          Button {
            sleeve = song
          } label: {
            Text(
              song.note.isEmpty && song.photo == nil
                ? "Leave a memory on the sleeve" : "Turn the sleeve over"
            ).font(.subheadline)
          }.disabled(!player.ready)
          Divider().padding(.vertical, 4)
          HStack {
            Text("Your records").font(.system(.title3, design: .serif))
            Spacer()
            if player.importing {
              ProgressView()
            } else {
              Menu {
                Button("Audio or voice recording", systemImage: "folder") { picking = true }
                Button("Downloaded Apple Music", systemImage: "music.note") { chooseMusic() }
              } label: {
                Label("Add", systemImage: "plus").padding(.horizontal, 14).frame(minHeight: 44)
                  .background(.white.opacity(0.09), in: Capsule())
              }.accessibilityLabel("Add a record").disabled(!player.ready)
            }
          }
          ForEach(player.records) { record in
            Button {
              player.select(record)
            } label: {
              HStack(spacing: 12) {
                ZStack {
                  Circle().fill(
                    .linearGradient(
                      colors: [.black, Color(white: 0.27), .black], startPoint: .leading,
                      endPoint: .trailing)
                  ).overlay(Circle().stroke(.white.opacity(0.26)))
                  Circle().fill(gold).frame(width: 15, height: 15)
                  Circle().fill(.black).frame(width: 3, height: 3)
                }.frame(width: 40, height: 40)
                Text(record.title).multilineTextAlignment(.leading).foregroundStyle(.white)
                Spacer()
                if record.id == song.id {
                  Image(systemName: player.playing ? "waveform" : "checkmark")
                }
              }.frame(minHeight: 46).contentShape(Rectangle())
            }.accessibilityAddTraits(record.id == song.id ? .isSelected : [])
          }
          if canRemove {
            Button(
              song.source == .instrumental ? "Clear this sleeve" : "Remove this record",
              role: .destructive
            ) { removing = true }.font(.subheadline).padding(.top, 12)
          }
          Text(
            "Audio files and voice recordings are copied into this place. Downloaded Music songs play through Apple’s player at their usual volume. Nothing starts when you add a record."
          ).font(.footnote).foregroundStyle(.secondary).frame(
            maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, 23).padding(.bottom, 28)
      }.background(
        RadialGradient(
          colors: [
            Color(red: 0.31, green: 0.18, blue: 0.1), Color(red: 0.076, green: 0.058, blue: 0.05),
          ], center: .topLeading, startRadius: 0, endRadius: 540
        ).ignoresSafeArea()
      )
      .navigationTitle("Our Songs").navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
    .tint(gold).preferredColorScheme(.dark)
    .privacySensitive()
    .onAppear { withAnimation(still ? nil : .easeOut(duration: 0.68)) { arrived = true } }
    .sheet(item: $sleeve) { record in SongSleeve(player: player, song: record) }
    .fileImporter(isPresented: $picking, allowedContentTypes: [.audio]) { result in
      switch result {
      case .success(let url): Task { await player.addFile(url) }
      case .failure: player.issue = "The audio file couldn’t be opened."
      }
    }
    .sheet(isPresented: $library) {
      MusicSelection { item in
        library = false
        if let item { player.addLibrary(item) }
      }
    }
    .alert(
      "Our Songs",
      isPresented: Binding(get: { player.issue != nil }, set: { if !$0 { player.issue = nil } })
    ) {
      Button("OK") { player.issue = nil }
    } message: {
      Text(player.issue ?? "")
    }
    .confirmationDialog(
      song.source == .instrumental
        ? "Delete the note and picture on this sleeve?"
        : "Remove this record and its sleeve from this place?", isPresented: $removing,
      titleVisibility: .visible
    ) {
      Button("Delete", role: .destructive) { player.remove() }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(
        "The saved note, picture and any imported copy move to Recently Deleted. The original audio stays where it came from."
      )
    }
  }
  private func toggle() {
    if !still { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    player.toggle(still: still)
  }
  private func chooseMusic() {
    MPMediaLibrary.requestAuthorization { status in
      Task { @MainActor in
        if status == .authorized {
          library = true
        } else {
          player.issue = "Music access is off. You can still add an audio file or voice recording."
        }
      }
    }
  }
}

extension RoomSong {
  fileprivate var origin: String {
    switch source {
    case .file: return "From Files"
    case .library: return "Apple Music"
    case .instrumental: return "Tenderwhile  ·  Original piano"
    }
  }
}

private struct SongSleeve: View {
  let player: OurSongs
  @State var song: RoomSong
  @State private var image: PhotosPickerItem?
  @State private var busy = false
  @State private var failed = false
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          TextField("Record title", text: $song.title).font(.system(.title2, design: .serif))
          if let bytes = song.photo, let photo = UIImage(data: bytes) {
            Image(uiImage: photo).resizable().scaledToFit().frame(maxHeight: 240).padding(7)
              .background(.white).printFinish().shadow(radius: 4, y: 3).rotationEffect(.degrees(-2))
          }
          HStack {
            let photoLabel = song.photo == nil ? "Add a picture" : "Change picture"
            PhotosPicker(selection: $image, matching: .images) {
              Label(photoLabel, systemImage: "photo")
            }
            if song.photo != nil {
              Spacer()
              Button("Remove") {
                song.photo = nil
                image = nil
              }
            }
            if busy { ProgressView() }
          }.font(.subheadline).disabled(busy)
          Divider()
          TextField(
            "What does this song bring back?", text: $song.note,
            prompt: Text("What does this song bring back?").foregroundColor(.black.opacity(0.64)),
            axis: .vertical
          ).font(
            .system(.body, design: .serif)
          ).lineSpacing(7).lineLimit(8...36)
          if !song.valid {
            Text(
              "Give the record a title up to 120 characters and keep the note within 4,000 characters."
            ).font(.footnote)
          }
        }.padding(23).background(Color(red: 0.94, green: 0.88, blue: 0.77)).foregroundStyle(.black)
          .tint(.brown).environment(\.colorScheme, .light).padding(18)
      }.background(Color(red: 0.14, green: 0.088, blue: 0.058).ignoresSafeArea())
        .navigationTitle("On the sleeve").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
          ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
              do {
                try player.save(song)
                dismiss()
              } catch { failed = true }
            }.disabled(!song.valid || busy)
          }
        }
    }.preferredColorScheme(.dark)
      .interactiveDismissDisabled()
      .task(id: image) {
        guard let image else { return }
        busy = true
        defer { busy = false }
        do {
          guard let data = try await image.loadTransferable(type: Data.self) else {
            throw CocoaError(.fileReadCorruptFile)
          }
          song.photo = try await ChairPhoto.thumbnail(data)
        } catch { failed = true }
      }
      .alert("The sleeve couldn’t be saved. Please try again.", isPresented: $failed) {
        Button("OK") {}
      }
  }
}

private struct MusicSelection: UIViewControllerRepresentable {
  let selected: (MPMediaItem?) -> Void
  @MainActor final class Coordinator: NSObject, @preconcurrency MPMediaPickerControllerDelegate {
    let parent: MusicSelection
    init(_ parent: MusicSelection) { self.parent = parent }
    func mediaPickerDidCancel(_ mediaPicker: MPMediaPickerController) { parent.selected(nil) }
    func mediaPicker(
      _ mediaPicker: MPMediaPickerController,
      didPickMediaItems mediaItemCollection: MPMediaItemCollection
    ) { parent.selected(mediaItemCollection.items.first) }
  }
  func makeCoordinator() -> Coordinator { Coordinator(self) }
  func makeUIViewController(context: Context) -> MPMediaPickerController {
    let picker = MPMediaPickerController(mediaTypes: .music)
    picker.delegate = context.coordinator
    picker.showsCloudItems = false
    picker.allowsPickingMultipleItems = false
    return picker
  }
  func updateUIViewController(_ view: MPMediaPickerController, context: Context) {}
}
