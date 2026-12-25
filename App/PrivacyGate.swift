import LocalAuthentication
import SwiftUI

@MainActor @Observable final class PrivacySession {
  private(set) var gate = AccessGate()
  private(set) var loaded = false
  private(set) var admitted = false
  private(set) var busy = false
  var message: String?
  private var context: LAContext?
  private let start = ContinuousClock.now
  private var time: TimeInterval {
    let elapsed = start.duration(to: .now).components
    return Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
  }

  func reload() {
    do {
      gate = AccessGate(policy: try MomentHandoff.privacy())
      loaded = true
      message = nil
      if UIApplication.shared.applicationState == .active { activate() }
    } catch { message = "Unlock this iPhone and try again." }
  }
  func activate() {
    gate.activate(at: time)
    if loaded && !gate.requiresUnlock { admitted = true }
  }
  func resign() { gate.resign() }
  func background() {
    context?.invalidate()
    context = nil
    busy = false
    gate.background(at: time)
  }
  func authenticate(change: Bool? = nil) {
    guard loaded, !busy else { return }
    let request = LAContext()
    context = request
    busy = true
    message = nil
    Task {
      let accepted = try? await request.evaluatePolicy(
        .deviceOwnerAuthentication,
        localizedReason: change == nil ? "Unlock TenderWhile" : "Change TenderWhile app lock")
      guard context === request else { return }
      busy = false
      context = nil
      guard accepted == true else {
        message = "Authentication didn’t finish. Check your device passcode or try again."
        return
      }
      if let change {
        var policy = gate.policy
        policy.locked = change
        save(policy)
      } else {
        gate.authorize()
        admitted = true
      }
    }
  }
  func save(_ policy: PrivacyPolicy) {
    do {
      // Clear the old index before relaxing any restrictions on its display.
      try MomentHandoff.publish([])
      try MomentHandoff.configure(policy)
      gate.policy = policy
      message = nil
      try ChairFile.live.syncShares(collect: false)
    } catch { message = "Check your privacy settings. Sharing may need a refresh." }
  }
}

struct PrivacyControls: View {
  @Environment(PrivacySession.self) private var session
  var body: some View {
    let policy = session.gate.policy
    Section("App lock") {
      Toggle(
        "Require Face ID or passcode",
        isOn: Binding(
          get: { session.gate.policy.locked }, set: { session.authenticate(change: $0) })
      )
      .disabled(session.busy)
      if policy.locked {
        Picker(
          "Lock after leaving",
          selection: Binding(
            get: { session.gate.policy.delay },
            set: {
              var next = policy
              next.delay = $0
              session.save(next)
            }
          )
        ) {
          ForEach(PrivacyPolicy.Delay.allCases, id: \.self) { Text($0.title).tag($0) }
        }
      }
      Text(
        "Use Face ID, Touch ID or your device passcode. The app switcher always hides your room."
      )
      .font(.footnote)
      if let message = session.message { Text(message) }
    }
    Section("Sharing into TenderWhile") {
      Text(
        "This setting controls what appears when you use Share in another app. It does not change who can access a family room."
      ).font(.footnote)
      if policy.locked {
        Text("Sharing into TenderWhile is paused while app lock is enabled.")
      } else {
        Picker(
          "Show in share sheet",
          selection: Binding(
            get: { session.gate.policy.sharing },
            set: {
              var next = policy
              next.sharing = $0
              session.save(next)
            }
          )
        ) {
          ForEach(PrivacyPolicy.Sharing.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        Text("Numbers follow the order of available places and can change when places change.")
          .font(.footnote)
      }
    }
  }
}

private struct LockScreen: View {
  let session: PrivacySession
  var body: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      VStack(spacing: 24) {
        Image(systemName: "lock.fill").font(.title).accessibilityHidden(true)
        Text("TenderWhile").font(.system(.largeTitle, design: .serif))
        if let message = session.message { Text(message).multilineTextAlignment(.center) }
        Button(session.loaded ? "Unlock" : "Try again") {
          if session.loaded { session.authenticate() } else { session.reload() }
        }.buttonStyle(.borderedProminent).disabled(session.busy)
      }.padding().foregroundStyle(.white).tint(.brown)
    }
  }
}

// Cover the scene above presented sheets, alerts and pickers before iOS snapshots it.
private struct PrivacyWindow: UIViewRepresentable {
  let visible: Bool
  let session: PrivacySession
  final class Anchor: UIView {
    var session: PrivacySession?
    var shield: UIWindow?
    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard let scene = window?.windowScene, let session else {
        shield?.isHidden = true
        shield = nil
        return
      }
      let cover = UIWindow(windowScene: scene)
      cover.windowLevel = .alert + 1
      cover.rootViewController = UIHostingController(rootView: LockScreen(session: session))
      cover.backgroundColor = .black
      shield = cover
      let center = NotificationCenter.default
      center.removeObserver(self)
      center.addObserver(
        self, selector: #selector(coverNow), name: UIScene.willDeactivateNotification, object: scene
      )
      center.addObserver(
        self, selector: #selector(leave), name: UIScene.didEnterBackgroundNotification,
        object: scene)
      center.addObserver(
        self, selector: #selector(resume), name: UIScene.didActivateNotification, object: scene)
      if scene.activationState == .foregroundActive { resume() } else { show(true) }
    }
    @objc func coverNow() {
      session?.resign()
      show(true)
    }
    @objc func leave() {
      session?.background()
      show(true)
    }
    @objc func resume() {
      session?.activate()
      refresh()
    }
    func refresh() {
      guard let session else { return }
      show(!session.loaded || session.gate.covered)
    }
    func show(_ visible: Bool) {
      guard let shield, let window else { return }
      if visible { window.endEditing(true) }
      window.accessibilityElementsHidden = visible
      shield.isHidden = !visible
      if visible && !shield.isKeyWindow { shield.makeKey() }
      if !visible && !window.isKeyWindow { window.makeKey() }
    }
  }
  func makeUIView(context: Context) -> Anchor {
    let view = Anchor()
    view.session = session
    return view
  }
  func updateUIView(_ view: Anchor, context: Context) {
    view.show(visible)
  }
}

struct PrivateHome: View {
  @State private var session = PrivacySession()
  var body: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      if session.admitted { PlacesHome().environment(session) }
    }
    .background(
      PrivacyWindow(visible: !session.loaded || session.gate.covered, session: session).frame(
        width: 0, height: 0)
    )
    .onAppear { if !session.loaded { session.reload() } }
  }
}
