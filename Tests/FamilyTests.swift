import Foundation
import Testing

@testable import Room

@Test func onlyDedicatedFamilyZonesAreRecognized() {
  let id = UUID().uuidString
  #expect(FamilyPolicy.accepts(zone: "Family-" + id))
  for name in ["", id, "Family-", "Family-" + id + "-other", "_defaultZone", "Places"] {
    #expect(!FamilyPolicy.accepts(zone: name))
  }
}

@Test func cloudContributionsMustBeExplicitAndBounded() {
  #expect(!FamilyPolicy.valid(text: " \n", photo: nil))
  #expect(!FamilyPolicy.valid(text: "Hi", photo: Data()))
  #expect(FamilyPolicy.valid(text: "Sunday tea", photo: nil))
  #expect(FamilyPolicy.valid(text: "", photo: Data(count: 750000)))
  #expect(!FamilyPolicy.valid(text: "", photo: Data(count: 750001)))
  #expect(!FamilyPolicy.valid(text: String(repeating: "x", count: 1501), photo: nil))
}

@Test func sharedSeatOnlyCarriesTheViewAndCandle() throws {
  for habitat in Habitat.allCases {
    let seat = SharedSeat(view: habitat, candle: true)
    let data = try JSONEncoder().encode(seat)
    let body = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(Set(body.keys) == ["view", "candle"])
    #expect(try JSONDecoder().decode(SharedSeat.self, from: data) == seat)
  }
  #expect(SharedSeat().view == .lake && !SharedSeat().candle)
}

@Test func familySignaturesAreOptionalAndBounded() {
  #expect(FamilyPolicy.signature("  Nana 🌻 ") == "Nana 🌻")
  for invalid in [" ", "You", "YOU", "a@b", "A\nB", String(repeating: "a", count: 33)] {
    #expect(FamilyPolicy.signature(invalid) == nil)
  }
}

@Test func familyCreditsPreferTheCreatorThenTheSignature() {
  #expect(FamilyPolicy.credit(mine: true, signature: "Dad", givenName: "Joe") == "Added by you")
  #expect(FamilyPolicy.credit(mine: false, signature: "Dad", givenName: "Joe") == "Added by Dad")
  #expect(FamilyPolicy.credit(mine: false, signature: nil, givenName: "Joe") == "Added by Joe")
  #expect(
    FamilyPolicy.credit(mine: false, signature: "you", givenName: nil) == "Added by a family member"
  )
}

@Test func aGrowingFamilyShelfKeepsEarlierVolumesAndBoundsRecentItems() {
  let rows = (1...10001).reversed().map {
    FamilyIndexItem(id: String($0), author: "A", date: nil, kind: "photo")
  }
  let all = FamilyVolumes(rows, shelf: .all)
  #expect(all.count == 501)
  #expect(all.volume(501).map(\.id) == ["10001"])
  #expect(all.volume(1).first?.id == "20")
  #expect(all.volume(0).isEmpty)
  #expect(all.volume(502).isEmpty)
  #expect(
    FamilyVolumes(rows, shelf: .recent).items.map(\.id) == [
      "10001", "10000", "9999", "9998", "9997",
    ])
}

@Test func familyDiscoveryUsesAuthorIdentityAndPreviousYears() {
  let calendar = Calendar(identifier: .gregorian)
  func day(_ year: Int) -> Date {
    calendar.date(from: DateComponents(year: year, month: 3, day: 2))!
  }
  let rows = [
    FamilyIndexItem(id: "1", author: "A", date: day(2026), kind: "audio"),
    FamilyIndexItem(id: "2", author: "B", date: day(2024), kind: "photo"),
    FamilyIndexItem(id: "3", author: "A", date: nil, kind: "note"),
  ]
  #expect(
    FamilyVolumes(rows, shelf: .anniversary, today: day(2026), calendar: calendar).items.map(\.id)
      == ["2"])
  #expect(
    FamilyVolumes(rows, shelf: .stars, author: "A", favourites: ["2", "3"]).items.map(\.id) == ["3"]
  )
  #expect(
    FamilyVolumes(rows, shelf: .photo, year: 2024, calendar: calendar).items.map(\.id) == ["2"])
  #expect(FamilyVolumes(rows, shelf: .audio, author: "B").items.isEmpty)
}

@Test func audioOrVideoCanStandAloneButCannotHideASecondAttachment() {
  #expect(FamilyPolicy.valid(text: "", photo: nil, hasClip: true))
  #expect(!FamilyPolicy.valid(text: "", photo: Data([1]), hasClip: true))
  #expect(!FamilyPolicy.valid(text: String(repeating: "a", count: 1501), photo: nil, hasClip: true))
}

@Test func firstAlbumOpenCarriesTheTappedFilmAndTracksRefreshes() throws {
  #expect(FamilyAlbumSelection([], at: 0) == nil)
  #expect(FamilyAlbumSelection(["film"], at: 1) == nil)
  let selection = try #require(FamilyAlbumSelection(["photo", "film", "note"], at: 1))
  #expect(selection.current == "film")
  selection.reconcile(available: ["film", "note", "new"])
  #expect(selection.page == 0 && selection.current == "film")
  selection.page = 1
  #expect(selection.current == "note")
  selection.reconcile(available: [])
  #expect(selection.current == nil && selection.ids.isEmpty)
}

@Test func familyDeletionRequiresOwnershipOrWriteAccessToOwnContribution() {
  #expect(FamilyPolicy.canDelete(owned: true, writable: true, mine: false))
  #expect(FamilyPolicy.canDelete(owned: false, writable: true, mine: true))
  #expect(!FamilyPolicy.canDelete(owned: false, writable: true, mine: false))
  #expect(!FamilyPolicy.canDelete(owned: false, writable: false, mine: true))
  #expect(!FamilyPolicy.canDelete(owned: false, writable: false, mine: false))
}

@Test func changedOrUnverifiedFamilyRecordsRequireAnotherReview() {
  #expect(FamilyPolicy.matchesRevision(expected: "a", current: "a"))
  #expect(!FamilyPolicy.matchesRevision(expected: "a", current: "b"))
  #expect(!FamilyPolicy.matchesRevision(expected: nil, current: nil))
  #expect(!FamilyPolicy.matchesRevision(expected: "", current: ""))
  #expect(!FamilyPolicy.matchesRevision(expected: "a", current: nil))
}

@Test func attachmentsAloneNeedDiscardConfirmation() {
  #expect(!FamilyPolicy.needsDiscardConfirmation(words: " \n", hasPhoto: false, hasClip: false))
  #expect(FamilyPolicy.needsDiscardConfirmation(words: "Hi", hasPhoto: false, hasClip: false))
  #expect(FamilyPolicy.needsDiscardConfirmation(words: "", hasPhoto: true, hasClip: false))
  #expect(FamilyPolicy.needsDiscardConfirmation(words: "", hasPhoto: false, hasClip: true))
}

@Test func familyShortcutsMatchTheMemoriesTheyDisplay() {
  let places = FamilyShelf.destinations
  #expect(places.map(\.contents) == ["Photos", "Notes", "Audio", "Videos", "All memories"])
  #expect(
    places.map(\.contribution) == [
      "Add a photo", "Write a note", "Add a recording", "Add a video", "Leave a memory",
    ])
  let rows = ["photo", "note", "audio", "video"].map {
    FamilyIndexItem(id: $0, author: "A", date: nil, kind: $0)
  }
  for place in places.dropLast() {
    #expect(FamilyVolumes(rows, shelf: place).items.map(\.id) == [place.key])
  }
  #expect(FamilyVolumes(rows, shelf: .all).items.count == rows.count)
}
