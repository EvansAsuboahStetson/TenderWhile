import Foundation

enum BackupPassword {
  static func accepts(_ password: String, repeated: String) -> Bool {
    let trimmed = password.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.count >= 15 && password == repeated
      && password.precomposedStringWithCanonicalMapping.utf8.count <= 1024
  }
}
