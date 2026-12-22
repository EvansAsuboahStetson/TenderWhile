import AVFoundation
import SwiftUI

struct DayView: View {
  let model: Companion
  let habitat: Habitat
  let light: Illumination
  let still: Bool
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var editing = false
  @State private var date: Date
  @State private var time: Date
  @State private var kind: MeaningfulDay.Kind
  @State private var title: String
  @State private var timing: MeaningfulDay.Timing
  @State private var busy = false
  @State private var error: String?
  @State private var deleting = false
  @State private var ticking = false
  @State private var tick: AVAudioPlayer?
  @State private var pending: Date?
  @State private var arrived = false
  private let calendar = MeaningfulDay.local
  private let cream = Color(red: 1, green: 0.93, blue: 0.8)

  init(model: Companion, habitat: Habitat, light: Illumination, still: Bool) {
    self.model = model
    self.habitat = habitat
    self.light = light
    self.still = still
    let saved = model.chair.day
    let cal = MeaningfulDay.local
    let base = saved?.date(cal) ?? cal.date(byAdding: .day, value: 1, to: .now) ?? Date()
    _date = State(initialValue: base)
    // Pick a time independently of any daylight-saving gap on the selected day.
    let minute = saved?.minute ?? 19 * 60
    _time = State(
      initialValue: cal.date(
        from: DateComponents(
          year: 2001, month: 1, day: 15,
          hour: minute / 60, minute: minute % 60)) ?? base)
    _kind = State(initialValue: saved?.kind ?? .birthday)
    _title = State(initialValue: saved?.title ?? "")
    _timing = State(initialValue: saved?.timing ?? .none)
  }

  private var draft: MeaningfulDay {
    var day = MeaningfulDay(date, calendar: calendar)
    day.kind = kind
    day.title = kind == .custom ? title.trimmingCharacters(in: .whitespacesAndNewlines) : ""
    day.timing = timing
    day.minute =
      calendar.component(.hour, from: time) * 60 + calendar.component(.minute, from: time)
    return day
  }

  private func change(_ day: MeaningfulDay?) throws {
    var chair = model.chair
    chair.day = day
    try model.save(chair)
  }

  private func save(_ selection: MeaningfulDay?) async {
    guard !busy else { return }
    busy = true
    defer { busy = false }
    do {
      if let selection, selection.timing != .none {
        guard let fire = selection.delivery(calendar), fire > Date() else {
          error = "Choose a future time or just remember the date."
          return
        }
        guard try await model.reminder.authorize() else {
          error =
            "Notifications are off. You can choose Just remember the date, or allow notifications in iPhone Settings."
          return
        }
        let previous = model.chair.day
        try change(selection)
        do {
          try await model.reminder.schedule(fire)
        } catch {
          try change(previous)
          self.error =
            "Couldn’t schedule this reminder. Try a different time or save just the date."
          return
        }
      } else {
        try change(selection)
        model.reminder.cancel()
      }
      if !still { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
      dismiss()
    } catch { self.error = "Couldn’t save this change. Please try again." }
  }

  private func choose(_ value: Bool) {
    if !still { UISelectionFeedbackGenerator().selectionChanged() }
    withAnimation(still ? nil : .easeInOut(duration: 0.46)) { editing = value }
  }

  private var inspection: some View {
    VStack(spacing: 16) {
      Spacer()
      let saved = model.chair.day
      let when = saved?.date(calendar)
      Mantel(
        illumination: light, still: still,
        engraving: when?.formatted(.dateTime.day().month(.wide)) ?? "", inspect: true,
        highlight: when.map(calendar.isDateInToday) ?? false
      )
      .frame(maxWidth: 316, maxHeight: 355)
      .scaleEffect(arrived || still ? 1 : 0.78)
      .accessibilityElement(children: .ignore).accessibilityLabel("Clock")
      .accessibilityValue(Date.now.formatted(date: .omitted, time: .shortened))
      Spacer()
      Text("A day that matters").font(.system(.largeTitle, design: .serif).italic())
      if let saved, let when {
        Text(
          (saved.kind == .custom ? saved.title : saved.kind.rawValue) + " · "
            + when.formatted(date: .long, time: .omitted))
        if let pending, pending > Date() {
          Text("Reminder · " + pending.formatted(date: .abbreviated, time: .shortened))
          Button("Cancel reminder") {
            var quiet = saved
            quiet.timing = .none
            Task { await save(quiet) }
          }.frame(minHeight: 44)
        } else if saved.timing != .none {
          Text("No upcoming reminder").font(.subheadline)
        }
      }
      Button(saved == nil ? "Choose a day" : "Change day or reminder") { choose(true) }
        .frame(maxWidth: .infinity, minHeight: 54).overlay(Capsule().stroke(cream))
      if saved != nil {
        Button("Remove date") { deleting = true }.frame(minHeight: 44)
      }
    }.multilineTextAlignment(.center)
  }

  private var settings: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("A day that matters").font(.system(.largeTitle, design: .serif).italic())
      Picker("Occasion", selection: $kind) {
        ForEach(MeaningfulDay.Kind.allCases, id: \.self) { Text($0.rawValue) }
      }.pickerStyle(.menu).frame(minHeight: 44)
      if kind == .custom {
        TextField("Name this day", text: $title).textFieldStyle(.roundedBorder)
          .onChange(of: title) { _, new in title = String(new.prefix(60)) }
      }
      DatePicker("Date", selection: $date, displayedComponents: .date)
      Text("Would you like a little time here that day?").font(.system(.title2, design: .serif))
      VStack(spacing: 0) {
        ForEach(MeaningfulDay.Timing.allCases, id: \.self) { option in
          Button {
            timing = option
            if !still { UISelectionFeedbackGenerator().selectionChanged() }
          } label: {
            HStack {
              Image(systemName: timing == option ? "largecircle.fill.circle" : "circle")
              Text(option.rawValue)
              Spacer()
            }.frame(minHeight: 50).contentShape(Rectangle())
          }.accessibilityAddTraits(timing == option ? .isSelected : [])
          Divider()
        }
      }.padding(.horizontal).background(
        .white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
      if timing == .custom {
        DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
      }
      if timing != .none {
        if let fire = draft.delivery(calendar), fire > Date() {
          Text(fire.formatted(date: .long, time: .shortened)).bold()
          Label(DayReminder.message, systemImage: "bell.slash").padding()
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
          Text("One quiet notification. Your date and occasion stay out of the message.").font(
            .footnote)
        } else {
          Text("Choose a future time or just remember the date.")
        }
      }
      Button(timing == .none ? "Save date" : "Remind me once") {
        Task { await save(draft) }
      }.frame(maxWidth: .infinity, minHeight: 54).background(cream, in: Capsule()).foregroundStyle(
        .black
      )
      .disabled(
        !draft.valid || (timing != .none && (draft.delivery(calendar) ?? .distantPast) <= Date()))
    }.multilineTextAlignment(.leading)
  }

  var body: some View {
    GeometryReader { proxy in
      ScrollView {
        VStack {
          HStack {
            Button(editing ? "Cancel" : "Back") { dismiss() }.frame(minHeight: 48)
            Spacer()
            if !still {
              Button {
                ticking.toggle()
              } label: {
                Image(systemName: ticking ? "speaker.wave.2" : "speaker.slash").frame(
                  width: 48, height: 48)
              }.accessibilityLabel(ticking ? "Mute clock" : "Enable ticking")
            }
          }
          if editing { settings.transition(.opacity) } else { inspection.transition(.opacity) }
        }.padding(.horizontal, 24).padding(.bottom, 24).frame(minHeight: proxy.size.height)
      }
    }
    .background {
      GeometryReader { proxy in
        ZStack {
          Color.black
          if let image = habitat.picture ?? Light.outlook[light.light] {
            Image(uiImage: image).resizable().scaledToFill().frame(
              width: proxy.size.width, height: proxy.size.height
            )
            .blur(radius: editing ? 24 : 3).accessibilityHidden(true)
          }
          LinearGradient(
            colors: [.black.opacity(0.55), .clear, .black.opacity(0.92)], startPoint: .top,
            endPoint: .bottom)
          Color(red: 0.13, green: 0.075, blue: 0.046).opacity(editing ? 0.84 : 0.12)
        }.clipped()
      }.ignoresSafeArea()
    }
    .preferredColorScheme(.dark).foregroundStyle(cream).tint(cream)
    .privacySensitive().disabled(busy).interactiveDismissDisabled(busy)
    .overlay { if phase != .active { Color.black.ignoresSafeArea() } }
    .onAppear { withAnimation(still ? nil : .easeOut(duration: 0.64)) { arrived = true } }
    .task(id: phase) {
      if phase == .active { pending = await model.reminder.pending() } else { ticking = false }
    }
    .onChange(of: ticking) { _, enabled in
      tick?.stop()
      if enabled, let url = Bundle.main.url(forResource: "Tick", withExtension: "wav") {
        tick = try? AVAudioPlayer(contentsOf: url)
        tick?.numberOfLoops = -1
        tick?.play()
      }
    }
    .onDisappear { tick?.stop() }
    .alert("Remove this date and its reminder?", isPresented: $deleting) {
      Button("Remove", role: .destructive) { Task { await save(nil) } }
      Button("Cancel", role: .cancel) {}
    }
    .alert(
      "A day that matters",
      isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })
    ) {
      Button("Back", role: .cancel) {}
    } message: {
      Text(error ?? "")
    }
  }
}
