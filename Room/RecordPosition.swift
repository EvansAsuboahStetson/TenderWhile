/// Local playback comes from the turntable where the listener lowered the needle.
struct RecordPosition {
  var outside = false
  private var sourceOutside = false
  var distant: Bool { outside != sourceOutside }
  mutating func startHere() { sourceOutside = outside }
}
