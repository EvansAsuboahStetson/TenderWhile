import SwiftUI

@MainActor @Observable final class Envelopes {
  let file: ChairFile
  let place: UUID
  private(set) var items: [Envelope] = []
  var visible: Envelope? {
    items.first { $0.state == .sealed } ?? items.first { $0.state == .kept }
  }
  var editing = false
  var opened: Moment? { didSet { editing = opened?.unfinished == true } }
  var failed = false
  init(file: ChairFile, place: UUID) {
    self.file = file
    self.place = place
  }
  func refresh() {
    do { items = try file.envelopes() } catch { failed = true }
  }
  private let reader = EnvelopeReader()
  @ObservationIgnored private var opening: Task<Void, Never>?

  func cancelOpen() {
    opening?.cancel()
    opening = nil
  }

  func open(_ item: Envelope) {
    cancelOpen()
    opening = Task { [weak self, reader, file, place] in
      do {
        let value = try await reader.read(item, in: file, place: place)
        guard !Task.isCancelled, let self, items.contains(item), opened == nil else { return }
        opened = value
      } catch {
        if !Task.isCancelled { self?.failed = true }
      }
    }
  }
  func finish(_ state: Envelope.State?) {
    guard let opened else { return }
    do {
      if let state {
        try file.move(opened.id, to: state)
      } else {
        try file.recycleMoment(opened.id)
      }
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
  var addressedTo: String = ""
  var released = false
  var raised = false
  var breeze = false
  var insert: Moment?
  var lifting = false
  var body: some View {
    ZStack {
      LinearGradient(
        colors: [
          Color(red: 0.78, green: 0.62, blue: 0.43), Color(red: 1, green: 0.91, blue: 0.74),
        ], startPoint: .top, endPoint: .bottom)
      Flap().fill(
        LinearGradient(
          colors: [
            Color(red: 0.95, green: 0.82, blue: 0.63), Color(red: 0.89, green: 0.72, blue: 0.51),
          ], startPoint: .topLeading, endPoint: .bottomTrailing)
      )
      .overlay(Flap().stroke(.brown.opacity(0.48), lineWidth: 0.8))
      .rotationEffect(.degrees(180))
      if insert != nil {
        Stationery().environment(\.colorScheme, .light).opacity(0.27).blendMode(.multiply).clipped()
      }
      Flap().fill(
        LinearGradient(
          colors: [
            Color(red: 1, green: 0.96, blue: 0.84), Color(red: 0.90, green: 0.78, blue: 0.6),
          ], startPoint: .topLeading, endPoint: .bottomTrailing)
      ).shadow(color: .black.opacity(0.45), radius: 1, y: 1)
        .rotation3DEffect(
          .degrees(raised ? 176 : 0), axis: (1, 0, 0), anchor: .top, perspective: 0.36)
      if let insert, raised {
        GeometryReader { proxy in
          MomentPaper(item: insert, words: nil, compact: true)
            .frame(width: proxy.size.width * 0.90)
            .frame(height: proxy.size.height, alignment: .top)
            .offset(y: lifting ? proxy.size.height * 0.38 : proxy.size.height)
            .frame(maxWidth: .infinity)
            .clipped()
            .offset(y: -proxy.size.height)
        }
      }
      GeometryReader { proxy in
        if !addressedTo.isEmpty {
          Text(verbatim: addressedTo).font(
            .custom("SnellRoundhand-Bold", size: proxy.size.width * 0.102)
          )
          .foregroundStyle(Color(red: 0.24, green: 0.13, blue: 0.08))
          .lineLimit(1).minimumScaleFactor(0.42)
          .frame(width: proxy.size.width * 0.78)
          .position(x: proxy.size.width * 0.5, y: proxy.size.height * 0.22)
          .opacity(raised ? 0 : 1)
        }
        Circle().fill(
          RadialGradient(
            colors: [
              Color(red: 0.71, green: 0.28, blue: 0.16), Color(red: 0.35, green: 0.08, blue: 0.04),
            ], center: .topLeading, startRadius: 0, endRadius: proxy.size.width * 0.22)
        )
        .overlay(Circle().stroke(.orange.opacity(0.46), lineWidth: 0.6).padding(1.2))
        .frame(width: proxy.size.width * 0.18)
        .overlay {
          Image(systemName: "leaf").resizable().scaledToFit().foregroundStyle(.orange.opacity(0.45))
            .padding(proxy.size.width * 0.043)
        }
        .shadow(color: .black.opacity(0.36), radius: 1, y: 1)
        .scaleEffect(released ? 0.68 : 1).opacity(released ? 0 : 1)
        .position(x: proxy.size.width * 0.5, y: proxy.size.height * 0.60)
      }
    }.printFinish(gloss: 0.02).aspectRatio(1.53, contentMode: .fit).rotation3DEffect(
      .degrees(breeze ? -9 : 0), axis: (1, 0, 0), anchor: .bottomLeading
    ).shadow(
      color: .black.opacity(0.55), radius: 3, y: 2
    ).rotationEffect(.degrees(-6)).accessibilityHidden(true)
  }
}

struct EnvelopeButton: View {
  var outside = false
  var name = ""
  @State private var flutter = false
  let mail: Envelopes
  var body: some View {
    if let item = mail.visible {
      Button {
        mail.open(item)
      } label: {
        ClosedEnvelope(addressedTo: mail.place == PlaceBook.personal ? "" : name, breeze: flutter)
          .frame(width: 46, height: 32)
          .rotation3DEffect(.degrees(outside ? 46 : 0), axis: (1, 0, 0), perspective: 0.25)
          .onChange(of: outside, initial: true) { _, moving in
            withAnimation(
              moving ? .easeInOut(duration: 3.8).repeatForever(autoreverses: true) : nil
            ) { flutter = moving }
          }.frame(width: 54, height: 48).contentShape(
            Rectangle())
      }.buttonStyle(.plain).accessibilityLabel("Open envelope")
    }
  }
}

struct EnvelopeShelf: View {
  let mail: Envelopes
  var body: some View {
    if !mail.items.isEmpty {
      Text("Things I Still Want to Tell You").font(.system(.title2, design: .serif))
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

struct MomentPaper: View {
  let item: Moment
  let words: String?
  var compact = false
  var body: some View {
    VStack(spacing: 14) {
      switch item.content {
      case .thought(let text):
        Text(verbatim: text).font(.system(.title3, design: .serif)).lineSpacing(6)
          .lineLimit(compact ? 3 : nil).frame(maxWidth: .infinity, alignment: .leading).padding(12)
      case .photo(let bytes):
        if let image = UIImage(data: bytes) {
          Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: compact ? 172 : 430)
            .padding(4).background(.white).printFinish()
            .accessibilityLabel("Photograph")
        } else {
          Text("This picture couldn’t be opened.").padding()
        }
      }
      if let words {
        Text(verbatim: words).font(.custom("Noteworthy", size: 22, relativeTo: .body)).lineSpacing(
          5
        )
        .frame(maxWidth: .infinity, alignment: .leading).padding(8)
      }
    }.padding(12).foregroundStyle(Color(red: 0.19, green: 0.12, blue: 0.07))
      .background { Stationery().environment(\.colorScheme, .light) }.privacySensitive()
  }
}

struct OpenMoment: View {
  let item: Moment
  @Bindable var mail: Envelopes
  let still: Bool
  let name: String
  let feedback: PrintFeedback
  @Environment(\.scenePhase) private var phase
  @State private var released = false
  @State private var raised = false
  @State private var lifting = false
  @State private var reveal = false
  @State private var removing = false
  private var address: String { mail.place == PlaceBook.personal ? "" : name }
  var body: some View {
    NavigationStack {
      ZStack {
        LinearGradient(
          colors: [Color(red: 0.19, green: 0.12, blue: 0.07).opacity(0.84), .black.opacity(0.96)],
          startPoint: .top, endPoint: .bottom
        ).ignoresSafeArea()
        if mail.editing {
          ScrollView {
            EnvelopeNote(item: item, mail: mail, still: still, feedback: feedback) {
              if item.unfinished == true { mail.opened = nil } else { mail.editing = false }
            }.padding(22)
            if item.unfinished == true { deleteButton }
          }.scrollDismissesKeyboard(.interactively)
        } else if reveal {
          ScrollView {
            VStack(spacing: 16) {
              MomentPaper(item: item, words: item.words)
                .rotationEffect(.degrees(still ? 0 : -1))
              if let voice = item.voice { VoicePlayback(data: voice) }
              Button(
                item.words == nil && item.voice == nil
                  ? "Add words or voice" : "Edit words or voice"
              ) {
                mail.editing = true
              }.frame(minHeight: 44)
              Button("Keep close") { mail.finish(.kept) }.buttonStyle(.borderedProminent).tint(
                .brown
              ).controlSize(.large)
              Button("Put away in drawer") { mail.finish(.drawer) }.frame(minHeight: 44)
              deleteButton
            }.padding(22)
          }.transition(still ? .identity : .offset(y: 145).combined(with: .opacity))
        } else {
          VStack(spacing: 26) {
            Spacer()
            Button {
              release()
            } label: {
              ClosedEnvelope(
                addressedTo: address, released: released, raised: raised, insert: item,
                lifting: lifting
              )
              .frame(maxWidth: 320).padding(36).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(
              address.isEmpty ? "Break seal" : "Break seal for " + address
            )
            .disabled(released)
            Button("Break seal") { release() }.frame(minHeight: 48).disabled(released)
            if !still {
              Toggle("Paper sound", isOn: Bindable(feedback).audible).fixedSize().disabled(released)
            }
            Spacer()
            Button("Put away in drawer") { mail.finish(.drawer) }.frame(minHeight: 44)
            deleteButton
          }.transition(still ? .identity : .offset(y: 310).combined(with: .opacity))
        }
      }.toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          if !mail.editing {
            ToolbarItem(placement: .cancellationAction) { Button("Close") { mail.opened = nil } }
            ToolbarItem(placement: .principal) {
              Text(item.date.formatted(date: .abbreviated, time: .shortened)).font(.footnote)
                .foregroundStyle(.secondary)
            }
          }
        }
        .alert("Delete this envelope, including its words and voice note?", isPresented: $removing)
      {
        Button("Delete", role: .destructive) { mail.finish(nil) }
        Button("Cancel", role: .cancel) {}
      }
        .alert("Couldn’t update the envelope.", isPresented: $mail.failed) {
          Button("OK", role: .cancel) {}
        }
    }.preferredColorScheme(.dark).tint(.white).presentationBackground(.clear)
      .task(id: released) {
        guard released, !reveal else { return }
        if still {
          reveal = true
          return
        }
        do {
          try await Task.sleep(for: .milliseconds(165))
          feedback.touch(.turn, still: still)
          withAnimation(.easeInOut(duration: 0.52)) { raised = true }
          try await Task.sleep(for: .milliseconds(455))
          withAnimation(.easeInOut(duration: 0.52)) { lifting = true }
          try await Task.sleep(for: .milliseconds(430))
          withAnimation(.easeInOut(duration: 0.56)) { reveal = true }
        } catch { return }
      }
      .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
      .onChange(of: phase) { _, next in
        if next == .background && !mail.editing { mail.opened = nil }
      }
  }
  private func release() {
    guard !released else { return }
    feedback.touch(.lift, still: still)
    withAnimation(still ? nil : .easeOut(duration: 0.16)) { released = true }
  }
  private var deleteButton: some View {
    Button("Delete envelope", role: .destructive) { removing = true }.frame(minHeight: 44)
  }
}
