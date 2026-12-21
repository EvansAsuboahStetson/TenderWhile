import SwiftUI

struct TogetherMenu: View {
  let selected: Together?
  let choose: (Together) -> Void

  var body: some View {
    Menu {
      ForEach(Together.allCases, id: \.self) { scene in
        Button {
          choose(scene)
        } label: {
          Label(scene.rawValue, systemImage: selected == scene ? "checkmark" : scene.sky.icon)
          Text(scene.sky.title)
        }
      }
    } label: {
      Label("Sit with me", systemImage: "chair.lounge").frame(minHeight: 44)
    }
    .accessibilityValue(selected?.rawValue ?? "")
  }
}
