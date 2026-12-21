import Foundation

#if SWIFT_PACKAGE
  import Room
#endif

struct ChairFile {
  let directory: URL
  private var file: URL { directory.appendingPathComponent("chair.json") }
  private struct Header: Decodable { let version: Int }
  private struct Original: Decodable {
    struct Details: Decodable {
      let name: String
      let photo: Data?
    }
    let chair: Details
  }
  private struct Record: Codable {
    let version: Int
    let chair: Chair
  }
  private enum Failure: Error { case invalid, unavailable }

  func read() throws -> Chair? {
    let data: Data
    do { data = try Data(contentsOf: file) } catch CocoaError.fileReadNoSuchFile { return nil }
    let decoder = JSONDecoder()
    let chair: Chair
    switch try decoder.decode(Header.self, from: data).version {
    case 1:
      let details = try decoder.decode(Original.self, from: data).chair
      chair = Chair(name: details.name, photo: details.photo)
    case 2: chair = try decoder.decode(Record.self, from: data).chair
    default: throw Failure.invalid
    }
    guard chair.valid else { throw Failure.invalid }
    return chair
  }

  func save(_ chair: Chair) throws {
    guard chair.valid else { throw Failure.invalid }
    _ = try read()
    var folder = directory
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    var flags = URLResourceValues()
    flags.isExcludedFromBackup = true
    try folder.setResourceValues(flags)
    let data = try JSONEncoder().encode(Record(version: 2, chair: chair.normalized))
    #if os(iOS)
      guard
        try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true
      else { throw Failure.unavailable }
      try data.write(to: file, options: [.atomic, .completeFileProtection])
    #else
      try data.write(to: file, options: .atomic)
    #endif
  }

  func erase() throws {
    do { try FileManager.default.removeItem(at: file) } catch CocoaError.fileNoSuchFile { return }
  }
}

#if !SWIFT_PACKAGE
  extension ChairFile: ChairStore {
    static var live: ChairFile {
      #if DEBUG && targetEnvironment(simulator)
        if CommandLine.arguments.contains("-chairQA") {
          return ChairFile(
            directory: URL.applicationSupportDirectory.appendingPathComponent(
              "ChairQA", isDirectory: true))
        }
      #endif
      return ChairFile(
        directory: URL.applicationSupportDirectory.appendingPathComponent(
          "Chair", isDirectory: true))
    }
  }
#endif
