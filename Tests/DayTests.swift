import Foundation
import Testing

@testable import Room
@testable import Storage

@Test func dayTimingUsesCivilDays() throws {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
  let date = try #require(calendar.date(from: DateComponents(year: 2028, month: 3, day: 12)))
  var day = MeaningfulDay(date, calendar: calendar)
  day.timing = .before
  let evening = try #require(day.delivery(calendar))
  #expect(calendar.component(.day, from: evening) == 11)
  #expect(calendar.component(.hour, from: evening) == 19)
  day.timing = .custom
  day.minute = 150
  #expect(day.delivery(calendar) == nil)
  day.timing = .onDay
  let onDay = try #require(day.delivery(calendar))
  #expect(onDay.timeIntervalSince(evening) == 82800)
  day.timing = .none
  #expect(day.delivery(calendar) == nil)
}

@Test func privateDaySurvivesEditsAndLegacyUpgrade() throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: directory) }
  let file = ChairFile(directory: directory)
  try Data(
    #"{"version":6,"chair":{"name":"Sample","words":[]},"tray":{"empty":false,"entries":[]}}"#.utf8
  ).write(to: directory.appendingPathComponent("chair.json"))
  var room = try file.room()
  #expect(room.chair.day == nil)
  var day = MeaningfulDay(Date(timeIntervalSince1970: 1_835_438_400), calendar: .current)
  day.kind = .birthday
  room.chair.day = day
  room.chair = room.chair.withDetails(Chair())
  try file.write(room)
  #expect(try file.room().chair.day == day)
  #expect(!room.chair.hasChosenSeat)
  room.chair.day?.minute = 1440
  #expect(!room.valid)
  room.chair = Chair()
  try file.write(room)
  #expect(try file.room().chair.day == nil)
}
