import SwiftUI

struct WindowOptions: View {
  @Binding var visit: Visit
  let localSun: LocalSun
  let illumination: Illumination

  var body: some View {
    Menu {
      ForEach(Habitat.allCases, id: \.self) { habitat in
        Button {
          visit.send(.environment(habitat))
        } label: {
          if visit.preferences.environment == habitat {
            Label(habitat.rawValue, systemImage: "checkmark")
          } else {
            Text(habitat.rawValue)
          }
        }
      }
    } label: {
      Label("Environment", systemImage: "mountain.2")
    }
    if visit.place == .chair {
      Toggle(
        "Place sound",
        isOn: Binding(
          get: { visit.environmentAudio },
          set: { if $0 != visit.environmentAudio { visit.send(.toggleEnvironmentSound) } }))
    }
    if visit.scene == nil && visit.preferences.lamp != nil {
      Button("Automatic lamp") { visit.send(.automaticLamp) }
    }
    Menu {
      WeatherOptions(visit: $visit)
    } label: {
      Label("Weather", systemImage: "cloud")
    }
    Button {
      visit.send(.lighting(nil))
      #if DEBUG && targetEnvironment(simulator)
        if CommandLine.arguments.contains("-sunStudy") { return }
      #endif
      localSun.update(active: true, ask: true)
    } label: {
      if visit.followsTime {
        Label("Follow local time", systemImage: "checkmark")
      } else {
        Text("Follow local time")
      }
      if visit.followsTime, localSun.site != nil {
        Text(illumination.phaseName)
      } else {
        Text(localSun.status)
      }
    }
    ForEach(Light.allCases, id: \.self) { choice in
      Button {
        visit.send(.lighting(choice))
      } label: {
        if choice == visit.override && visit.weather == nil {
          Label(choice.rawValue.capitalized, systemImage: "checkmark")
        } else {
          Text(choice.rawValue.capitalized)
        }
      }
    }
  }

}

struct WeatherOptions: View {
  @Binding var visit: Visit

  var body: some View {
    Button {
      visit.send(.weather(nil))
    } label: {
      Label("Clear", systemImage: visit.weather == nil ? "checkmark" : "sun.max")
    }
    ForEach(Weather.allCases, id: \.self) { choice in
      Button {
        visit.send(.weather(choice))
      } label: {
        Label(choice.title, systemImage: visit.weather == choice ? "checkmark" : choice.icon)
      }
    }
    Divider()
    Toggle(
      "Weather sound",
      isOn: Binding(
        get: { visit.weatherAudio },
        set: { value in
          if value != visit.weatherAudio { visit.send(.toggleWeatherAudio) }
        }))
  }
}
