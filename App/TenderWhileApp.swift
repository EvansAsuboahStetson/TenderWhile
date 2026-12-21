import SwiftUI

@main struct TenderWhileApp: App {
  @Environment(\.scenePhase) private var phase
  var body: some Scene {
    WindowGroup {
      VisitView().overlay {
        if phase != .active { Color.black.ignoresSafeArea() }
      }
    }
  }
}

struct VisitView: View {
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var visit = Visit()
  var body: some View {
    TimelineView(.everyMinute) { tick in
      let light = visit.light(at: Calendar.current.component(.hour, from: tick.date))
      Group {
        if visit.place == .outside {
          Button("Enter Tenderwhile") { visit.send(.enter) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(.white).background(.black)
        } else {
          room(light, time: tick.date)
        }
      }
      .preferredColorScheme(light.dark || visit.place == .outside ? .dark : .light)
    }
  }

  private func room(_ light: Light, time: Date) -> some View {
    VStack(spacing: 0) {
      HStack {
        Button {
          visit.send(.help)
        } label: {
          Image(systemName: "questionmark.circle").font(.title2).frame(width: 48, height: 48)
        }.accessibilityLabel("Help")
        Spacer()
        Menu {
          Button("Follow local time") { visit.send(.lighting(nil)) }
          ForEach(Light.allCases, id: \.self) { choice in
            Button {
              visit.send(.lighting(choice))
            } label: {
              if choice == light {
                Label(choice.rawValue.capitalized, systemImage: "checkmark")
              } else {
                Text(choice.rawValue.capitalized)
              }
            }
          }
        } label: {
          HStack(spacing: 6) {
            Text("Tenderwhile")
            Image(systemName: "chevron.down").font(.caption)
          }
          .frame(minHeight: 48)
        }.accessibilityLabel("Room light").accessibilityValue(light.rawValue)
        Spacer()
        Button("Leave") { visit.send(.leave) }.frame(minWidth: 48, minHeight: 48)
      }.padding(.horizontal, 18)
      GeometryReader { bounds in
        ScrollView {
          VStack(spacing: 20) {
            Spacer(minLength: 0)
            if visit.place == .stone {
              Text("Hold the stone").font(.largeTitle.weight(.light)).frame(
                maxWidth: .infinity, alignment: .leading
              ).padding(.horizontal, 30)
              Spacer(minLength: 0)
              Stone().frame(width: bounds.size.width, height: bounds.size.width / 1.2)
              Spacer(minLength: 0)
            } else {
              Color.clear.frame(height: max(0, bounds.size.height * 0.62 - 40)).allowsHitTesting(
                false)
              if visit.place == .room {
                Text("You’re free to\nmiss them here.")
                  .font(.largeTitle.weight(.light))
                  .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 30)
              }
            }
            Spacer(minLength: 0)
            if visit.place == .room {
              ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { choices(light) }.fixedSize()
                VStack { choices(light) }
              }
            } else {
              if visit.place == .chair {
                pill("Back", .back, light)
              } else {
                Button {
                  visit.send(.back)
                } label: {
                  Label("Set it down", systemImage: "hand.tap").font(.title3)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .overlay(Capsule().stroke(light.ink, lineWidth: 1))
                }.padding(.horizontal, 40)
              }
            }
          }.padding(.bottom, 24).frame(minHeight: bounds.size.height)
        }.scrollBounceBehavior(.basedOnSize)
      }
    }
    .foregroundStyle(light.ink).tint(light.ink)
    .background {
      let clock = Calendar.current.dateComponents([.hour, .minute], from: time)
      let hour = Double(clock.hour ?? 0) + Double(clock.minute ?? 0) / 60
      Atmosphere(
        light: light, stone: visit.place == .stone, brightness: visit.brightness(for: light),
        sun: min(1, max(0, (hour - 6) / 15)))
    }
    .overlay {
      if visit.place != .stone {
        PendantControl(brightness: visit.brightness(for: light)) { visit.send(.dim($0)) }
          .ignoresSafeArea()
      }
    }
    .animation(reduced ? nil : .easeInOut(duration: 0.4), value: visit.place)
    .animation(reduced ? nil : .easeInOut(duration: 0.85), value: light)
    .sheet(
      isPresented: Binding(
        get: { visit.showingHelp }, set: { if !$0 && visit.showingHelp { visit.send(.back) } })
    ) {
      NavigationStack {
        List {
          Text("Touch and hold the stone, or choose Just sit. You can leave at any time.")
          Text(
            "Tap Tenderwhile to change the room light. Tap the lamp to switch it on or off, or slide up and down on it to adjust brightness."
          )
          Text(
            "This room has no live support. If you are in immediate danger, contact local emergency services."
          )
        }.navigationTitle("Help")
          .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Back") { visit.send(.back) } }
            ToolbarItem(placement: .primaryAction) { Button("Leave") { visit.send(.leave) } }
          }
      }.tint(.primary)
    }
  }

  @ViewBuilder private func choices(_ light: Light) -> some View {
    pill("Hold the stone", .hold, light, filled: true)
    pill("Just sit", .sit, light)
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
