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
          room(light)
        }
      }
      .preferredColorScheme(light.dark || visit.place == .outside ? .dark : .light)
    }
  }

  private func room(_ light: Light) -> some View {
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
              Text("Hold the stone").font(.largeTitle.weight(.light))
              Spacer(minLength: 0)
              Stone().frame(width: bounds.size.width, height: bounds.size.width * 2 / 3)
              Spacer(minLength: 0)
            } else {
              light.scene.id(light)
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
              pill(visit.place == .chair ? "Back" : "Set it down", .back, light)
            }
          }.padding(.bottom, 24).frame(minHeight: bounds.size.height)
        }.scrollBounceBehavior(.basedOnSize)
      }
    }
    .foregroundStyle(light.ink).tint(light.ink)
    .background(light.wall.ignoresSafeArea())
    .animation(reduced ? nil : .easeInOut(duration: 0.85), value: light)
    .sheet(
      isPresented: Binding(
        get: { visit.showingHelp }, set: { if !$0 && visit.showingHelp { visit.send(.back) } })
    ) {
      NavigationStack {
        List {
          Text("Touch and hold the stone, or choose Just sit. You can leave at any time.")
          Text("Tap Tenderwhile to change the room light.")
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
      Text(label).padding(.horizontal, 28).padding(.vertical, 15)
        .foregroundStyle(filled ? light.wall : light.ink)
        .background(filled ? light.ink : .clear, in: Capsule())
        .overlay(Capsule().stroke(light.ink, lineWidth: 1))
    }
  }
}
