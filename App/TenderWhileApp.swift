import AVFoundation
import SwiftUI

@main struct TenderWhileApp: App {
  #if FAMILY_CONNECTIONS
    @UIApplicationDelegateAdaptor(FamilyAppDelegate.self) private var familyDelegate
  #endif
  @Environment(\.scenePhase) private var phase
  var body: some Scene {
    WindowGroup {
      PrivateHome().overlay {
        if phase != .active { Color.black.ignoresSafeArea() }
      }
    }
  }
}

struct VisitView: View {
  @Environment(\.accessibilityReduceMotion) private var systemReduced
  private var reduced: Bool {
    #if DEBUG
      return systemReduced || CommandLine.arguments.contains("-previewReduceMotion")
    #else
      return systemReduced
    #endif
  }
  @Environment(\.scenePhase) private var phase
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  private enum SceneControls { case visible, hidden, choices }
  @State private var controls = SceneControls.visible
  private var inScene: Bool {
    mail.opened == nil && !showingSongs && departure == nil && visit.scene != nil
      && visit.place == .chair
      && !visit.showingHelp
      && !editing && paper == nil
      && !bringing && !privacy && !inspectingClock && places.panel == nil
      && openedPrint == nil && thingsPanel == nil && connection == nil
      && phase == .active
  }
  private var keepVisible: Bool {
    reduced || voiceOver || typeSize.isAccessibilitySize || visit.motionPaused
  }
  private var quiet: Bool { inScene && controls == .hidden }
  private var resting: Bool { inScene && !choosing }
  private var choosing: Bool {
    inScene && (controls == .choices || (controls == .visible && keepVisible))
  }
  private func walkBack() {
    visit.send(.walkBack(reduced: reduced))
    guard visit.returning else { return }
    started = CACurrentMediaTime()
    if audible { footsteps.start(returning: true) }
  }
  @State private var visit = Visit()
  @State private var touring = false
  @State private var awaySince: ContinuousClock.Instant?
  @State private var preparingPictures = false

  private func resetVisitControls() {
    records.stop()
    showingSongs = false
    mail.cancelOpen()
    mail.opened = nil
    stoneSound = false
    slideSound = false
    audible = false
    controls = .visible
    tracker.configure(.off)
    openedPrint = nil
    tuckedPhoto = nil
    landing = false
    closingPrint = false
    writingBack = false
    stoneArchive = false
    restoring = false
    throwing = false
    privacy = false
    paper = nil
    bringing = false
    drawerOpen = false
    started = 0
  }

  private func changePhase(_ next: ScenePhase) {
    if next != .active {
      mail.cancelOpen()
      records.pause()
      finishDeparture()
      saveRoom()
      printFeedback.silence()
      weatherAudio.stop()
      surroundings.stop()
      footsteps.stop()
      visit.interrupt()
      if next == .background && awaySince == nil { awaySince = .now }
      return
    }
    guard let awaySince else { return }
    let editingDraft =
      mail.editing || editing || thingsPanel != nil || paper == .write || note != nil
      || preparingPictures || writingBack
      || inspectingClock
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      if visit.reopen(
        after: awaySince.duration(to: .now).components.seconds, protectingDraft: editingDraft)
      {
        resetVisitControls()
        places.reopen()
      }
      clockStart = Date()
      self.awaySince = nil
    }
  }

  @State private var lastSaved: RoomPreferences?
  @State private var settingsFailure = false
  private var settingsFile: ChairFile? {
    #if DEBUG && targetEnvironment(simulator)
      let args = CommandLine.arguments
      if args.contains("-chairQA") && !args.contains("-settingsQA") && !args.contains("-placesQA") {
        return nil
      }
    #endif
    return file
  }
  private func restoreRoom() {
    guard lastSaved == nil else { return }
    do {
      let saved = try settingsFile?.loadPreferences() ?? RoomPreferences()
      visit = Visit(preferences: saved)
      lastSaved = saved
    } catch {
      // Keep the room usable, leaving an unreadable settings file untouched.
      lastSaved = RoomPreferences()
      settingsFailure = true
    }
  }
  private func saveRoom() {
    guard let lastSaved, visit.preferences != lastSaved, let settingsFile else { return }
    do {
      try settingsFile.savePreferences(visit.preferences)
      self.lastSaved = visit.preferences
    } catch { settingsFailure = true }
  }
  @State private var localSun = LocalSun()
  @State private var clockStart = Date()
  private var useSite: Bool {
    #if DEBUG && targetEnvironment(simulator)
      if CommandLine.arguments.contains("-sunStudy") { return false }
    #endif
    return lastSaved != nil && phase == .active && visit.place != .outside && visit.followsTime
  }
  let places: Places
  let file: ChairFile
  @State private var companion: Companion
  @State private var mail: Envelopes
  @State private var shareIssue = false

  private func updateShares(collect: Bool) {
    do {
      if mail.place == PlaceBook.personal { try file.markVisited() }
      try places.root.syncShares(collect: collect)
      shareIssue = false
    } catch { shareIssue = true }
    if collect { mail.refresh() }
  }
  @State private var records: OurSongs
  @State private var showingSongs = false
  @State private var phone = FamilyCall()
  private enum Connection: String, Identifiable {
    case telephone
    #if FAMILY_CONNECTIONS
      case family
    #endif
    var id: String { rawValue }
  }
  @State private var connection: Connection?
  private var showingPhone: Bool { connection != nil }
  @AppStorage("showFamilyTelephone") private var displayPhone = false

  init(places: Places, id: UUID) {
    self.places = places
    let scoped = places.root.place(id)
    self.file = scoped
    _mail = State(initialValue: Envelopes(file: scoped, place: id))
    _records = State(initialValue: OurSongs(file: scoped))
    _companion = State(initialValue: Companion(store: scoped, placeID: id))
  }
  private enum Paper: String, Identifiable {
    case write, read, drawer
    var id: String { rawValue }
  }
  @State private var paper: Paper?
  @State private var bringing = false
  @State private var drawerOpen = false
  private var drawerProgress: Double {
    (drawerOpen || (landing && !closingPrint)) && !still ? 1 : 0
  }
  @State private var drawerMode = Memories.Mode.drawer
  @State private var privacy = false
  @State private var inspectingClock = false
  private var still: Bool { reduced || visit.motionPaused }
  private func openDrawer() { presentDrawer(.drawer) }

  private func presentDrawer(_ mode: Memories.Mode) {
    if companion.unavailable {
      editing = true
    } else {
      drawerMode = mode
      bringing = true
      withAnimation(still ? nil : .linear(duration: mode == .drawer ? 1.08 : 0.32)) {
        drawerOpen = true
      }
    }
  }
  private func closeDrawer(then action: Paper? = nil, stone: Bool = false) {
    guard drawerOpen else { return }
    withAnimation(
      still ? nil : .linear(duration: drawerMode == .drawer ? 1.02 : 0.25),
      completionCriteria: .removed
    ) {
      drawerOpen = false
    } completion: {
      bringing = false
      paper = action
      guard stone, visit.place == .room else { return }
      visit.send(.hold)
      switch companion.tray.noteRoute {
      case .empty: restoring = true
      case .resumeWriting: note = .write
      case .record, .resumeVoice: note = .speak
      }
    }
  }

  @State private var openedPrint: Int?
  @State private var writingBack = false
  @State private var printFeedback = PrintFeedback()
  @State private var tuckedPhoto: UIImage?
  @State private var landing = false
  @State private var closingPrint = false
  private func tuck(_ image: UIImage) {
    guard !still else { return }
    bringing = true
    tuckedPhoto = image
  }
  private func finishTuck() {
    withAnimation(
      still ? nil : .linear(duration: drawerMode == .drawer ? 1.02 : 0.25),
      completionCriteria: .removed
    ) {
      closingPrint = true
    } completion: {
      tuckedPhoto = nil
      landing = false
      closingPrint = false
      bringing = false
    }
  }
  @State private var thingsPanel: ThingsPanel?
  @State private var editing = false
  @State private var glideAfterNote = false
  @State private var note: NoteKind?
  @State private var stoneArchive = false
  @State private var restoring = false
  @State private var throwing = false
  @State private var failed = false
  private var empty: Bool { companion.tray.empty }
  private func changeStone(_ empty: Bool) {
    do {
      try companion.changeTray { tray in
        if empty {
          tray.throwAway()
        } else {
          tray.bringStone()
        }
      }
      if visit.holdingStone {
        visit.send(.toggleStone)
        visit.send(.interruptLanding)
      }
    } catch { failed = true }
  }
  @State private var showChairMenu = false
  private enum ChairDestination { case letter, drawer }
  @State private var afterChair: ChairDestination?
  @State private var surroundings = WeatherAudio()
  @State private var weatherAudio = WeatherAudio()
  @State private var footsteps = Footsteps()
  @State private var stoneSound = false
  @State private var slideSound = false
  @State private var audible = false
  @State private var tracker = SeatMotion()
  @State private var followPhone = true
  private var motion: SeatMotion? {
    (visit.place == .chair || visit.place == .outdoor) && followPhone && !reduced
      && tracker.available ? tracker : nil
  }
  @State private var started = 0.0
  private var walking: Bool { visit.place == .walking }

  @State private var departure: OutdoorWalk?
  @State private var waitingOutside: Visit?

  private func beginReturn(_ pending: OutdoorWalk) {
    guard waitingOutside != nil, departure == pending else { return }
    let walk = OutdoorWalk(
      start: CACurrentMediaTime(), seated: true, initialGaze: pending.initialGaze, inward: true)
    departure = walk
    withAnimation(.easeOut(duration: 0.24)) { waitingOutside = nil }
    if audible { footsteps.start(outdoor: walk) }
  }

  private func finishDeparture() {
    guard let walk = departure else { return }
    footsteps.stop()
    waitingOutside = nil
    departure = nil
    if !walk.inward { visit.send(.sitOutside) }
  }

  private func sitOutside() {
    editing = false
    guard departure == nil else { return }
    if still {
      visit.send(.sitOutside)
      return
    }
    let walk = OutdoorWalk(
      start: CACurrentMediaTime(), seated: visit.place == .chair, initialGaze: tracker.gaze)
    departure = walk
    if audible { footsteps.start(outdoor: walk) }
  }

  private func goInside() {
    guard visit.place == .outdoor, departure == nil else { return }
    if !still {
      waitingOutside = visit
      departure = OutdoorWalk(
        start: CACurrentMediaTime(), seated: true, initialGaze: tracker.gaze, inward: true)
    }
    // Prepare the destination now so the doorway looks into the actual visit.
    // The outdoor walk owns the camera until the seat comes to rest.
    visit.send(.goInside)
  }

  private func together(_ scene: Together) {
    editing = false
    if visit.place == .room && !visit.motionPaused && !reduced {
      if audible { footsteps.start(beside: true) }
      started = CACurrentMediaTime()
    }
    if visit.scene == scene { controls = .visible }
    visit.send(.together(scene, reduced: reduced))
  }

  private func startVisit() {
    if !reduced && audible { footsteps.start() }
    started = CACurrentMediaTime()
    visit.send(.approach(reduced: reduced))
  }

  private func arrive() {
    footsteps.stop()
    visit.send(.arrive)
  }
  private func lighting(_ date: Date) -> Illumination {
    #if DEBUG && targetEnvironment(simulator)
      let args = CommandLine.arguments
      if args.contains("-chairQA"), let i = args.firstIndex(of: "-sunStudy"),
        let value = args.dropFirst(i + 1).first, let minute = Double(value),
        (0...1440).contains(minute)
      {
        let day = Date(timeIntervalSince1970: 1_797_811_200)
        return visit.illumination(
          at: day.addingTimeInterval(minute * 60),
          site: SolarSite(latitude: 40.71, longitude: -74.01))
      }
    #endif
    return visit.illumination(at: date, site: localSun.site)
  }

  private var roomTimeline: some View {
    TimelineView(.periodic(from: clockStart, by: useSite && localSun.site != nil ? 15 : 60)) {
      tick in
      let illumination = lighting(tick.date)
      let light = illumination.light
      Group {
        if lastSaved == nil {
          Color.black.ignoresSafeArea()
        } else if visit.place == .outside {
          ZStack {
            Color.black.ignoresSafeArea()
            Button("Enter Tenderwhile") { visit.send(.enter) }
              .font(.system(.body, design: .serif)).foregroundStyle(.white.opacity(0.75))
              .padding()
          }
        } else {
          room(light, illumination: illumination)
        }
      }
      .accessibilityHidden(phase != .active || awaySince != nil)
      .overlay { if awaySince != nil { Color.black.ignoresSafeArea() } }
      .preferredColorScheme(
        visit.place == .stone || light.dark || visit.place == .outside ? .dark : .light)
    }
    .task {
      restoreRoom()
      try? file.clearCapture()
      companion.load()
      records.load()
      updateShares(collect: true)
      if let action = places.firstAction, action.destination == mail.place {
        places.firstAction = nil
        switch action {
        case .someone: editing = true
        case .memory:
          visit.send(.sit)
          thingsPanel = ThingsPanel(firstVisit: true)
        case .myself: visit.send(.sit)
        case .explore: break
        }
      }
      #if DEBUG && targetEnvironment(simulator)
        if CommandLine.arguments.contains("-chairQA"), CommandLine.arguments.contains("-placesQA"),
          let index = CommandLine.arguments.firstIndex(of: "-outdoorStudy"),
          let label = CommandLine.arguments.dropFirst(index + 1).first,
          let world = Habitat.allCases.first(where: { $0.outdoorAsset == label })
        {
          visit.send(.environment(world))
          if CommandLine.arguments.contains("-walkStudy") {
            if CommandLine.arguments.contains("-fromChair") { visit.send(.sit) }
            Task { @MainActor in
              try? await Task.sleep(for: .seconds(2))
              sitOutside()
            }
          } else {
            visit.send(.sitOutside)
            visit.send(.toggleCandle)
            if CommandLine.arguments.contains("-outdoorPortrait") {
              try? companion.save(
                Chair(
                  name: "Sample", photo: Light.outlook[.dusk]?.jpegData(compressionQuality: 0.25)))
            }
            if CommandLine.arguments.contains("-insideStudy") {
              Task { @MainActor in
                try? await Task.sleep(for: .seconds(2.5))
                goInside()
              }
            }
          }
        }
        if CommandLine.arguments.contains("-chairQA") && CommandLine.arguments.contains("-memoryQA")
        {
          if companion.chair == Chair() {
            try? companion.save(
              Chair(
                name: "Sample", photo: Light.outlook[.morning]?.jpegData(compressionQuality: 0.24)))
          }
          visit.send(.together(.beside, reduced: true))
        }
        if CommandLine.arguments.contains("-chairQA") && CommandLine.arguments.contains("-sunSeat")
        {
          visit.send(.sit)
        }
        if CommandLine.arguments.contains("-chairQA"),
          CommandLine.arguments.contains("-weatherFilm")
        {
          visit.send(.sit)
          for sky in Weather.allCases {
            visit.send(.weather(sky))
            do { try await Task.sleep(for: .seconds(sky == .rain ? 11 : 9)) } catch { return }
          }
        }
        if CommandLine.arguments.contains("-chairQA")
          && CommandLine.arguments.contains("-togetherFilm")
        {
          if CommandLine.arguments.contains("-testSpatial") { visit.send(.toggleWeatherAudio) }
          if CommandLine.arguments.contains("-arrivalFilm") {
            audible = false
            try? await Task.sleep(for: .seconds(2))
            together(.beside)
            try? await Task.sleep(for: .seconds(7))
          }
          for choice in Together.allCases {
            visit.send(.together(choice, reduced: true))
            do { try await Task.sleep(for: .seconds(9)) } catch { return }
            if CommandLine.arguments.contains("-testSpatial") {
              precondition(weatherAudio.rendered, "Window audio clock failed to advance")
            }
          }
        }
        if CommandLine.arguments.contains("-previewTrayFilm")
          && CommandLine.arguments.contains("-chairQA")
        {
          visit.send(.lighting(.midnight))
          do {
            try await Task.sleep(for: .seconds(3))
            visit.send(.hold)
            try await Task.sleep(for: .seconds(2))
            visit.send(.toggleStone)
            try await Task.sleep(for: .seconds(4))
            visit.send(.glide(1))
            try await Task.sleep(for: .seconds(3))
            visit.send(.setDown)
          } catch { return }
        }
        if CommandLine.arguments.contains("-previewStone") {
          visit.send(.lighting(.midnight))
          visit.send(.hold)
        }
      #endif
    }
  }

  private var configuredRoom: some View {
    roomTimeline
      .task(id: visit.preferences) {
        guard let lastSaved, visit.preferences != lastSaved else { return }
        // Coalesce a continuous lamp drag. Preset changes save immediately.
        if visit.preferences.light == lastSaved.light
          && visit.preferences.weather == lastSaved.weather
          && visit.preferences.environment == lastSaved.environment
        {
          do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
        }
        guard !Task.isCancelled else { return }
        saveRoom()
      }
      .onChange(of: visit.place) { _, place in
        if place == .outside {
          saveRoom()
          resetVisitControls()
        }
      }
      .alert("Room settings couldn’t be saved or restored.", isPresented: $settingsFailure) {
        Button("OK", role: .cancel) {}
      } message: {
        Text("You can still use the room. Your chair and stone are stored separately.")
      }
      .onChange(of: useSite, initial: true) { _, active in
        localSun.update(active: active)
      }
      .onChange(of: visit.scene) { _, scene in
        controls = .visible
        companion.stage(scene)
      }
      .onChange(of: inScene) { _, active in if !active && phase == .active { controls = .visible } }
      .onChange(of: keepVisible) { _, value in if value { controls = .visible } }
      .task(id: inScene && !keepVisible && controls == .visible ? visit.scene : nil) {
        guard inScene, !keepVisible, controls == .visible else { return }
        do { try await Task.sleep(for: .seconds(4)) } catch { return }
        guard !Task.isCancelled, controls == .visible else { return }
        controls = .hidden
      }
  }

  private var roomWithAudio: some View {
    configuredRoom
      .onChange(
        of: visit.soundscape(
          active: phase == .active && places.panel == nil && !editing && thingsPanel == nil
            && !inspectingClock && !showingPhone
            && paper == nil && !bringing && mail.opened == nil),
        initial: true
      ) {
        _, choice in
        weatherAudio.play(choice)
      }
      .onChange(
        of: visit.environmentSound(
          active: phase == .active && places.panel == nil && !editing && thingsPanel == nil
            && !inspectingClock && !showingPhone
            && paper == nil && !bringing && mail.opened == nil), initial: true
      ) { _, choice in
        surroundings.playEnvironment(choice, outdoors: visit.place == .outdoor)
      }
      .task(id: departure) {
        guard let route = departure else {
          records.distance(visit.place == .outdoor)
          return
        }
        do {
          try await Task.sleep(
            for: .seconds(max(0, route.start + route.delay + 1.1 - CACurrentMediaTime())))
          try Task.checkCancellation()
          if departure == route { records.distance(!route.inward) }
        } catch { return }
      }
      .onChange(of: visit.place) { _, place in
        if departure == nil { records.distance(place == .outdoor) }
        if place == .stone || place == .room { records.pause() }
      }
      .onChange(of: visit.showingHelp || places.panel != nil || visit.motionPaused) { _, pause in
        if pause { records.pause() }
      }
      .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification))
    {
      event in
      if event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        == AVAudioSession.InterruptionType.began.rawValue
      {
        records.pause()
      }
    }
      .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification))
    {
      event in
      if event.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
        == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
      {
        records.pause()
      }
    }
  }

  var body: some View {
    roomWithAudio
      .task(id: departure) {
        guard let walk = departure else { return }
        do {
          // If Metal is unavailable, the existing still room is the fallback.
          let deadline = waitingOutside == nil ? walk.end : walk.start + 3
          try await Task.sleep(for: .seconds(max(0, deadline - CACurrentMediaTime())))
          try Task.checkCancellation()
          if departure == walk { finishDeparture() }
        } catch { return }
      }
      .task(id: walking) {
        guard walking else {
          footsteps.stop()
          return
        }
        do {
          let duration =
            visit.scene == nil || visit.returning ? Approach.duration : Arrival.duration
          try await Task.sleep(for: .seconds(max(0, started + duration - CACurrentMediaTime())))
          try Task.checkCancellation()
          arrive()
        } catch { return }
      }
      .onChange(of: phase) { _, value in
        changePhase(value)
        if value == .active { updateShares(collect: true) }
      }
      .onChange(of: companion.chair.name) { _, _ in updateShares(collect: false) }
      .onChange(of: lastSaved?.environment) { _, _ in updateShares(collect: false) }
      .alert("Couldn’t open the envelope.", isPresented: $mail.failed) {
        Button("OK", role: .cancel) {}
      }
      .onChange(of: audible) { _, value in if !value { footsteps.stop() } }
      .onChange(of: reduced) { _, value in
        if value && visit.motionPaused && visit.place == .chair { visit.send(.toggleMotion) }
        if value && walking { arrive() }
        if value { finishDeparture() }
        if value { visit.send(.finishLanding) }
      }
      .onChange(of: motion != nil) { _, enabled in if !enabled { tracker.configure(.off) } }
      .onDisappear {
        mail.cancelOpen()
        records.stop()
        weatherAudio.stop()
        surroundings.stop()
        footsteps.stop()
        tracker.configure(.off)
      }
  }

  @ViewBuilder private var quietControls: some View {
    TogetherMenu(selected: visit.scene, choose: together)
    Button {
      visit.send(.toggleWeatherAudio)
    } label: {
      Image(systemName: visit.weatherAudio ? "speaker.wave.2.fill" : "speaker.slash")
        .frame(width: 44, height: 46).contentShape(Rectangle())
    }
    .disabled(visit.motionPaused)
    .accessibilityLabel("Weather sound")
    .accessibilityValue(visit.motionPaused ? "Paused" : visit.weatherAudio ? "On" : "Off")
    Button("Exit quiet mode") { visit.send(.endQuietMode) }.guideSpot(.exit)
      .frame(minHeight: 46).accessibilityHint("Return to the same chair and your saved weather.")
  }

  private func indoor(_ light: Light, illumination: Illumination) -> some View {
    VStack(spacing: 0) {
      HStack {
        Button {
          visit.send(.help)
        } label: {
          Image(systemName: "questionmark.circle").font(.title2).frame(width: 48, height: 48)
        }.accessibilityLabel("Help")
        if visit.place == .chair {
          Button {
            showingSongs = true
          } label: {
            Image(systemName: records.playing ? "waveform" : "music.note").frame(
              width: 44, height: 48
            ).contentShape(Rectangle())
          }.accessibilityLabel("Our Songs").guideSpot(.music)
          EnvelopeButton(name: companion.chair.name, mail: mail)
        }
        Spacer()
        Menu {
          Button("Switch places") {
            saveRoom()
            guard !settingsFailure else { return }
            visit.interrupt()
            printFeedback.silence()
            places.paused = visit.motionPaused
            records.stop()
            places.browse()
          }
          if visit.place == .room {
            Button("Hold the stone") { visit.send(.hold) }
          }
          if shareIssue {
            Button("Retry envelope delivery") { updateShares(collect: true) }
          }
          if visit.place == .room || (visit.place == .chair && visit.scene == nil) {
            Section {
              #if FAMILY_CONNECTIONS
                Button(
                  Invitations.shared.pending == nil ? "Family rooms" : "Review family invitation",
                  systemImage: "person.2"
                ) { connection = .family }
              #endif
              Button(
                phone.incoming == nil ? "Telephone" : "Join Sit Together", systemImage: "phone"
              ) { connection = .telephone }
            }
            Button("Their Things", systemImage: "shippingbox") { thingsPanel = ThingsPanel() }
              .disabled(companion.unavailable)
          }
          Menu("Room settings") {
            Toggle("Show telephone in room", isOn: $displayPhone)
            if visit.place == .stone {
              Toggle("Slide sound", isOn: $slideSound)
              Toggle("Set-down sound", isOn: $stoneSound)
            }
            if !reduced {
              Toggle("Photograph sound", isOn: $printFeedback.audible)
              Toggle("Footsteps", isOn: $audible)
              if tracker.available { Toggle("Look around", isOn: $followPhone) }
            }
            if visit.place == .chair {
              Button("Sit outside", systemImage: "sun.horizon", action: sitOutside)
              TogetherMenu(selected: visit.scene, choose: together)
              if visit.scene != nil {
                if !reduced {
                  Button(visit.motionPaused ? "Resume room motion" : "Pause room motion") {
                    visit.send(.toggleMotion)
                  }
                }
                if let motion, !visit.motionPaused { Button("Recenter view") { motion.center() } }
              }
            }
            WindowOptions(visit: $visit, localSun: localSun, illumination: illumination)
          }
          Button("Backup & Restore") {
            saveRoom()
            guard !settingsFailure else { return }
            visit.interrupt()
            printFeedback.silence()
            records.stop()
            places.openBackups()
          }
          Button("Recently Deleted & Places") {
            saveRoom()
            guard !settingsFailure else { return }
            visit.interrupt()
            printFeedback.silence()
            records.stop()
            places.openMemories()
          }.disabled(records.importing)
          Button("Privacy") { privacy = true }
        } label: {
          if typeSize.isAccessibilitySize {
            Image(systemName: "ellipsis.circle").font(.system(size: 28))
              .frame(width: 48, height: 48)
          } else {
            HStack(spacing: 6) {
              Text("Tenderwhile")
              Image(systemName: "chevron.down").font(.caption)
            }.frame(minHeight: 48)
          }
        }.disabled(walking).accessibilityLabel("Tenderwhile").guideSpot(.menu).accessibilityValue(
          visit.followsTime && localSun.site != nil ? illumination.phaseName : light.rawValue)
        Spacer()
        Button {
          visit.send(.leave)
        } label: {
          if typeSize.isAccessibilitySize {
            Image(systemName: "rectangle.portrait.and.arrow.right").font(.system(size: 26))
          } else {
            Text("Leave")
          }
        }.frame(minWidth: 48, minHeight: 48).accessibilityLabel("Leave")
      }.padding(.horizontal, 18)
      GeometryReader { bounds in
        ScrollView {
          VStack(spacing: visit.place == .stone ? 5 : 20) {
            Spacer(minLength: 0)
            if visit.place == .stone {
              Text(empty ? "Within reach" : "Whatever you’re carrying,\nyou can hold it here.")
                .font(.system(.title, design: .serif).weight(.regular))
                .multilineTextAlignment(.center).lineSpacing(4)
                .frame(maxWidth: .infinity, minHeight: 80)
              Spacer(minLength: 0)
              Stone(
                reduced: reduced, holding: visit.holdingStone, landing: visit.landing,
                active: phase == .active && !visit.showingHelp && note == nil, sound: stoneSound,
                slideSound: slideSound,
                light: light, empty: empty, restore: { restoring = true },
                send: { visit.send($0) }
              ).frame(
                width: bounds.size.width, height: min(bounds.size.width, bounds.size.height * 0.53)
              ).guideSpot(.stone)
              stoneChoices
                .opacity(visit.landing != nil ? 0.28 : 1)
                .animation(reduced ? nil : .easeInOut(duration: 0.35), value: visit.landing)
              Spacer(minLength: 0)
            } else {
              Color.clear.frame(
                height: max(
                  0,
                  bounds.size.height
                    * (visit.place == .room
                      ? (typeSize.isAccessibilitySize
                        ? 0.10 : (bounds.size.height < 660 ? 0.43 : 0.57))
                      : (visit.scene == nil ? 0.62 : 0.48)) - 40)
              ).allowsHitTesting(
                false)
              if visit.place == .room {
                VStack(alignment: .leading, spacing: 4) {
                  Text("You’re free to feel here.")
                    .font(.largeTitle.weight(.light))
                    .accessibilityAddTraits(.isHeader)
                  if !companion.unavailable
                    && companion.room.offersIntroduction(
                      personal: mail.place == PlaceBook.personal, hasMail: !mail.items.isEmpty)
                  {
                    Text("You can sit right away. No setup needed.")
                      .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    Button {
                      showChairMenu = false
                      editing = true
                    } label: {
                      Label("Add a name or photo", systemImage: "plus.circle")
                        .frame(minHeight: 44)
                    }.accessibilityHint("Optional. You can sit without setting anything up.")
                  }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 30)
                  .padding(.vertical, typeSize.isAccessibilitySize ? 14 : 0)
                  .background {
                    if typeSize.isAccessibilitySize {
                      LinearGradient(
                        colors: [
                          light.wall.opacity(0), light.wall, light.wall, light.wall.opacity(0),
                        ], startPoint: .top, endPoint: .bottom
                      ).padding(.vertical, -60)
                    }
                  }
                  .shadow(color: light.wall.opacity(0.7), radius: 3)
              }
            }
            Spacer(minLength: 0)
            if visit.place == .room {
              if !bringing {
                EntranceActions(
                  chair: companion.chair, light: light, personal: mail.place == PlaceBook.personal,
                  sit: startVisit, outside: sitOutside,
                  leave: { presentDrawer(.leave) }, remember: { presentDrawer(.remember) })
              }
            } else {
              if walking {
                // Keep the final step's hit target clear of Back as the controls change.
                Button("Skip", action: arrive).frame(minWidth: 100, minHeight: 50)
                  .background(light.wall.opacity(0.88), in: Capsule())
                  .contentShape(Capsule()).overlay(Capsule().stroke(light.ink))
                  .padding(.bottom, 66)
              } else if visit.place == .chair {
                if visit.scene == nil {
                  Button {
                    together(.beside)
                  } label: {
                    Label("Quiet mode", systemImage: "moon.stars").frame(minHeight: 46)
                  }.accessibilityHint("Settle into a quiet scene. Tap the view to see controls.")
                    .guideSpot(.quiet)
                } else {
                  ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { quietControls }.fixedSize()
                    VStack(spacing: 4) { quietControls }
                  }
                  .padding(.horizontal, 14).padding(.vertical, 3)
                  .foregroundStyle(.white).tint(.white)
                  .background(.black.opacity(0.64), in: RoundedRectangle(cornerRadius: 24))
                  .padding(.horizontal, 8)
                }
                if visit.scene == nil {
                  HStack(spacing: 10) {
                    Menu {
                      WeatherOptions(visit: $visit)
                    } label: {
                      Image(systemName: visit.weather?.icon ?? "cloud").frame(width: 46, height: 46)
                        .overlay(Circle().stroke(light.ink))
                    }.accessibilityLabel("Weather").guideSpot(.weather).accessibilityValue(
                      visit.weather?.title ?? "Clear")
                    if !reduced {
                      Button {
                        visit.send(.toggleMotion)
                      } label: {
                        Image(systemName: visit.motionPaused ? "play.fill" : "pause.fill")
                          .font(.body).frame(width: 50, height: 50)
                          .overlay(Circle().stroke(light.ink, lineWidth: 1))
                      }.accessibilityLabel(
                        visit.motionPaused ? "Resume room motion" : "Pause room motion"
                      ).guideSpot(.pause)
                    }
                    if let motion, !visit.motionPaused {
                      Button {
                        motion.center()
                      } label: {
                        Image(systemName: "scope").font(.body).frame(width: 50, height: 50)
                          .overlay(Circle().stroke(light.ink, lineWidth: 1))
                      }.accessibilityLabel("Recenter view")
                    }
                    pill("Back", .back, light).guideSpot(.back)
                  }
                }
              } else {
                Button {
                  visit.send(.setDown)
                } label: {
                  Label(empty ? "Back" : "Set it down", systemImage: "hand.tap").font(.title3)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .overlay(Capsule().stroke(.white.opacity(0.54), lineWidth: 1))
                }.padding(.horizontal, 40)
              }
            }
          }.padding(.bottom, 24).frame(minHeight: bounds.size.height)
        }.scrollBounceBehavior(.basedOnSize)
      }
    }
    .accessibilityHidden(resting || bringing)
    .opacity(resting || bringing || openedPrint != nil || paper == .write ? 0 : 1)
    .animation(still ? nil : .easeInOut(duration: resting ? 0.65 : 0.25), value: resting)
    .statusBarHidden(resting)
    .foregroundStyle(visit.place == .stone ? Light.midnight.ink : light.ink).tint(
      visit.place == .stone ? Light.midnight.ink : light.ink
    )
    .sheet(
      item: $note,
      onDismiss: {
        if glideAfterNote { visit.send(.glide(1)) }
        glideAfterNote = false
      }
    ) { kind in
      StoneNoteView(model: companion, kind: kind, rest: { glideAfterNote = true })
    }
    .sheet(isPresented: $stoneArchive) {
      WordsArchive(stone: true, model: companion) { stoneArchive = false }
    }
    .confirmationDialog(
      companion.tray.draft == nil
        ? "Would you like another stone?"
        : "Recover the previous stone with its draft? This draft was left by an earlier version.",
      isPresented: $restoring, titleVisibility: .visible
    ) {
      Button(companion.tray.draft == nil ? "Yes, bring one" : "Recover draft and stone") {
        changeStone(false)
      }
      Button("Cancel", role: .cancel) {}
    }
    .alert("Throw this stone away?", isPresented: $throwing) {
      Button("Cancel", role: .cancel) {}
      Button("Throw it away", role: .destructive) { changeStone(true) }
    } message: {
      Text(companion.tray.deletionWarning())
    }
    .alert("Couldn’t change the tray.", isPresented: $failed) { Button("Back", role: .cancel) {} }
    .overlay {
      if visit.place == .room && !typeSize.isAccessibilitySize {
        EntranceTargets(
          sit: startVisit, hold: { visit.send(.hold) }, drawer: openDrawer
        )
        .ignoresSafeArea()
      } else if visit.place == .chair {
        GeometryReader { proxy in
          Menu {
            WindowOptions(visit: $visit, localSun: localSun, illumination: illumination)
          } label: {
            Color.clear.contentShape(Rectangle())
          }.accessibilityLabel("Window").accessibilityHint(
            "Change environment, sound, weather or time of day"
          )
          .frame(width: proxy.size.width * 0.42, height: proxy.size.height * 0.21).guideSpot(
            .window
          )
          .position(x: proxy.size.width * 0.47, y: proxy.size.height * 0.34)
        }.ignoresSafeArea()
        ChairTarget(
          motion: motion, scene: visit.scene, chair: companion.chair,
          things: companion.room.things, inspect: { thingsPanel = ThingsPanel(item: $0) },
          telephone: displayPhone ? { connection = .telephone } : nil,
          paper: {
            if companion.unavailable {
              editing = true
            } else {
              paper = companion.chair.paperID == nil ? .write : .read
            }
          }, tray: { visit.send(.hold) }, drawer: openDrawer,
          openChair: {
            showChairMenu = companion.chair.hasChosenSeat && !companion.unavailable
            editing = true
          },
          edit: {
            showChairMenu = false
            editing = true
          }
        ).ignoresSafeArea()
      }
      if visit.place != .stone && !walking
        && !(visit.place == .room && typeSize.isAccessibilitySize)
      {
        if visit.place == .room || visit.place == .chair {
          WindowClock(
            closeView: visit.scene != nil, motion: motion, seated: visit.place == .chair,
            light: illumination,
            still: still,
            today: companion.chair.day?.date(MeaningfulDay.local).map(
              MeaningfulDay.local.isDateInToday) ?? false
          ) {
            if companion.unavailable { editing = true } else { inspectingClock = true }
          }.opacity(resting ? 0 : 1)
            .animation(still ? nil : .easeInOut(duration: 0.35), value: resting)
        }
        PendantControl(motion: motion, seated: visit.place == .chair, brightness: illumination.lamp)
        {
          visit.send(.dim($0))
        }.ignoresSafeArea()
      }
    }
    .overlay(alignment: .top) {
      if choosing && openedPrint == nil {
        QuietChoice(
          scene: visit.scene, writingAvailable: !companion.unavailable,
          stay: { controls = .hidden }, write: { paper = .write }, go: walkBack
        ).frame(maxHeight: 240, alignment: .top).padding(.top, 54)
          .transition(.opacity)
      }
    }
    .animation(still ? nil : .easeInOut(duration: 0.3), value: choosing)
    .accessibilityHidden(openedPrint != nil)
    .allowsHitTesting(openedPrint == nil)
    .blur(radius: openedPrint == nil ? 0 : 7)
    .animation(still ? nil : .easeInOut(duration: 0.48), value: openedPrint != nil)
    .overlay {
      if visit.place == .chair, !visit.showingHelp, let sheet = companion.chair.tableSheet {
        TablePrints(
          sheet: sheet, together: visit.scene != nil, motion: motion, reduced: still,
          opened: $openedPrint, writing: $writingBack, model: companion, light: illumination,
          feedback: printFeedback, tuck: tuck)
      }
    }
    .allowsHitTesting(!resting)
    .accessibilityHidden(resting)
    .overlay {
      if resting, let scene = visit.scene {
        QuietRest(scene: scene, titleVisible: !quiet, still: still) { controls = .choices }
          .ignoresSafeArea()
      }
    }
    .sensoryFeedback(.impact(weight: .light, intensity: 0.45), trigger: visit.scene) { _, _ in
      !still && visit.place == .chair && phase == .active
    }
    .overlayPreferenceValue(DrawerAnchor.self) { anchor in
      if let anchor {
        GeometryReader { proxy in
          let width = proxy.size.width
          let layout = RoomLayout(
            width: width,
            height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom)
          let face =
            visit.place == .room
            ? layout.side * 0.133 : width * (visit.scene == nil ? 0.162 : 0.253)
          let pull = proxy[anchor]
          CabinetDrawer(
            progress: drawerProgress, width: face, dark: light.dark,
            printImage: tuckedPhoto, closingPrint: closingPrint
          )
          .position(pull)
          if let tuckedPhoto, !still {
            ReturningPrint(
              photo: tuckedPhoto,
              start: CGPoint(x: width / 2, y: proxy.size.height / 2 - 26),
              end: CGPoint(x: pull.x, y: pull.y + face * 0.135),
              screen: proxy.size, face: face, progress: landing ? 1 : 0)
          }
        }.allowsHitTesting(false).accessibilityHidden(true)
      }
    }
    .modifier(DrawerLean(progress: drawerProgress, entrance: visit.place == .room))
    .allowsHitTesting(!bringing)
    .accessibilityHidden(bringing)
    .overlay {
      ZStack(alignment: .bottom) {
        if tuckedPhoto != nil {
          Button("Close drawer", action: finishTuck)
            .padding(.horizontal, 34).frame(minHeight: 48)
            .foregroundStyle(.white).background(.black.opacity(0.56), in: Capsule())
            .overlay(Capsule().stroke(.white)).padding(.bottom, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).padding(
              .leading, 20
            )
            .accessibilityAction(.escape, finishTuck)
            .disabled(closingPrint)
            .onAppear {
              withAnimation(still ? nil : .linear(duration: 1.08)) { landing = true }
            }
        } else if drawerOpen {
          Color.black.opacity(0.36).ignoresSafeArea().onTapGesture { closeDrawer() }
            .accessibilityHidden(true)
            .transition(.opacity)
          Memories(
            mail: mail, model: companion, light: illumination, still: still,
            feedback: printFeedback,
            writing: $writingBack, write: { closeDrawer(then: .write) },
            words: { closeDrawer(then: .drawer) }, close: { closeDrawer() },
            preparingPictures: $preparingPictures, mode: $drawerMode,
            openNote: { closeDrawer(stone: true) }
          )
          .frame(maxHeight: 610).padding(.top, 90)
          .accessibilityElement(children: .contain)
          .accessibilityAddTraits(.isModal)
          .accessibilityAction(.escape) { closeDrawer() }
          .transition(.opacity)
        }
      }
      .animation(
        still
          ? nil : .easeInOut(duration: 0.26).delay(drawerOpen && drawerMode == .drawer ? 0.78 : 0),
        value: drawerOpen)
    }
    .opacity(departure == nil ? 1 : 0)
    .allowsHitTesting(departure == nil)
    .accessibilityHidden(departure != nil)
    .background {
      Atmosphere(
        scene: visit.scene, returning: visit.returning, fromSeat: visit.fromSeat,
        framed: companion.framed,
        weather: visit.weather, weatherAudio: weatherAudio, habitat: visit.preferences.environment,
        surroundings: surroundings,
        things: companion.room.things, furniture: companion.art, closeArt: companion.closeArt,
        motion: departure == nil ? motion : nil,
        light: light, stone: visit.place == .stone, walkStart: walking ? started : nil,
        seated: visit.place == .chair,
        ambience: visit.ambience(
          active: phase == .active && places.panel == nil && !editing && thingsPanel == nil
            && !inspectingClock && !showingPhone
            && paper == nil && !bringing
            && openedPrint == nil,
          reduced: reduced),
        illumination: illumination, departure: departure,
        returnReady: waitingOutside == nil ? nil : beginReturn
      )
    }
    .overlay(alignment: .top) {
      if departure != nil {
        HStack {
          Button("Help") {
            finishDeparture()
            visit.send(.help)
          }
          Spacer()
          Button("Skip walk") { finishDeparture() }.frame(minHeight: 44)
          if records.playing {
            Button {
              records.pause()
            } label: {
              Image(systemName: "pause.fill").frame(width: 44, height: 44)
            }.accessibilityLabel("Pause record")
          }
          Spacer()
          Button("Leave") {
            waitingOutside = nil
            departure = nil
            footsteps.stop()
            visit.send(.leave)
          }
        }.padding(.horizontal, 24).frame(minHeight: 48)
          .foregroundStyle(.white).shadow(color: .black, radius: 3)
          .background(
            LinearGradient(
              colors: [.black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom
            ).ignoresSafeArea())
      }
    }
    .animation(reduced ? nil : .easeInOut(duration: 0.4), value: visit.place)
    .animation(reduced ? nil : .easeInOut(duration: 0.85), value: light)
  }

  private func room(_ light: Light, illumination: Illumination) -> some View {
    ZStack {
      if visit.place != .outdoor {
        indoor(light, illumination: illumination)
      }
      if visit.place == .outdoor || waitingOutside != nil {
        OutdoorSeat(
          visit: waitingOutside.map { .constant($0) } ?? $visit, photo: companion.chair.photo,
          motion: motion, audio: surroundings,
          active: phase == .active && !visit.showingHelp && paper == nil && places.panel == nil,
          reduced: reduced, writingAvailable: !companion.unavailable,
          write: { paper = .write }, inside: goInside, songs: { showingSongs = true },
          player: records, mail: mail, envelopeName: companion.chair.name
        )
        .allowsHitTesting(waitingOutside == nil)
        .accessibilityHidden(waitingOutside != nil)
        .transition(.opacity)
      }
    }
    .animation(
      still || waitingOutside != nil ? nil : .easeInOut(duration: 0.85),
      value: visit.place == .outdoor
    )
    .allowsHitTesting(!touring)
    .accessibilityHidden(touring)
    .overlayPreferenceValue(GuideAnchors.self) { anchors in
      if touring && visit.showingHelp {
        RoomGuide(anchors: anchors) {
          touring = false
          visit.send(.back)
        }
      }
    }
    .onChange(of: visit.showingHelp) { _, open in
      if !open { touring = false }
    }
    .scaleEffect(
      !still && mail.opened != nil ? 1.18 : 1,
      anchor: UnitPoint(x: visit.place == .outdoor ? 0.56 : 0.84, y: 0.76)
    )
    .animation(still ? nil : .easeInOut(duration: 0.62), value: mail.opened != nil)
    .onChange(of: mail.opened != nil) { _, active in if active { records.pause() } }
    .sheet(item: $mail.opened) { item in
      OpenMoment(
        item: item, mail: mail, still: still, name: companion.chair.name, feedback: printFeedback)
    }
    .task { await phone.listen() }
    .onDisappear { phone.leave() }
    .onChange(of: phone.incoming?.id) { _, id in
      if id != nil && !quiet && visit.scene == nil && !editing && !showingSongs
        && places.panel == nil && connection == nil && !bringing && paper == nil
      {
        connection = .telephone
      }
    }
    #if FAMILY_CONNECTIONS
      .onChange(of: Invitations.shared.pending?.share.recordID) { _, id in
        if id != nil && !quiet && visit.scene == nil && !editing && !showingSongs
          && places.panel == nil && connection == nil && !bringing && paper == nil
        {
          connection = .family
        }
      }
    #endif
    .sheet(item: $connection) { route in
      Group {
        switch route {
        case .telephone: TelephonePanel(call: phone).onDisappear { phone.leave() }
        #if FAMILY_CONNECTIONS
          case .family:
            NavigationStack {
              FamilyRooms()
            }
        #endif
        }
      }.onAppear { records.pause() }
    }
    .sheet(isPresented: $showingSongs) {
      RecordCollection(player: records, still: still, illumination: illumination)
    }
    .fullScreenCover(item: $paper) { action in
      if action == .write {
        WordPage(model: companion, start: "") { paper = nil }
      } else {
        WordsArchive(model: companion, opened: action == .read ? companion.chair.paperID : nil) {
          paper = nil
        }
      }
    }
    .fullScreenCover(isPresented: $inspectingClock) {
      DayView(
        model: companion, habitat: visit.preferences.environment, light: illumination, still: still)
    }
    .sheet(item: $thingsPanel) { panel in
      TheirThings(
        model: companion, panel: panel, habitat: visit.preferences.environment,
        illumination: illumination)
    }
    .sheet(isPresented: $privacy) {
      NavigationStack {
        List {
          Section("Personal places") {
            Text(
              "Your personal memories are stored on this iPhone. They do not automatically appear on another device. Use Backup & Restore to keep a copy in Files."
            )
          }
          PrivacyControls()
          #if FAMILY_CONNECTIONS
            Section("Family rooms") {
              Text(
                "Family rooms use iCloud. Anyone who joins a shared room can see its earlier and future memories. Your personal places stay separate. Backup & Restore and Recently Deleted cover personal places only."
              )
            }
          #endif
          Text(
            "Backup & Restore lets you save an encrypted copy to Files. Anyone with the file and its password can open it. Keep the password separately."
          )
          Text(
            "Places keep separate chairs, records, memories, stone notes, dates and room settings on this device. Our Songs stores imported copies, sleeve writing and pictures here. Apple Music plays through Apple’s player using a saved library reference. Anyone using the unlocked app can see place names and open each place."
          )
          Text(
            "You can hide place names or turn off sharing. Anyone using the unlocked app can open envelopes. In personal places, names, small copies of pictures, words and recordings stay on this device. Face-up prints and portraits are visible in the room. Anyone using the unlocked app can open the drawer and turn a print over to read the writing on its back. That writing stays on this device."
          )
          Text(
            "Your chosen day stays on this device. Anyone using the unlocked app can inspect the clock. Optional reminders show Tenderwhile and a neutral message. Remove the date at the clock to cancel its reminder."
          )
          Text(
            "Open a saved item to delete it. Touch and hold the second chair to edit or remove its details. The stone keeps its own notes and recordings."
          )
          Text(
            "Your light, weather and lamp choices stay on this device. Follow local time can use approximate location while the app is open. The room doesn’t save your coordinates."
          )
        }.navigationTitle("Privacy")
          .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Back") { privacy = false } }
          }
      }
    }
    .sheet(
      isPresented: $editing,
      onDismiss: {
        showChairMenu = false
        defer { afterChair = nil }
        guard visit.place == .chair else { return }
        switch afterChair {
        case .drawer: openDrawer()
        case .letter: paper = .write
        case nil: break
        }
      }
    ) {
      if showChairMenu {
        ChairMenu(
          model: companion, selected: visit.scene, outside: sitOutside, choose: together,
          write: {
            afterChair = .letter
            editing = false
          },
          memory: {
            afterChair = .drawer
            editing = false
          }, about: { showChairMenu = false })
      } else {
        ChairEditor(
          model: companion, habitat: visit.preferences.environment, light: illumination,
          still: still)
      }
    }
    .sheet(
      isPresented: Binding(
        get: { visit.showingHelp && !touring },
        set: { if !$0 && visit.showingHelp && !touring { visit.send(.back) } })
    ) {
      NavigationStack {
        VisitHelp(showGuide: { touring = true }).navigationTitle("A little help")
          .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Back") { visit.send(.back) } }
            ToolbarItem(placement: .primaryAction) { Button("Leave") { visit.send(.leave) } }
          }
      }.tint(.primary)
    }
  }

  private var stoneChoices: some View {
    VStack(spacing: 4) {
      if companion.unavailable {
        Button("Try loading again") { companion.load() }
      } else if !empty, let draft = companion.tray.draft {
        Button("Open draft") {
          switch draft {
          case .voice: note = .speak
          case .writing: note = .write
          }
        }.frame(minHeight: 44)
      } else if !empty {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 32) { noteButtons }.fixedSize()
          VStack { noteButtons }
        }
      }
      if !companion.tray.entries.isEmpty {
        Button {
          stoneArchive = true
        } label: {
          Label("With this stone", systemImage: "tray").frame(minHeight: 44)
        }
      }
      if empty {
        Button(companion.tray.draft == nil ? "Bring a stone" : "Recover previous stone") {
          restoring = true
        }.frame(minHeight: 44)
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 26) { trayButtons }.fixedSize()
          VStack { trayButtons }
        }.disabled(visit.landing != nil)
      }
    }.frame(minHeight: 98)
  }
  @ViewBuilder private var noteButtons: some View {
    Button {
      note = .write
    } label: {
      Label("Write", systemImage: "pencil.line").frame(minHeight: 44).guideSpot(.write)
    }
    Button {
      note = .speak
    } label: {
      Label("Speak", systemImage: "mic").frame(minHeight: 44).guideSpot(.speak)
    }
  }
  @ViewBuilder private var trayButtons: some View {
    Button("Slide across") { visit.send(.glide(1)) }.frame(minHeight: 44)
    Button("Throw away") { throwing = true }.frame(minHeight: 44).disabled(companion.unavailable)
  }
  private func pill(_ label: String, _ action: Visit.Action, _ light: Light, filled: Bool = false)
    -> some View
  {
    Button {
      visit.send(action)
    } label: {
      Text(label).font(.body).padding(.horizontal, 32).padding(.vertical, 15)
        .foregroundStyle(filled ? light.wall : light.ink)
        .background(filled ? light.ink : .clear, in: Capsule())
        .overlay(Capsule().stroke(light.ink, lineWidth: 1))
    }
  }
}
