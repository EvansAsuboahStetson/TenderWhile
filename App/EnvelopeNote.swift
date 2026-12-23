import AVFoundation
import SwiftUI

// Changes stay in memory until the visitor seals the envelope.
struct EnvelopeNote: View {
  let item: Moment
  let mail: Envelopes
  let still: Bool
  let feedback: PrintFeedback
  let cancel: () -> Void
  @Environment(\.scenePhase) private var phase
  @State private var words = ""
  @State private var voice: Data?
  @State private var recorder: AVAudioRecorder?
  @State private var asking = false
  @State private var seconds = 0
  @State private var issue: String?
  @State private var discard = false
  @State private var saving = false
  @FocusState private var typing: Bool
  private var dirty: Bool { words != (item.words ?? "") || voice != item.voice || recorder != nil }
  var body: some View {
    VStack(spacing: 18) {
      MomentPaper(item: item, words: nil, compact: true)
      TextField("Add your words", text: $words, axis: .vertical)
        .focused($typing).lineLimit(3...9).autocorrectionDisabled().privacySensitive()
        .font(.custom("Noteworthy", size: 21, relativeTo: .body))
        .foregroundStyle(.black.opacity(0.88)).padding(18)
        .background { Stationery().environment(\.colorScheme, .light) }
        .environment(\.colorScheme, .light)
        .disabled(recorder != nil)
      if words.count > 1000 || words.utf8.count > 16000 {
        Text("Shorten the note to 1,000 characters or fewer.")
      }
      if let voice {
        VoicePlayback(data: voice)
        Button("Remove voice note", role: .destructive) { self.voice = nil }.frame(minHeight: 44)
      } else if recorder != nil {
        Text("\(seconds) / 120 s").monospacedDigit()
        Button("Stop recording") { stop() }.buttonStyle(.borderedProminent).tint(.red).controlSize(
          .large)
      } else {
        Button {
          typing = false
          asking = true
        } label: {
          Label("Record my voice", systemImage: "mic").frame(minHeight: 44)
        }
        .disabled(asking)
        Text("Up to two minutes. Nothing plays until you tap Play.").font(.footnote)
          .foregroundStyle(.secondary)
      }
      if let issue { Text(issue).font(.callout) }
      Button(saving ? "Sealed" : "Seal envelope") { seal() }.buttonStyle(.borderedProminent).tint(
        .brown
      ).controlSize(.large)
        .disabled(asking || recorder != nil || words.count > 1000 || words.utf8.count > 16000)
      Text("Only on this device. Nothing is sent.").font(.footnote).foregroundStyle(.secondary)
    }.disabled(saving)
      .navigationTitle("Things I Still Want to Tell You")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            asking = false
            stop()
            if dirty { discard = true } else { cancel() }
          }.disabled(saving)
        }
        ToolbarItemGroup(placement: .keyboard) {
          Spacer()
          Button("Done") { typing = false }
        }
      }
      .alert("Discard your changes?", isPresented: $discard) {
        Button("Discard changes", role: .destructive) { cancel() }
        Button("Keep editing", role: .cancel) {}
      } message: {
        Text("The original envelope will stay as it was.")
      }
      .interactiveDismissDisabled(dirty || asking || saving)
      .onAppear {
        words = item.words ?? ""
        voice = item.voice
      }
      .task(id: asking) {
        guard asking else { return }
        defer { asking = false }
        let allowed = await AVAudioApplication.requestRecordPermission()
        guard !Task.isCancelled, asking else { return }
        guard allowed else {
          issue =
            "Microphone access is off. You can turn it on in Settings or seal without a recording."
          return
        }
        for _ in 0..<30 where phase == .inactive {
          do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
        }
        guard phase == .active, !Task.isCancelled, asking else { return }
        issue = nil
        seconds = 0
        do { recorder = try VoiceCapture.begin(mail.file) } catch {
          VoiceCapture.cleanUp(mail.file)
          issue = "Couldn’t start recording. Try again."
        }
      }
      .task(id: recorder != nil) {
        while let recorder, !Task.isCancelled {
          if !recorder.isRecording {
            stop()
            return
          }
          seconds = Int(recorder.currentTime)
          do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
        }
      }
      .onChange(of: phase) { _, next in
        if next == .background { asking = false }
        if next != .active { stop() }
      }
      .onDisappear {
        asking = false
        stop()
      }
  }
  private func stop() {
    guard let recorder else { return }
    recorder.stop()
    self.recorder = nil
    defer { VoiceCapture.cleanUp(mail.file) }
    do {
      let data = try mail.file.finishCapture()
      guard data.count <= Moment.voiceLimit, try AVAudioPlayer(data: data).duration > 0 else {
        throw CocoaError(.fileReadCorruptFile)
      }
      voice = data
    } catch { issue = "Couldn’t keep that recording. Try again." }
  }
  private func seal() {
    guard !saving, !asking, recorder == nil else { return }
    var next = item
    next.unfinished = nil
    next.words = words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : words
    next.voice = voice
    do {
      try mail.file.seal(next)
      saving = true
      typing = false
      feedback.touch(.land, still: still)
      mail.opened = nil
    } catch { issue = "Couldn’t seal the envelope. Your original is unchanged." }
  }
}
