import CoreLocation
import Observation

/// One foreground fix at a time. Never store a CLLocation or send coordinates to a service.
@Observable @MainActor final class LocalSun: NSObject, @preconcurrency CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private(set) var site: SolarSite?
  private var requesting = false
  private var enabled = false
  private var waitingForPermission = false
  private var denied = false
  private var failed = false

  var status: String {
    if site != nil { return "Sunrise and sunset" }
    if requesting { return "Finding local sunlight…" }
    if denied { return "Clock only · Location off" }
    if failed { return "Clock only · Tap to retry" }
    return "Clock only · Tap to use approximate location"
  }

  override init() {
    super.init()
    manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
    manager.delegate = self
  }

  func update(active: Bool, ask: Bool = false) {
    enabled = active
    guard active else {
      if requesting { manager.stopUpdatingLocation() }
      requesting = false
      site = nil
      return
    }
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      denied = false
      guard !requesting else { return }
      requesting = true
      manager.requestLocation()
    case .notDetermined:
      site = nil
      denied = false
      if ask && !waitingForPermission {
        waitingForPermission = true
        manager.requestWhenInUseAuthorization()
      }
    default:
      site = nil
      denied = true
      requesting = false
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    waitingForPermission = false
    update(active: enabled)
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard enabled, requesting else { return }
    requesting = false
    guard let fix = locations.last, fix.horizontalAccuracy >= 0,
      abs(fix.timestamp.timeIntervalSinceNow) < 900
    else {
      failed = true
      return
    }
    let point = fix.coordinate
    site = SolarSite(
      latitude: (point.latitude * 10).rounded() / 10,
      longitude: (point.longitude * 10).rounded() / 10)
    failed = site == nil
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    guard enabled, requesting else { return }
    requesting = false
    failed = true
  }
}

extension Illumination {
  var phaseName: String {
    switch light {
    case .morning: "Daylight"
    case .amber: "Golden hour"
    case .dusk: "Blue hour"
    case .midnight: "Night"
    }
  }
}
