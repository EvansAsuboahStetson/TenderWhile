import SwiftUI

struct ChairMenu: View {
  let model: Companion
  let selected: Together?
  let choose: (Together) -> Void
  let about: () -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var opening: Opening?
  @State private var archive = false
  private struct Opening: Identifiable {
    let text: String
    var id: String { text }
  }
  private let lines = ["I miss you", "Something happened today", "I wish I could tell you"]
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          TogetherMenu(chair: model.chair, selected: selected, choose: choose)
          Text("What would you like to leave here?").font(.title2.weight(.light))
          VStack(spacing: 0) {
            ForEach(lines, id: \.self) { line in
              row(line) { opening = Opening(text: line + " ") }
              Divider()
            }
            row("Write your own") { opening = Opening(text: "") }
          }
          .padding(.horizontal, 16).background(
            .thinMaterial, in: RoundedRectangle(cornerRadius: 20))
          if !model.chair.words.isEmpty {
            Button {
              archive = true
            } label: {
              Label("Words I’ve left", systemImage: "envelope.open").frame(minHeight: 44)
            }
          }
          Button("About this chair", action: about).frame(minHeight: 44)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(
          .vertical, 14)
      }
      .navigationTitle(model.chair.name.isEmpty ? "This chair" : model.chair.name)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back") { dismiss() } } }
    }
    .presentationDetents([.fraction(model.chair.words.isEmpty ? 0.63 : 0.72), .large])
    .tint(.primary)
    .presentationBackground { Rectangle().fill(.thinMaterial).overlay(Color.orange.opacity(0.055)) }
    .sheet(item: $opening) { start in
      WordPage(model: model, start: start.text) { dismiss() }
    }
    .sheet(isPresented: $archive) {
      WordsArchive(model: model) { dismiss() }
    }
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
  }
  private func row(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Text(title).multilineTextAlignment(.leading).frame(
        maxWidth: .infinity, minHeight: 52, alignment: .leading
      ).contentShape(Rectangle())
    }
  }
}

private struct WordPage: View {
  let model: Companion
  let start: String
  let finish: () -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var text: String
  @State private var discard = false
  @State private var failed = false
  @FocusState private var focused: Bool
  init(model: Companion, start: String, finish: @escaping () -> Void) {
    self.model = model
    self.start = start
    self.finish = finish
    _text = State(initialValue: start)
  }
  var body: some View {
    NavigationStack {
      VStack(alignment: .leading, spacing: 12) {
        Text("These words stay on this device. Nothing is sent.").font(.subheadline).fixedSize(
          horizontal: false, vertical: true)
        TextEditor(text: $text).font(.system(.title3, design: .serif)).lineSpacing(6)
          .scrollContentBackground(.hidden).autocorrectionDisabled().textInputAutocapitalization(
            .sentences
          )
          .accessibilityLabel("Unsent words").focused($focused).privacySensitive()
          .scrollDismissesKeyboard(.interactively)
      }.padding(.horizontal, 22).padding(.vertical, 14)
        .background(Color.orange.opacity(0.055))
        .navigationTitle(model.chair.name.isEmpty ? "Unsent words" : model.chair.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { if text == start || blank { dismiss() } else { discard = true } }
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("Leave here") {
              do {
                try model.leave(text)
                finish()
              } catch { failed = true }
            }.disabled(blank)
          }
        }
        .confirmationDialog(
          "Discard these unsaved words?", isPresented: $discard, titleVisibility: .visible
        ) {
          Button("Discard", role: .destructive) { dismiss() }
          Button("Keep writing", role: .cancel) {}
        }
        .alert("Your words couldn’t be saved.", isPresented: $failed) {
          Button("Keep writing", role: .cancel) {}
        }
    }
    .interactiveDismissDisabled(text != start && !blank)
    .onAppear { focused = true }
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
  }
  private var blank: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

struct WordsArchive: View {
  var stone = false
  private var entries: [UnsentWords] { stone ? model.tray.entries : model.chair.words }
  let model: Companion
  let finish: () -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var selected: UUID?
  @State private var deleting = false
  @State private var failed = false
  var body: some View {
    NavigationStack {
      List(entries) { entry in
        Button {
          selected = entry.id
        } label: {
          HStack(spacing: 16) {
            Image(systemName: entry.voice == nil ? "envelope" : "waveform").accessibilityLabel(
              entry.voice == nil ? "Writing" : "Voice note"
            ).font(.title2).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
              Text(entry.date, style: .date).font(.system(.headline, design: .serif))
              Text(entry.date, style: .time).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
          }.padding(.vertical, 6).contentShape(Rectangle())
        }.accessibilityIdentifier("savedEntry")
      }
      .scrollContentBackground(.hidden).background(Color.orange.opacity(0.055))
      .tint(.primary)
      .navigationTitle(stone ? "With this stone" : "Words I’ve left").navigationBarTitleDisplayMode(
        .inline
      )
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back") { dismiss() } } }
      .navigationDestination(item: $selected) { id in
        if let entry = entries.first(where: { $0.id == id }) {
          ScrollView {
            if let bytes = entry.voice {
              VoicePlayback(data: bytes).padding(28)
            } else {
              Text(entry.text).font(.system(.title3, design: .serif)).lineSpacing(6)
                .frame(maxWidth: .infinity, alignment: .leading).padding(24).privacySensitive()
            }
          }
          .background(Color.orange.opacity(0.055))
          .navigationTitle(entry.date.formatted(date: .abbreviated, time: .shortened))
          .toolbar {
            ToolbarItem(placement: .primaryAction) {
              Button {
                deleting = true
              } label: {
                Image(systemName: "trash")
              }.accessibilityLabel("Delete these words")
            }
          }
          .confirmationDialog(
            entry.voice == nil
              ? "Permanently delete these words?" : "Permanently delete this voice note?",
            isPresented: $deleting, titleVisibility: .visible
          ) {
            Button("Delete", role: .destructive) {
              do {
                if stone { try model.changeTray { $0.remove(id) } } else { try model.remove(id) }
                selected = nil
                if !stone && model.chair == Chair() {
                  finish()
                } else if entries.isEmpty {
                  dismiss()
                }
              } catch { failed = true }
            }
            Button("Cancel", role: .cancel) {}
          }
          .alert("Your words couldn’t be deleted.", isPresented: $failed) {
            Button("Back", role: .cancel) {}
          }
        }
      }
    }
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
  }
}
