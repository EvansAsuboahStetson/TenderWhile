import SwiftUI

struct TogetherMenu: View {
  let chair: Chair
  let selected: Together?
  let choose: (Together) -> Void

  var body: some View {
    if selected == nil {
      Button {
        choose(.beside)
      } label: {
        invitation
      }
    } else {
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
        invitation
      }
      .accessibilityValue(selected?.rawValue ?? "")
    }
  }
  private var invitation: some View {
    Label(chair.invitation, systemImage: "chair.lounge")
      .multilineTextAlignment(.center).frame(minHeight: 44)
  }
}
