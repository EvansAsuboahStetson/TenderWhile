import AVFoundation
import SwiftUI

struct VoicePlayback: View {
  let data: Data
  @Environment(\.scenePhase) private var phase
  @State private var player: AVAudioPlayer?
  @State private var failed = false

  var body: some View {
    Button {
      if player != nil {
        stop()
        return
      }
      do {
        try AVAudioSession.sharedInstance().setCategory(.ambient)
        let sound = try AVAudioPlayer(data: data)
        guard sound.play() else { throw CocoaError(.fileReadUnknown) }
        player = sound
      } catch { failed = true }
    } label: {
      Label(
        player == nil ? "Play voice note" : "Stop playback",
        systemImage: player == nil ? "play.fill" : "stop.fill"
      ).frame(minHeight: 48)
    }
    .task(id: player != nil) {
      while let player, player.isPlaying {
        do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
      }
      if !Task.isCancelled { stop() }
    }
    .onChange(of: phase) { _, p in if p != .active { stop() } }
    .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) {
      event in
      if event.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
        == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
      {
        stop()
      }
    }
    .onDisappear { stop() }
    .alert("Couldn’t play this voice note.", isPresented: $failed) {
      Button("Back", role: .cancel) {}
    }
  }
  private func stop() {
    player?.stop()
    player = nil
  }
}

enum NoteKind: String, Identifiable {
  case write = "Write"
  case speak = "Speak"
  var id: String { rawValue }
}

struct StoneNoteView: View {
  let model: Companion
  let kind: NoteKind
  let rest: () -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var writing = ""
  @State private var voice: Data?
  @State private var recorder: AVAudioRecorder?
  @State private var requesting = false
  @State private var level = 0.0
  @State private var elapsed = 0.0
  @State private var errorText: String?
  @State private var discard = false
  @State private var closing = false
  @FocusState private var focus: Bool

  private var note: StoneNote? {
    if kind == .speak { return voice.map(StoneNote.voice) }
    return StoneNote.writing(writing).valid ? .writing(writing) : nil
  }
  private var dirty: Bool { note != model.tray.draft || recorder != nil }
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 20) {
          Text("Only on this device. Nothing is sent.").font(.subheadline)
          if kind == .write {
            TextEditor(text: $writing).font(.system(.title3, design: .serif)).lineSpacing(6)
              .scrollContentBackground(.hidden).autocorrectionDisabled().focused($focus)
              .frame(minHeight: 155).padding(12).background(
                .thinMaterial, in: RoundedRectangle(cornerRadius: 20)
              )
              .accessibilityLabel("Unsent words").privacySensitive()
          } else {
            Onyx(tiltX: 0, tiltY: 0, warmth: level, live: recorder != nil && !reduced).frame(
              width: 170, height: 128
            ).rotationEffect(.degrees(23))
              .brightness(level * 0.16).shadow(
                color: .orange.opacity(0.12 + level * 0.48), radius: 22
              )
              .accessibilityHidden(true)
            if let voice {
              VoicePlayback(data: voice)
            } else if recorder != nil {
              Text("\(Int(elapsed)) / 120 s").monospacedDigit()
              Button("Stop recording") { stopRecording() }.buttonStyle(.borderedProminent)
            } else {
              Text("Up to two minutes. The microphone starts only when you choose Record.").font(
                .subheadline)
              Button {
                requesting = true
              } label: {
                Label("Record", systemImage: "mic.fill").padding(10)
              }.buttonStyle(.borderedProminent).disabled(requesting)
            }
          }
          if let note {
            VStack(spacing: 8) {
              Button("Save memory") { save { try model.keep(note) } }.frame(minHeight: 44)
              Text("Save with this stone. Throwing it away deletes this entry too.").font(.footnote)
                .foregroundStyle(
                  .secondary)
              Divider()
              Button("Save draft") {
                save {
                  try model.changeTray { $0.draft = note }
                  rest()
                }
              }.frame(minHeight: 44)
              Text("Keep a draft with this stone for later.").font(.footnote).foregroundStyle(
                .secondary)
              Divider()
              Button("Discard draft", role: .destructive) {
                closing = false
                discard = true
              }.frame(minHeight: 44)
            }
          }
        }.padding(24).multilineTextAlignment(.center)
      }.scrollDismissesKeyboard(.interactively)
        .navigationTitle(kind.rawValue).navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Back") {
              if recorder != nil { stopRecording() }
              if dirty {
                closing = true
                discard = true
              } else {
                dismiss()
              }
            }
          }
        }
    }.presentationBackground(.thinMaterial)
      .interactiveDismissDisabled(dirty || requesting)
      .onAppear {
        switch model.tray.draft {
        case .writing(let text): writing = text
        case .voice(let bytes): voice = bytes
        case nil: focus = kind == .write
        }
      }
      .task(id: requesting) {
        guard requesting else { return }
        let granted = await AVAudioApplication.requestRecordPermission()
        guard !Task.isCancelled else { return }
        defer { requesting = false }
        guard granted else {
          errorText =
            "Microphone access is off. You can enable it in Settings or keep holding in silence."
          return
        }
        guard phase != .background else { return }
        for _ in 0..<30 where phase == .inactive {
          do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
        }
        guard phase == .active, requesting, !Task.isCancelled else { return }
        beginRecording()
      }
      .task(id: recorder != nil) {
        while let recorder {
          if !recorder.isRecording {
            stopRecording()
            return
          }
          elapsed = recorder.currentTime
          if !reduced {
            recorder.updateMeters()
            let strength = max(0, min(1, 1 + Double(recorder.averagePower(forChannel: 0)) / 48))
            level = level * 0.6 + strength * 0.4
          }
          do { try await Task.sleep(for: .milliseconds(80)) } catch { return }
        }
      }
      .onChange(of: phase) { _, p in
        if p == .background { requesting = false }
        if p != .active { stopRecording() }
      }
      .onDisappear {
        requesting = false
        stopRecording()
      }
      .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
      .alert(
        closing ? "Discard your unsaved changes?" : "Discard this draft?", isPresented: $discard
      ) {
        Button("Cancel", role: .cancel) {}
        Button(closing ? "Discard changes" : "Discard draft", role: .destructive) {
          if closing || model.tray.draft == nil {
            dismiss()
          } else {
            save { try model.changeTray { $0.discardDraft() } }
          }
        }
      } message: {
        if closing && model.tray.draft != nil {
          Text("Your earlier draft will stay with the stone.")
        } else if !closing {
          Text(
            model.tray.draft == nil
              ? "Only these unsaved changes will be lost. Your saved entries will stay."
              : "The saved draft moves to Recently Deleted. Unsaved edits will be lost.")
        }
      }
      .alert(
        errorText ?? "",
        isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })
      ) { Button("Back", role: .cancel) {} }
  }

  private func save(_ operation: () throws -> Void) {
    do {
      try operation()
      dismiss()
    } catch { errorText = "Couldn’t save this change. Your previous entries are still there." }
  }
  private func beginRecording() {
    do {
      recorder = try VoiceCapture.begin(model.store)
    } catch {
      cleanUp()
      errorText = "Couldn’t start recording. You can try again."
    }
  }
  private func stopRecording() {
    guard let recorder else { return }
    recorder.stop()
    self.recorder = nil
    level = 0
    defer { cleanUp() }
    do {
      let bytes = try model.store.finishCapture()
      guard try AVAudioPlayer(data: bytes).duration > 0, StoneNote.voice(bytes).valid else {
        throw CocoaError(.fileReadUnknown)
      }
      voice = bytes
    } catch { errorText = "Couldn’t capture this voice note. You can try again." }
  }
  private func cleanUp() { VoiceCapture.cleanUp(model.store) }
}

@MainActor enum VoiceCapture {
  static func begin(_ store: ChairFile) throws -> AVAudioRecorder {
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playAndRecord, mode: .default, options: .defaultToSpeaker)
    try session.setActive(true)
    let audio = try AVAudioRecorder(
      url: store.beginCapture(),
      settings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 24000, AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 40000,
      ])
    audio.isMeteringEnabled = true
    guard audio.prepareToRecord() else { throw CocoaError(.fileWriteUnknown) }
    try store.protectCapture()
    guard audio.record(forDuration: 120) else { throw CocoaError(.fileWriteUnknown) }
    return audio
  }
  static func cleanUp(_ store: ChairFile) {
    try? store.clearCapture()
    let session = AVAudioSession.sharedInstance()
    try? session.setActive(false, options: .notifyOthersOnDeactivation)
    try? session.setCategory(.ambient)
  }
}
