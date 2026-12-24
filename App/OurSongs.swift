import AVFoundation
import MediaPlayer
import SwiftUI

/// One transport for the lifetime of a place. Walking changes the acoustics only.
@MainActor @Observable final class OurSongs {
  let file: ChairFile
  private(set) var records: [RoomSong] = [.included]
  private(set) var current = RoomSong.included
  private(set) var playing = false
  private(set) var importing = false
  private(set) var ready = false
  var issue: String?
  private var local: LocalRecord?
  private var library: MPMusicPlayerController?
  private var cue: AVAudioPlayer?
  private var lowering: Task<Void, Never>?
  private var monitor: Task<Void, Never>?
  private var token = UUID()
  private var position = RecordPosition()
  private var suspended = false
  private(set) var offset: Double = 0
  init(file: ChairFile) { self.file = file }

  func load() {
    do {
      records = try file.songs()
      if !records.contains(where: { $0.id == RoomSong.included.id }) { records.append(.included) }
      current = records.first { $0.id == current.id } ?? .included
      ready = true
    } catch {
      issue = "The collection couldn’t be opened. Your saved records haven’t been changed."
    }
  }
  func select(_ record: RoomSong) {
    if current.id != record.id {
      stop()
      current = record
    }
  }
  func save(_ song: RoomSong) throws {
    try file.saveSleeve(song)
    records = records.map { $0.id == song.id ? song : $0 }
    current = song
  }
  func remove() {
    stop()
    do {
      try file.recycleSong(current)
      records.removeAll { $0.id == current.id }
      if current.source == .instrumental { records.append(.included) }
      current = records.first { $0.id == RoomSong.included.id } ?? .included
    } catch { issue = "The record couldn’t be removed. Please try again." }
  }
  func addFile(_ url: URL) async {
    guard !importing && ready else { return }
    importing = true
    defer { importing = false }
    do {
      let record = try await file.importRecording(url)
      records.insert(record, at: 0)
      select(record)
    } catch {
      issue = "Choose a playable mono or stereo MP3, M4A, WAV, AIFF, CAF or AAC file up to 64 MB."
    }
  }
  func addLibrary(_ item: MPMediaItem) {
    let source = RoomSong.Source.library(item.persistentID)
    if let saved = records.first(where: { $0.source == source }) {
      select(saved)
      return
    }
    let song = RoomSong(title: String((item.title ?? "Untitled").prefix(120)), source: source)
    do {
      try file.addSong(song, audio: nil)
      records.insert(song, at: 0)
      select(song)
    } catch { issue = "This song couldn’t be saved here." }
  }
  func distance(_ outside: Bool) {
    guard position.outside != outside else { return }
    position.outside = outside
    local?.distance(position.distant)
  }
  var time: Double {
    if let local { return local.time }
    if let library, library.currentPlaybackTime.isFinite {
      return max(0, library.currentPlaybackTime)
    }
    return offset
  }
  var fraction: Double {
    let duration = local?.length ?? library?.nowPlayingItem?.playbackDuration ?? 0
    return duration > 0 ? min(1, time / duration) : 0
  }
  func stop() {
    token = UUID()
    lowering?.cancel()
    monitor?.cancel()
    cue?.stop()
    cue = nil
    local?.stop()
    local = nil
    library?.stop()
    library = nil
    playing = false
    offset = 0
    suspended = false
  }
  func pause() {
    guard playing else { return }
    let position = time
    stop()
    offset = position
    suspended = position > 0
  }
  func toggle(still: Bool) {
    if playing {
      pause()
      return
    }
    position.startHere()
    let request = UUID()
    token = request
    playing = true
    lowering = Task { [weak self] in
      guard let self else { return }
      do {
        try AVAudioSession.sharedInstance().setCategory(.ambient)
        if !still { try await Task.sleep(for: .milliseconds(620)) }
        guard self.token == request else { return }
        if !self.suspended, let url = Bundle.main.url(forResource: "Needle", withExtension: "wav") {
          self.cue = try? AVAudioPlayer(contentsOf: url)
          self.cue?.volume = 0.37
          self.cue?.play()
          try await Task.sleep(for: .milliseconds(240))
        }
        guard self.token == request else { return }
        try self.start(request)
      } catch is CancellationError {} catch {
        if self.token == request { self.fail() }
      }
    }
  }
  private func fail() {
    stop()
    issue = "This record couldn’t play. Check that the audio is still available on this iPhone."
  }
  private func start(_ request: UUID) throws {
    let url: URL
    switch current.source {
    case .file: url = try file.audioURL(current)
    case .instrumental:
      guard let track = Bundle.main.url(forResource: "AfterRain", withExtension: "wav") else {
        throw CocoaError(.fileNoSuchFile)
      }
      url = track
    case .library(let id):
      guard MPMediaLibrary.authorizationStatus() == .authorized else {
        throw CocoaError(.fileReadNoPermission)
      }
      let predicate = MPMediaPropertyPredicate(
        value: NSNumber(value: id), forProperty: MPMediaItemPropertyPersistentID)
      let query = MPMediaQuery(filterPredicates: [predicate])
      guard let item = query.items?.first, !item.isCloudItem else {
        throw CocoaError(.fileNoSuchFile)
      }
      let player = MPMusicPlayerController.applicationMusicPlayer
      library = player
      player.setQueue(with: MPMediaItemCollection(items: [item]))
      player.repeatMode = .none
      player.prepareToPlay { [weak self] error in
        let failed = error != nil
        Task { @MainActor in
          guard let self, self.token == request, let active = self.library else { return }
          if failed {
            self.fail()
            return
          }
          if self.offset > 0 { active.currentPlaybackTime = self.offset }
          active.play()
          self.watchLibrary(request)
        }
      }
      return
    }
    let record = try LocalRecord(url: url, offset: offset)
    local = record
    try record.play(distant: position.distant) { [weak self] in
      guard let self, self.token == request else { return }
      self.stop()
    }
  }
  private func watchLibrary(_ request: UUID) {
    monitor = Task { [weak self] in
      var began = false
      var attempts = 0
      while !Task.isCancelled {
        do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
        guard let self, self.token == request, let player = self.library else { return }
        if player.playbackState == .playing {
          began = true
        } else if began {
          self.stop()
          return
        } else if attempts > 20 {
          self.fail()
          return
        }
        attempts += 1
      }
    }
  }
}

@MainActor private final class LocalRecord {
  private let engine = AVAudioEngine()
  private let deck = AVAudioPlayerNode()
  private let eq = AVAudioUnitEQ(numberOfBands: 1)
  private let audio: AVAudioFile
  private let start: AVAudioFramePosition
  private var fade: Task<Void, Never>?
  var length: Double { Double(audio.length) / audio.processingFormat.sampleRate }
  var time: Double {
    let base = Double(start) / audio.processingFormat.sampleRate
    guard let render = deck.lastRenderTime, let position = deck.playerTime(forNodeTime: render)
    else { return base }
    return base + Double(position.sampleTime) / position.sampleRate
  }
  init(url: URL, offset: Double) throws {
    audio = try AVAudioFile(forReading: url)
    let format = audio.processingFormat
    guard format.sampleRate > 0, (1...2).contains(format.channelCount), audio.length > 0,
      audio.length <= Int64(UInt32.max)
    else { throw CocoaError(.fileReadCorruptFile) }
    start = min(audio.length - 1, Int64(offset * format.sampleRate))
    engine.attach(deck)
    engine.attach(eq)
    engine.connect(deck, to: eq, format: format)
    engine.connect(eq, to: engine.mainMixerNode, format: format)
    eq.bands[0].filterType = .lowPass
    eq.bands[0].bypass = false
  }
  func play(distant: Bool, finished: @escaping @MainActor @Sendable () -> Void) throws {
    eq.bands[0].frequency = distant ? 2050 : 16500
    deck.volume = distant ? 0.47 : 0.82
    deck.scheduleSegment(
      audio, startingFrame: start, frameCount: UInt32(audio.length - start), at: nil,
      completionCallbackType: .dataPlayedBack
    ) { _ in
      Task { @MainActor in finished() }
    }
    try engine.start()
    deck.play()
  }
  func distance(_ distant: Bool) {
    fade?.cancel()
    let band = eq.bands[0]
    let origin = band.frequency
    let volume = deck.volume
    fade = Task { [weak self] in
      for i in 1...40 {
        do { try await Task.sleep(for: .milliseconds(28)) } catch { return }
        let t = Float(i) / 40
        band.frequency = origin + ((distant ? 2050 : 16500) - origin) * t
        self?.deck.volume = volume + ((distant ? 0.47 : 0.82) - volume) * t
      }
    }
  }
  func stop() {
    fade?.cancel()
    deck.stop()
    engine.stop()
  }
}
