import CommonCrypto
import CryptoKit
import Foundation
import Security

struct BackupPreview: Equatable, Sendable {
  let manifest: BackupManifest
  let fingerprint: Data
}

enum BackupError: Error {
  case invalidPassword, unavailable, damaged, changed, tooLarge, invalidDestination
}

// A new salt for every export. Each sealed box authenticates its stream position.
struct BackupCipher {
  static let magic = Data("TWENC001".utf8)
  static let saltBytes = 16
  static let chunk = 1024 * 1024
  static let overhead = 28
  let prefix: Data
  private let key: SymmetricKey
  private var sequence: UInt64 = 0
  private var hash = SHA256()
  var fingerprint: Data { Data(hash.finalize()) }

  init(password: String, reading header: Data? = nil) throws {
    var salt = [UInt8](repeating: 0, count: Self.saltBytes)
    if let header {
      guard header.count == Self.magic.count + Self.saltBytes, header.starts(with: Self.magic)
      else { throw BackupError.damaged }
      salt = Array(header.dropFirst(Self.magic.count))
    } else {
      guard SecRandomCopyBytes(kSecRandomDefault, Self.saltBytes, &salt) == errSecSuccess else {
        throw BackupError.unavailable
      }
    }
    let passphrase = password.precomposedStringWithCanonicalMapping
    let length = passphrase.utf8.count
    guard (1...1024).contains(length),
      !passphrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { throw BackupError.invalidPassword }
    var derived = [UInt8](repeating: 0, count: 32)
    defer {
      derived.withUnsafeMutableBytes { _ = memset_s($0.baseAddress!, $0.count, 0, $0.count) }
    }
    let result = passphrase.withCString { pointer in
      CCKeyDerivationPBKDF(
        CCPBKDFAlgorithm(kCCPBKDF2), pointer, length, salt, Self.saltBytes,
        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600_000, &derived, 32)
    }
    guard result == kCCSuccess else { throw BackupError.unavailable }
    key = SymmetricKey(data: derived)
    prefix = Self.magic + Data(salt)
    hash.update(data: prefix)
  }

  private mutating func context() -> Data {
    defer { sequence += 1 }
    return prefix + withUnsafeBytes(of: sequence.bigEndian) { Data($0) }
  }

  mutating func seal(_ bytes: Data) throws -> Data {
    let aad = context()
    guard let box = try AES.GCM.seal(bytes, using: key, authenticating: aad).combined else {
      throw BackupError.unavailable
    }
    hash.update(data: box)
    return box
  }

  mutating func open(_ bytes: Data) throws -> Data {
    let aad = context()
    let box = try AES.GCM.SealedBox(combined: bytes)
    let clear = try AES.GCM.open(box, using: key, authenticating: aad)
    hash.update(data: bytes)
    return clear
  }
}

extension BackupManifest {
  // Limit allocations before creating any restore payloads.
  func checkRecoveryLimits() throws {
    guard payloadBytes <= 32 * 1024 * 1024 * 1024, entries.count <= 100_000,
      places.count <= 10_000, entries.allSatisfy({ $0.bytes <= 128 * 1024 * 1024 })
    else { throw BackupError.tooLarge }
  }
}
