import SwiftUI

struct ChairMenu: View {
  let model: Companion
  let selected: Together?
  let outside: () -> Void
  let choose: (Together) -> Void
  let write, memory, about: () -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var archive = false

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 4) {
          TogetherMenu(selected: selected, choose: choose)
            .font(.system(.title3, design: .serif))
          Divider().padding(.vertical, 5)
          row("Sit outside", "sun.horizon", action: outside)
          row("Leave some words", "pencil.line", action: write)
          row("Bring a memory", "photo.on.rectangle.angled", action: memory)
          if !model.chair.words.isEmpty {
            row("Words I’ve left", "envelope.open") { archive = true }
          }
          Divider().padding(.vertical, 5)
          row("About this chair", "info.circle", action: about)
        }.padding(.horizontal, 26).padding(.vertical, 10)
      }
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle(model.chair.name.isEmpty ? "This chair" : model.chair.name)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back") { dismiss() } } }
    }
    .presentationDetents([.height(model.chair.words.isEmpty ? 390 : 440), .large])
    .tint(.primary)
    .presentationBackground { Rectangle().fill(.thinMaterial).overlay(Color.orange.opacity(0.055)) }
    .sheet(isPresented: $archive) {
      WordsArchive(model: model) { dismiss() }
    }
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
  }
  private func row(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label(title, systemImage: icon).multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).contentShape(Rectangle())
    }
  }
}

struct WordsArchive: View {
  var stone = false
  private var entries: [UnsentWords] { stone ? model.tray.entries : model.chair.words }
  let model: Companion
  let finish: () -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  private let direct: Bool
  @State private var selected: UUID?
  init(stone: Bool = false, model: Companion, opened: UUID? = nil, finish: @escaping () -> Void) {
    direct = opened != nil
    self.stone = stone
    self.model = model
    self.finish = finish
    _selected = State(initialValue: opened)
  }
  @State private var putAwayFailed = false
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
                .foregroundStyle(
                  stone ? Color.primary : Color(red: 0.19, green: 0.115, blue: 0.064)
                )
                .frame(minHeight: stone ? 0 : 350, alignment: .topLeading)
                .background { if !stone { Stationery() } }.padding(stone ? 0 : 18)
            }
            if !stone && model.chair.paperID == id {
              Button {
                do {
                  try model.putAway()
                  dismiss()
                } catch { putAwayFailed = true }
              } label: {
                Label("Put away", systemImage: "tray.and.arrow.down").frame(minHeight: 44)
              }.accessibilityHint("Keep this letter in Words I’ve left and clear the table.")
            }
          }
          .background(Color.orange.opacity(0.055))
          .navigationBarTitleDisplayMode(.inline)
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
              ? "Move these words to Recently Deleted?"
              : "Move this voice note to Recently Deleted?",
            isPresented: $deleting, titleVisibility: .visible
          ) {
            Button("Delete", role: .destructive) {
              do {
                if stone { try model.changeTray { $0.remove(id) } } else { try model.remove(id) }
                selected = nil
                if direct || (!stone && model.chair == Chair()) {
                  finish()
                } else if entries.isEmpty {
                  dismiss()
                }
              } catch { failed = true }
            }
            Button("Cancel", role: .cancel) {}
          }
          .alert("The paper couldn’t be put away.", isPresented: $putAwayFailed) {
            Button("Back", role: .cancel) {}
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
