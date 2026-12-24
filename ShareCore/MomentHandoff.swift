#if os(iOS)
  import Foundation
  import Security

  // Both targets have the same single keychain access group. Only the destination index
  // and in-flight shares cross the process boundary. Nothing is synchronizable.
  enum MomentHandoff {
    enum Failure: Error { case unavailable, invalid }
    private static func query(_ service: String, _ id: String? = nil) -> [String: Any] {
      var q: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "TenderWhile." + service,
        kSecAttrSynchronizable as String: false,
      ]
      if let id { q[kSecAttrAccount as String] = id }
      return q
    }
    static func reset() throws {
      for service in ["places", "incoming"] {
        let status = SecItemDelete(query(service) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
          throw Failure.unavailable
        }
      }
    }
    private static func write(_ service: String, _ id: String, _ data: Data, replace: Bool) throws {
      let q = query(service, id)
      let values: [String: Any] = [
        kSecValueData as String: data,
        kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
      ]
      var status = SecItemAdd(q.merging(values) { _, new in new } as CFDictionary, nil)
      if status == errSecDuplicateItem && replace {
        status = SecItemUpdate(q as CFDictionary, values as CFDictionary)
      }
      guard status == errSecSuccess else { throw Failure.unavailable }
    }
    static func privacy() throws -> PrivacyPolicy {
      var request = query("privacy", "policy")
      request[kSecReturnData as String] = true
      var result: CFTypeRef?
      let status = SecItemCopyMatching(request as CFDictionary, &result)
      if status == errSecItemNotFound { return PrivacyPolicy() }
      guard status == errSecSuccess, let data = result as? Data else { throw Failure.unavailable }
      return try PropertyListDecoder().decode(PrivacyPolicy.self, from: data)
    }
    static func configure(_ policy: PrivacyPolicy) throws {
      try write("privacy", "policy", PropertyListEncoder().encode(policy), replace: true)
    }
    static func publish(_ places: [Destination]) throws {
      let places = try privacy().visible(places)
      try write("places", "index", PropertyListEncoder().encode(places), replace: true)
    }
    static func choices() throws -> [Destination] {
      var q = query("places", "index")
      q[kSecReturnData as String] = true
      var result: CFTypeRef?
      guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess,
        let data = result as? Data
      else { throw Failure.unavailable }
      return try privacy().visible(PropertyListDecoder().decode([Destination].self, from: data))
    }
    static func deliver(_ item: Moment, to place: Destination) throws {
      guard item.place == place.id, item.valid, item.voice == nil, item.words == nil,
        try choices().contains(place)
      else {
        throw Failure.invalid
      }
      try write("incoming", item.id.uuidString, PropertyListEncoder().encode(item), replace: false)
    }
    static func collect(_ receive: (Moment) throws -> Void) throws {
      var q = query("incoming")
      q[kSecReturnAttributes as String] = true
      q[kSecMatchLimit as String] = kSecMatchLimitAll
      var result: CFTypeRef?
      let status = SecItemCopyMatching(q as CFDictionary, &result)
      if status == errSecItemNotFound { return }
      guard status == errSecSuccess, let entries = result as? [[String: Any]] else {
        throw Failure.unavailable
      }
      var failed = false
      for entry in entries {
        guard let id = entry[kSecAttrAccount as String] as? String else { continue }
        let key = query("incoming", id)
        var request = key
        request[kSecReturnData as String] = true
        do {
          guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
            let data = result as? Data
          else { throw Failure.unavailable }
          let item = try PropertyListDecoder().decode(Moment.self, from: data)
          guard item.id.uuidString == id else { throw Failure.invalid }
          try receive(item)
          guard SecItemDelete(key as CFDictionary) == errSecSuccess else {
            throw Failure.unavailable
          }
        } catch { failed = true }
      }
      if failed { throw Failure.unavailable }
    }
  }
#endif
