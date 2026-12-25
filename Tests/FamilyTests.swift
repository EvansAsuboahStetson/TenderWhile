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
