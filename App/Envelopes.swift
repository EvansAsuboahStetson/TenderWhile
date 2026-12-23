import SwiftUI

@MainActor @Observable final class Envelopes {
  let file: ChairFile
  let place: UUID
  private(set) var items: [Envelope] = []
  var visible: Envelope? {
    items.first { $0.state == .sealed } ?? items.first { $0.state == .kept }
  }
  var opened: Moment?
  var failed = false
  init(file: ChairFile, place: UUID) {
    self.file = file
    self.place = place
  }
  func refresh() {
    do { items = try file.envelopes() } catch { failed = true }
  }
  func open(_ item: Envelope) {
    do {
      let value = try file.moment(item.id)
      guard value.place == place else {
        failed = true
        return
      }
      opened = value
    } catch { failed = true }
  }
  func finish(_ state: Envelope.State?) {
    guard let opened else { return }
    do {
      if let state { try file.move(opened.id, to: state) } else { try file.removeMoment(opened.id) }
      self.opened = nil
      refresh()
    } catch { failed = true }
  }
}

private struct Flap: Shape {
  func path(in r: CGRect) -> Path {
    Path { path in
      path.move(to: .zero)
      path.addLine(to: CGPoint(x: r.midX, y: r.height * 0.65))
      path.addLine(to: CGPoint(x: r.maxX, y: 0))
      path.closeSubpath()
    }
  }
}

struct ClosedEnvelope: View {
  var body: some View {
    ZStack {
      LinearGradient(
        colors: [
          Color(red: 0.78, green: 0.62, blue: 0.43), Color(red: 1, green: 0.91, blue: 0.74),
        ], startPoint: .top, endPoint: .bottom)
      Flap().stroke(.brown.opacity(0.65), lineWidth: 0.65).rotationEffect(.degrees(180))
      Flap().fill(
        LinearGradient(
          colors: [
            Color(red: 1, green: 0.96, blue: 0.84), Color(red: 0.90, green: 0.78, blue: 0.6),
          ], startPoint: .topLeading, endPoint: .bottomTrailing)
      ).shadow(color: .black.opacity(0.45), radius: 1, y: 1)
      GeometryReader { proxy in
        Circle().fill(
          RadialGradient(
            colors: [
              Color(red: 0.71, green: 0.28, blue: 0.16), Color(red: 0.35, green: 0.08, blue: 0.04),
            ], center: .topLeading, startRadius: 0, endRadius: proxy.size.width * 0.22)
        )
        .overlay(Circle().stroke(.orange.opacity(0.46), lineWidth: 0.6).padding(1.2))
        .frame(width: proxy.size.width * 0.18)
        .position(x: proxy.size.width * 0.5, y: proxy.size.height * 0.60)
      }
    }.aspectRatio(1.53, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 2)).shadow(
      color: .black.opacity(0.55), radius: 3, y: 2
    ).rotationEffect(.degrees(-6)).accessibilityHidden(true)
  }
}

struct EnvelopeButton: View {
  let mail: Envelopes
  var body: some View {
    if let item = mail.visible {
      Button {
        mail.open(item)
      } label: {
        ClosedEnvelope().frame(width: 46, height: 32).frame(width: 54, height: 48).contentShape(
          Rectangle())
      }.buttonStyle(.plain).accessibilityLabel("Open envelope")
    }
  }
}

struct EnvelopeShelf: View {
  let mail: Envelopes
  var body: some View {
    if !mail.items.isEmpty {
      Text("You would have loved this").font(.system(.title2, design: .serif))
      ForEach(mail.items) { item in
        Button {
          mail.open(item)
        } label: {
          HStack {
            ClosedEnvelope().frame(width: 46, height: 36)
            VStack(alignment: .leading) {
              Text(item.date.formatted(date: .abbreviated, time: .shortened))
              Text(
                item.state == .sealed
                  ? "Closed envelope" : item.state == .kept ? "Kept close" : "In the drawer"
              ).font(.caption).foregroundStyle(.secondary)
            }
          }.frame(minHeight: 48)
        }.accessibilityHint("Open envelope")
      }
      Divider()
    }
  }
}

struct OpenMoment: View {
  let item: Moment
  @Bindable var mail: Envelopes
  let still: Bool
  @Environment(\.scenePhase) private var phase
  @State private var reveal = false
  @State private var removing = false
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 24) {
          Text(item.date.formatted(date: .abbreviated, time: .shortened)).font(.subheadline)
            .foregroundStyle(.secondary)
          Group {
            switch item.content {
            case .thought(let text):
              Text(verbatim: text).font(.system(.title3, design: .serif)).lineSpacing(6).frame(
                maxWidth: .infinity, alignment: .leading
              ).padding(24)
            case .photo(let bytes):
              if let image = UIImage(data: bytes) {
                Image(uiImage: image).resizable().scaledToFit().accessibilityLabel("Photograph")
                  .padding(12)
              } else {
                Text("This picture couldn’t be opened.").padding()
              }
            }
          }.foregroundStyle(.black.opacity(0.82)).background {
            Stationery().environment(\.colorScheme, .light)
          }
          .rotationEffect(.degrees(still ? 0 : -1))
          .offset(y: reveal ? 0 : 34).opacity(reveal ? 1 : 0)
          .privacySensitive()
          Button("Keep close") { mail.finish(.kept) }.buttonStyle(.borderedProminent).tint(.brown)
            .controlSize(.large)
          Button("Put away in drawer") { mail.finish(.drawer) }.frame(minHeight: 44)
          Button("Delete envelope", role: .destructive) { removing = true }.frame(minHeight: 44)
        }.padding(22)
      }.frame(maxWidth: .infinity)
        .background(
          LinearGradient(
            colors: [Color(red: 0.21, green: 0.15, blue: 0.1), .black], startPoint: .top,
            endPoint: .bottom
          ).ignoresSafeArea()
        )
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Close") { mail.opened = nil } }
        }
        .alert(
          "Delete this envelope and its contents from this place?", isPresented: $removing
        ) {
          Button("Delete", role: .destructive) { mail.finish(nil) }
          Button("Cancel", role: .cancel) {}
        }
        .alert("Couldn’t update the envelope.", isPresented: $mail.failed) {
          Button("OK", role: .cancel) {}
        }
    }.preferredColorScheme(.dark).tint(.white)
      .onAppear { withAnimation(still ? nil : .easeOut(duration: 0.55)) { reveal = true } }
      .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
      .onChange(of: phase) { _, next in if next == .background { mail.opened = nil } }
  }
}
