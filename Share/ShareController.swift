import ImageIO
import SwiftUI
import UniformTypeIdentifiers

final class ShareController: UIViewController {
  private let share = ShareDraft()
  override func viewDidLoad() {
    super.viewDidLoad()
    overrideUserInterfaceStyle = .dark
    let host = UIHostingController(
      rootView: ShareView(
        draft: share,
        finish: { [weak self] saved in
          guard let self else { return }
          if saved {
            extensionContext?.completeRequest(returningItems: nil)
          } else {
            extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
          }
        }))
    addChild(host)
    host.view.frame = view.bounds
    host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(host.view)
    host.didMove(toParent: self)
    guard !share.places.isEmpty else { return }
    guard let inputs = extensionContext?.inputItems as? [NSExtensionItem], inputs.count == 1,
      let input = inputs.first
    else {
      share.failed = true
      return
    }
    let attachments = input.attachments ?? []
    guard attachments.count <= 1 else {
      share.failed = true
      return
    }
    if let provider = attachments.first {
      share.load(provider)
    } else if let text = input.attributedContentText?.string {
      share.prepare(.thought(text))
    } else {
      share.failed = true
    }
  }
}

@MainActor @Observable private final class ShareDraft {
  var failed = false
  var places = (try? MomentHandoff.choices()) ?? []
  var content: Moment.Content?
  var saving = false
  var saveError = false

  func prepare(_ item: Moment.Content?) {
    guard let item, item.valid else {
      failed = true
      return
    }
    content = item
  }

  private var source: NSItemProvider?
  private func loadInline(_ type: String) {
    // Some hosts (including the screenshot editor) only vend inline content.
    source?.loadItem(forTypeIdentifier: type, options: nil) { object, _ in
      let bytes: Data?
      if let image = object as? UIImage {
        bytes = Self.fit(image)
      } else if let url = object as? URL {
        bytes = Self.picture(url)
      } else if let data = object as? Data,
        let source = CGImageSourceCreateWithData(data as CFData, nil)
      {
        bytes = Self.thumbnail(source)
      } else {
        bytes = nil
      }
      Task { @MainActor in self.prepare(bytes.map(Moment.Content.photo)) }
    }
  }
  nonisolated private static func fit(_ image: UIImage) -> Data? {
    let size = image.size
    guard size.width > 0, size.height > 0 else { return nil }
    for limit: CGFloat in [1800, 1280, 900] {
      let scale = min(image.scale, limit / max(size.width, size.height))
      let bounds = CGRect(x: 0, y: 0, width: size.width * scale, height: size.height * scale)
      let format = UIGraphicsImageRendererFormat()
      format.scale = 1
      let copy = UIGraphicsImageRenderer(size: bounds.size, format: format).image { _ in
        image.draw(in: bounds)
      }
      if let data = copy.jpegData(compressionQuality: 0.84), data.count <= Moment.maxBytes {
        return data
      }
    }
    return nil
  }
  func load(_ provider: NSItemProvider) {
    source = provider
    if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
      let type =
        provider.registeredTypeIdentifiers.first { UTType($0)?.conforms(to: .image) == true }
        ?? UTType.image.identifier
      provider.loadFileRepresentation(forTypeIdentifier: type) { [weak self] url, _ in
        if let url, let data = Self.picture(url) {
          Task { @MainActor in self?.prepare(.photo(data)) }
        } else {
          Task { @MainActor in self?.loadInline(type) }
        }
      }
    } else if provider.hasItemConformingToTypeIdentifier(UTType.text.identifier) {
      provider.loadItem(forTypeIdentifier: UTType.text.identifier, options: nil) { object, _ in
        let text =
          (object as? String) ?? (object as? NSAttributedString)?.string
          ?? (object as? Data).flatMap { String(data: $0, encoding: .utf8) }
        Task { @MainActor in self.prepare(text.map(Moment.Content.thought)) }
      }
    } else {
      failed = true
    }
  }

  // Read the temporary file only inside the provider callback. Re-encode pixels
  // into a new JPEG without source metadata, filenames or location.
  nonisolated private static func picture(_ url: URL) -> Data? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return thumbnail(source)
  }
  nonisolated private static func thumbnail(_ source: CGImageSource) -> Data? {
    for size in [1800, 1280, 900] {
      let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: size,
      ]
      guard let frame = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
      else { return nil }
      if let data = UIImage(cgImage: frame).jpegData(compressionQuality: 0.84),
        data.count <= Moment.maxBytes
      {
        return data
      }
    }
    return nil
  }
}

private struct ShareView: View {
  @State private var concealed = false
  @State private var finishLater = false
  let draft: ShareDraft
  let finish: (Bool) -> Void
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 22) {
          Image(systemName: "envelope").font(.largeTitle).foregroundStyle(.orange.opacity(0.82))
            .accessibilityHidden(true)
          if draft.places.isEmpty || draft.saveError {
            Text("Sharing is unavailable. Check Privacy in TenderWhile. Nothing was saved.")
          } else if draft.failed {
            Text("Choose one photo, screenshot or thought of up to 1,000 characters.")
          } else if let content = draft.content {
            Text(draft.places.count == 1 ? "You would have loved this" : "Which place?").font(
              .system(.title, design: .serif))
            switch content {
            case .thought(let text): Text(text).lineLimit(5).privacySensitive()
            case .photo(let data):
              if let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 180).padding(6)
                  .background(.white).rotationEffect(.degrees(-2)).accessibilityLabel(
                    "Selected picture"
                  ).privacySensitive()
              }
            }
            Button {
              finishLater.toggle()
            } label: {
              Label(
                "Finish in TenderWhile",
                systemImage: finishLater ? "checkmark.circle.fill" : "circle"
              )
              .frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityValue(finishLater ? "On" : "Off")
            Text(
              finishLater
                ? "Add words or record your voice in the room before sealing."
                : "A closed envelope, saved on this iPhone. Nothing is sent."
            ).font(.subheadline)
              .foregroundStyle(.secondary)
            ForEach(draft.places) { place in
              Button {
                guard !draft.saving else { return }
                draft.saving = true
                do {
                  var moment = Moment(id: UUID(), place: place.id, date: Date(), content: content)
                  moment.unfinished = finishLater ? true : nil
                  try MomentHandoff.deliver(moment, to: place)
                  finish(true)
                } catch { draft.saveError = true }
              } label: {
                Text(draft.places.count == 1 ? "Leave in \(place.label)" : place.label)
                  .frame(maxWidth: .infinity, minHeight: 48).padding(.horizontal, 6).background(
                    .white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
              }.disabled(draft.saving).privacySensitive()
            }
          } else {
            ProgressView("Preparing…")
          }
        }.multilineTextAlignment(.center).padding(24)
      }.frame(maxWidth: .infinity).background(
        LinearGradient(
          colors: [Color(red: 0.19, green: 0.14, blue: 0.10), .black], startPoint: .top,
          endPoint: .bottom
        ).ignoresSafeArea()
      )
      .navigationTitle("TenderWhile").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { finish(false) } }
      }
    }
    // A UIKit-hosted extension has no SwiftUI app scene of its own.
    .onReceive(NotificationCenter.default.publisher(for: .NSExtensionHostWillResignActive)) { _ in
      concealed = true
      draft.places = []
    }
    .onReceive(NotificationCenter.default.publisher(for: .NSExtensionHostDidBecomeActive)) { _ in
      draft.places = (try? MomentHandoff.choices()) ?? []
      concealed = false
    }
    .accessibilityHidden(concealed)
    .overlay { if concealed { Color.black.ignoresSafeArea() } }
    .tint(.white).environment(\.colorScheme, .dark).preferredColorScheme(.dark)
  }
}
