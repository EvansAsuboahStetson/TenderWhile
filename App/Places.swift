import SwiftUI

struct PlaceCard: Identifiable {
  let id: UUID
  let label: String
  let settings: RoomPreferences
  var light: Light { Visit(preferences: settings).illumination(at: Date(), site: nil).light }
}

@MainActor @Observable final class Places {
  enum Panel: Equatable { case quick, gallery, create, covered }
  let root = ChairFile.live
  private(set) var book = PlaceBook()
  private(set) var cards: [PlaceCard] = []
  private(set) var current: UUID?
  var panel: Panel?
  var arrival: PlaceCard?
  var error = false
  var blocked = false
  var managingBackups = false
  var managingMemories = false

  func openMemories() {
    current = nil
    panel = nil
    cards = []
    arrival = nil
    managingMemories = true
  }

  func openBackups() {
    current = nil
    panel = nil
    cards = []
    arrival = nil
    managingBackups = true
  }
  var reduced = false
  var paused = false
  var still: Bool { reduced || paused }

  var welcoming = false
  var firstAction: VisitIntention?

  func begin(_ choice: VisitIntention) {
    do {
      var next = book
      next.last = choice.destination
      try root.savePlaces(next)
      book = next
      firstAction = choice
      welcoming = false
      reopen()
    } catch { self.error = true }
  }

  func load(checkWelcome: Bool = false, resuming: Bool = false) {
    do {
      try root.recoverInterruptedRestore()
      try? root.clearTransfer()
      book = try root.places()
      if checkWelcome { welcoming = try root.needsWelcome(resuming: resuming) }
      try? root.syncShares(collect: true)
      if welcoming, try !root.needsWelcome(resuming: true) { welcoming = false }
      blocked = false
      if !welcoming { reopen() }
    } catch { blocked = true }
  }

  func reopen() {
    guard panel != .create else { return }
    arrival = nil
    paused = false
    current = book.start
    panel = nil
    if current == nil { browse(.gallery) }
  }

  func browse(_ next: Panel = .quick) {
    cards = book.ids.enumerated().map { index, id in
      let file = root.place(id)
      let name = (try? file.placeLabel()) ?? ""
      let settings = (try? file.loadPreferences()) ?? RoomPreferences()
      let fallback = index == 0 ? settings.environment.rawValue : "Place \(index+1)"
      let label = id == PlaceBook.personal ? "Just me" : (name.isEmpty ? fallback : name)
      return PlaceCard(
        id: id, label: label, settings: settings)
    }
    withAnimation(next == .quick && !still ? .easeOut(duration: 0.33) : nil) { panel = next }
  }

  var openingPreference: PlaceBook.Opening {
    get { book.opening }
    set {
      do {
        var next = book
        next.opening = newValue
        try root.savePlaces(next)
        book = next
      } catch { self.error = true }
    }
  }

  func create(name: String, settings: RoomPreferences) {
    do {
      let id = UUID()
      try root.createPlace(id, chair: Chair(name: name), preferences: settings)
      book.additional.append(id)
      book.last = id
      enter(PlaceCard(id: id, label: name, settings: settings))
    } catch { self.error = true }
  }

  func select(_ card: PlaceCard) {
    do {
      let file = root.place(card.id)
      _ = try file.room()
      _ = try file.loadPreferences()
      var next = book
      next.last = card.id
      try root.savePlaces(next)
      book = next
      if current == card.id { panel = nil } else { enter(card) }
    } catch { self.error = true }
  }

  private func enter(_ card: PlaceCard) {
    arrival = still ? nil : card
    paused = false
    current = card.id
    panel = nil
    cards = []
  }
}

struct PlacesHome: View {
  @State private var places = Places()
  @AppStorage("firstVisitPending") private var pending = false
  @AppStorage("firstVisitComplete") private var complete = false

  private func openHome() {
    #if DEBUG && targetEnvironment(simulator)
      if CommandLine.arguments.contains("-chairQA") {
        places.load()
        return
      }
    #endif
    places.load(checkWelcome: !complete, resuming: pending)
    if !places.blocked {
      pending = places.welcoming
      complete = !pending
    }
  }
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.scenePhase) private var phase
  private var still: Bool {
    #if DEBUG
      return reduced || CommandLine.arguments.contains("-previewReduceMotion")
    #else
      return reduced
    #endif
  }
  var body: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      if places.welcoming && !places.blocked {
        FirstVisit { choice in
          places.begin(choice)
          if !places.welcoming {
            complete = true
            pending = false
          }
        }
      } else if let id = places.current {
        VisitView(places: places, id: id).id(id)
          .allowsHitTesting(places.panel == nil && places.arrival == nil)
          .accessibilityHidden(places.panel != nil || places.arrival != nil)
      }
      if let panel = places.panel {
        PlaceBrowser(places: places, panel: panel)
          .environment(\.colorScheme, .dark)
          .privacySensitive()
      }
      if let card = places.arrival {
        PlaceArrival(card: card) { places.arrival = nil }.id(card.id)
      }
      if places.managingMemories {
        MemoryManagement(places: places)
      } else if places.managingBackups {
        BackupCenter(places: places)
      } else if places.blocked {
        VStack {
          Text("Your places couldn’t be opened.")
          Button("Backup & Restore") { places.openBackups() }.frame(minHeight: 48)
          Button("Try again") { openHome() }.frame(minHeight: 48)
        }.foregroundStyle(.white)
      }
    }
    .accessibilityHidden(phase != .active)
    .onAppear {
      places.reduced = still
      if !places.managingMemories && !places.managingBackups && places.current == nil
        && places.panel == nil
      {
        openHome()
      }
    }
    .onChange(of: still) { _, value in
      places.reduced = value
      if value { places.arrival = nil }
    }
    .onChange(of: phase) { _, value in
      if value == .active && places.panel == .covered { places.load() }
    }
    .alert("Couldn’t open or save this place. Please try again.", isPresented: $places.error) {
      Button("Back", role: .cancel) {}
    }
  }
}

private struct WindowArch: Shape {
  func path(in rect: CGRect) -> Path {
    let r = min(rect.width / 2, rect.height / 2)
    return UnevenRoundedRectangle(
      topLeadingRadius: r, bottomLeadingRadius: 1,
      bottomTrailingRadius: 1, topTrailingRadius: r, style: .circular
    ).path(in: rect)
  }
}

// Use the actual room artwork. A small, silent layer keeps the gallery independent
// of the live room's camera, sound and personal furniture textures.
private struct PlaceWindow: View {
  let habitat: Habitat
  let light: Light
  let weather: Weather?
  let still: Bool
  private static let skies: [Weather: UIImage] = {
    guard let image = UIImage(named: "Weather")?.cgImage else { return [:] }
    let w = image.width / 2
    let h = image.height / 2
    var result: [Weather: UIImage] = [:]
    for (index, sky) in Weather.allCases.enumerated() {
      let tile = CGRect(x: (index % 2) * w, y: (index / 2) * h, width: w, height: h)
      if let crop = image.cropping(to: tile) { result[sky] = UIImage(cgImage: crop) }
    }
    return result
  }()
  var body: some View {
    GeometryReader { proxy in
      ZStack {
        light.wall
        if let image = habitat.picture {
          Image(uiImage: image).resizable().scaledToFill().frame(
            width: proxy.size.width, height: proxy.size.height
          )
          .scaleEffect(1.52, anchor: UnitPoint(x: 0.5, y: 0.26)).brightness(
            light == .midnight ? -0.22 : light == .morning ? 0.06 : 0)
        } else if let sky = weather, let image = Self.skies[sky] {
          Image(uiImage: image).resizable().scaledToFill()
            .frame(width: proxy.size.width, height: proxy.size.height)
        } else if let image = Light.outlook[light] {
          Image(uiImage: image).resizable().scaledToFill()
            .frame(width: proxy.size.width, height: proxy.size.height)
            .scaleEffect(1.96, anchor: UnitPoint(x: 0.465, y: 0.25))
        }
        TimelineView(.animation(minimumInterval: 1 / 18, paused: still)) { tick in
          Canvas { context, size in
            let time = still ? 0 : tick.date.timeIntervalSinceReferenceDate
            let snow = weather == .snow
            if weather == .rain || weather == .thunder || snow {
              for i in 0..<60 {
                let seed = Double(i)
                let speed = (snow ? 0.09 : 0.64) + Double(i % 7) * (snow ? 0.009 : 0.06)
                let y = (time * speed + seed * 0.354).truncatingRemainder(dividingBy: 1)
                let x = (seed * 0.618).truncatingRemainder(dividingBy: 1)
                let drift = snow ? sin(time + seed) * 0.045 : -y * 0.05
                let rect = CGRect(
                  x: (x + drift) * size.width, y: y * size.height,
                  width: snow ? 2.2 : 0.85, height: snow ? 2.2 : size.height * 0.042)
                context.fill(
                  Path(ellipseIn: rect), with: .color(.white.opacity(snow ? 0.76 : 0.37)))
              }
            }
            if weather == .mist {
              let center = CGPoint(
                x: size.width * (0.5 + 0.25 * sin(time / 5)), y: size.height * 0.56)
              context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .radialGradient(
                  Gradient(colors: [.white.opacity(0.55), .clear]), center: center, startRadius: 0,
                  endRadius: size.width * 0.79))
            }
            for i in 0..<(habitat == .lake ? 18 : 0) {
              let n = Double(i)
              let x = size.width * (0.52 + sin(n * 12.1 + time * 0.6) * 0.26)
              let y = size.height * (0.61 + n * 0.012)
              let glint = CGRect(x: x, y: y, width: size.width * 0.11, height: 0.8)
              context.fill(
                Path(ellipseIn: glint),
                with: .color(.white.opacity(0.22 + sin(time * 1.8 + n) * 0.16)))
            }
          }
        }
      }.clipped()
    }.accessibilityHidden(true)
  }
}

private struct PlaceArrival: View {
  let card: PlaceCard
  let finish: () -> Void
  @State private var moving = false
  var body: some View {
    ZStack(alignment: .topTrailing) {
      GeometryReader { proxy in
        ZStack {
          Color(red: 0.11, green: 0.065, blue: 0.038)
          PlaceWindow(
            habitat: card.settings.environment, light: card.light, weather: card.settings.weather,
            still: false
          )
          .clipShape(WindowArch())
          .overlay(WindowArch().stroke(.brown.gradient, lineWidth: 7))
          .frame(width: proxy.size.width * 0.78, height: proxy.size.height * 0.68)
          .shadow(color: .black, radius: 18, y: 8)
          .scaleEffect(moving ? 2.12 : 1)
          .animation(.timingCurve(0.35, 0.02, 0.22, 1, duration: 1.65), value: moving)
        }.frame(width: proxy.size.width, height: proxy.size.height).clipped()
      }.ignoresSafeArea()
        .opacity(moving ? 0 : 1)
        .animation(.easeInOut(duration: 0.76).delay(0.79), value: moving)
      Button("Skip", action: finish).padding().foregroundStyle(.white)
        .background(.black.opacity(0.38), in: Capsule()).padding()
    }
    .task {
      moving = true
      do { try await Task.sleep(for: .milliseconds(1580)) } catch { return }
      finish()
    }
  }
}

private let ivory = Color(red: 1, green: 0.938, blue: 0.824)
private let brass = Color(red: 0.91, green: 0.68, blue: 0.38)

private struct PlaceBrowser: View {
  @Bindable var places: Places
  let panel: Places.Panel
  @Environment(\.dynamicTypeSize) private var type
  @State private var name = ""
  @State private var habitat = Habitat.lake
  @State private var light = Light.morning
  @State private var weather: Weather?
  @State private var previous = Places.Panel.gallery
  @FocusState private var focused: Bool

  private func show(_ next: Places.Panel) {
    if next == .create {
      previous = panel
      name = ""
      habitat = .lake
      light = .morning
      weather = nil
    }
    withAnimation(places.still ? nil : .easeInOut(duration: 0.33)) { places.panel = next }
  }
  private func close() {
    if panel == .create {
      show(previous)
    } else if places.current == nil {
      places.panel = .covered
    } else {
      places.panel = nil
    }
  }
  private var preferences: RoomPreferences {
    var value = RoomPreferences()
    value.environment = habitat
    value.light = light
    value.weather = weather
    if weather != nil { value.weatherLight = light }
    return value
  }

  var body: some View {
    ZStack {
      if panel == .covered {
        Color.black.ignoresSafeArea()
        Button("Enter Tenderwhile") { places.reopen() }.padding()
      } else if panel == .quick {
        Color.black.opacity(0.34).ignoresSafeArea().onTapGesture { close() }
        VStack {
          Spacer(minLength: 0)
          quick
        }.transition(places.still ? .identity : .move(edge: .bottom))
      } else {
        Color(red: 0.115, green: 0.069, blue: 0.048).ignoresSafeArea()
        if let image = Light.outlook[.amber] {
          Color.clear.overlay { Image(uiImage: image).resizable().scaledToFill().blur(radius: 40) }
            .clipped()
            .opacity(0.21).ignoresSafeArea().accessibilityHidden(true)
            .allowsHitTesting(false)
        }
        if panel == .gallery { gallery } else { creation }
      }
    }.foregroundStyle(ivory).tint(ivory).buttonStyle(.plain)
      .accessibilityAction(.escape) { if panel != .covered { close() } }
  }

  private var opening: some View {
    Menu {
      Picker("Opening", selection: $places.openingPreference) {
        ForEach(PlaceBook.Opening.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }
    } label: {
      HStack {
        Text(places.book.opening.rawValue)
        Image(systemName: "chevron.up.chevron.down").font(.caption)
      }.font(.subheadline).frame(minHeight: 48)
    }.accessibilityLabel("Opening preference").accessibilityValue(places.book.opening.rawValue)
  }

  private var quick: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text("Switch places").font(.system(.largeTitle, design: .serif))
        Spacer()
        Button(action: close) { Image(systemName: "xmark").frame(width: 44, height: 44) }
          .accessibilityLabel("Close")
      }
      ScrollView {
        VStack(spacing: 0) {
          ForEach(places.cards) { card in
            Button {
              places.select(card)
            } label: {
              HStack(spacing: 16) {
                PlaceWindow(
                  habitat: card.settings.environment, light: card.light,
                  weather: card.settings.weather, still: true
                )
                .clipShape(WindowArch()).frame(width: 35, height: 46)
                .overlay(WindowArch().stroke(brass.opacity(0.72)))
                Text(card.label).font(.system(.title3, design: .serif))
                Spacer()
                if places.current == card.id {
                  Image(systemName: "checkmark").foregroundStyle(brass)
                }
              }.frame(minHeight: 65).contentShape(Rectangle())
            }.accessibilityLabel(card.label)
              .accessibilityAddTraits(places.current == card.id ? .isSelected : [])
            Divider()
          }
          Button {
            show(.create)
          } label: {
            Label("Create a place", systemImage: "plus").frame(
              maxWidth: .infinity, minHeight: 56, alignment: .leading)
          }
        }
      }.frame(
        maxHeight: type.isAccessibilitySize ? 340 : min(340, CGFloat(places.cards.count) * 66 + 58)
      ).scrollBounceBehavior(.basedOnSize)
      Button {
        show(.gallery)
      } label: {
        HStack {
          Text("Their Places")
          Spacer()
          Image(systemName: "rectangle.grid.2x2")
        }
        .padding(.horizontal, 16).frame(minHeight: 50).overlay(Capsule().stroke(ivory.opacity(0.6)))
      }
    }.padding(22).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 32))
      .background(
        Color(red: 0.14, green: 0.075, blue: 0.04).opacity(0.8),
        in: RoundedRectangle(cornerRadius: 32)
      )
      .overlay(RoundedRectangle(cornerRadius: 32).stroke(ivory.opacity(0.2))).padding(8)
  }

  private var gallery: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        HStack {
          Text("Their Places").font(.headline)
          Spacer()
          Button(places.current == nil ? "Leave" : "Back", action: close).frame(minHeight: 44)
        }
        Text("Who would you like to spend time with?")
          .font(.system(.largeTitle, design: .serif)).fixedSize(horizontal: false, vertical: true)
        LazyVGrid(
          columns: Array(
            repeating: GridItem(.flexible(), spacing: 22), count: type.isAccessibilitySize ? 1 : 2),
          spacing: 22
        ) {
          ForEach(places.cards) { card in
            Button {
              places.select(card)
            } label: {
              Color.clear.aspectRatio(0.72, contentMode: .fit)
                .overlay {
                  PlaceWindow(
                    habitat: card.settings.environment, light: card.light,
                    weather: card.settings.weather, still: places.still)
                }
                .overlay(
                  LinearGradient(
                    colors: [.clear, .clear, .black.opacity(0.9)], startPoint: .top,
                    endPoint: .bottom)
                )
                .overlay(alignment: .bottom) {
                  Text(card.label).font(.system(.title3, design: .serif)).lineLimit(3)
                    .multilineTextAlignment(.center).padding(.horizontal, 8).padding(.bottom, 18)
                }
                .clipShape(WindowArch())
                .overlay(
                  WindowArch().stroke(
                    .linearGradient(
                      colors: [brass, .brown, brass], startPoint: .topLeading,
                      endPoint: .bottomTrailing), lineWidth: 2)
                )
                .overlay(alignment: .bottom) { Rectangle().fill(.brown.gradient).frame(height: 6) }
                .shadow(color: .black.opacity(0.5), radius: 9, y: 6)
            }.accessibilityLabel(card.label)
          }
          Button {
            show(.create)
          } label: {
            Color.clear.aspectRatio(0.72, contentMode: .fit)
              .overlay(WindowArch().stroke(ivory.opacity(0.6)))
              .overlay {
                VStack(spacing: 12) {
                  Image(systemName: "plus").font(.title)
                  Text("Create a place").font(.system(.title3, design: .serif))
                }.multilineTextAlignment(.center).padding(10)
              }.contentShape(WindowArch())
          }.accessibilityLabel("Create a place")
        }
        opening.frame(maxWidth: .infinity)
      }.padding(.horizontal, 24).padding(.bottom, 24)
    }
  }

  private var creation: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        Button("Cancel", action: close).frame(minHeight: 44)
        Text("Create a place").font(.system(.largeTitle, design: .serif))
        Color.clear.aspectRatio(1.36, contentMode: .fit)
          .overlay { PlacePreview(settings: preferences, still: places.still) }
          .clipShape(RoundedRectangle(cornerRadius: 22))
          .overlay(RoundedRectangle(cornerRadius: 22).stroke(ivory.opacity(0.26)))
          .onTapGesture { focused = false }
        TextField("Name (optional)", text: $name).focused($focused)
          .autocorrectionDisabled().submitLabel(.done)
          .onChange(of: name) { _, value in name = String(value.prefix(40)) }
          .padding(16).overlay(RoundedRectangle(cornerRadius: 14).stroke(ivory.opacity(0.65)))
        Menu {
          ForEach(Habitat.allCases, id: \.self) { choice in
            Button(choice.rawValue) { habitat = choice }
          }
        } label: {
          row("Environment", habitat.rawValue)
        }
        Menu {
          ForEach(Light.allCases, id: \.self) { choice in
            Button(choice.rawValue.capitalized) { light = choice }
          }
        } label: {
          row("Light", light.rawValue.capitalized)
        }
        Divider()
        Menu {
          Button("Clear") { weather = nil }
          ForEach(Weather.allCases, id: \.self) { sky in
            Button(sky.rawValue) { weather = sky }
          }
        } label: {
          row("Weather", weather?.rawValue ?? "Clear")
        }
        Button {
          focused = false
          places.create(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines), settings: preferences)
        } label: {
          Text("Create place").font(.headline).foregroundStyle(.black).frame(
            maxWidth: .infinity, minHeight: 56
          )
          .background(ivory, in: Capsule())
        }.padding(.top, 10)
      }.padding(.horizontal, 24).padding(.bottom, 24)
    }.scrollDismissesKeyboard(.interactively)
  }

  private func row(_ title: String, _ value: String) -> some View {
    HStack {
      Text(title)
      Spacer()
      Text(value)
      Image(systemName: "chevron.down").font(.caption)
    }.frame(minHeight: 44).contentShape(Rectangle())
  }
}

private struct PlacePreview: View {
  let settings: RoomPreferences
  let still: Bool
  @State private var audio = WeatherAudio()
  @State private var furniture = ChairArt.make(Chair())
  var body: some View {
    let light = Visit(preferences: settings).illumination(at: Date(), site: nil)
    GeometryReader { proxy in
      Atmosphere(
        scene: nil, returning: false, fromSeat: false, framed: false, weather: settings.weather,
        weatherAudio: audio, habitat: settings.environment, furniture: furniture, closeArt: nil,
        motion: nil, light: light.light,
        stone: false, walkStart: nil, seated: true, ambience: still ? .paused : .playing,
        illumination: light
      )
      .frame(width: proxy.size.width, height: proxy.size.width * 1.68)
      .offset(y: -proxy.size.width * 0.36)
    }.clipped().accessibilityHidden(true)
  }
}
