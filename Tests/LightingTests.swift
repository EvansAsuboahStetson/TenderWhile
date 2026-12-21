import Testing

@testable import Room

@Test func dimmerIsBoundedAndVisitLocal() {
  var visit = Visit()
  #expect(visit.brightness(for: .morning) == 0)
  visit.send(.dim(2))
  #expect(visit.brightness(for: .morning) == 1)
  visit.send(.dim(-1))
  #expect(visit.brightness(for: .amber) == 0)
  visit.send(.lighting(.amber))
  #expect(visit.brightness(for: .amber) > 0)
  visit.send(.dim(0))
  visit.send(.leave)
  visit.send(.enter)
  #expect(visit == Visit())
}

@Test func lampMatchesComposition() {
  for (width, height) in [(390.0, 844.0), (375, 667), (430, 932)] {
    let layout = RoomLayout(width: width, height: height)
    #expect(abs((layout.lampX - width / 2) / layout.side + 0.212) < 0.001)
    #expect(abs((layout.lampY - layout.top) / layout.side - 0.30) < 0.001)
  }
}
