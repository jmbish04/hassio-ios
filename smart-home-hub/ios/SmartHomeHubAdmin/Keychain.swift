import Security
import Foundation

enum SecureStore {
  static func set(_ value: String, for key: String) {
    let data = Data(value.utf8)
    let query: [String:Any] = [kSecClass as String:kSecClassGenericPassword,
                               kSecAttrAccount as String:key,
                               kSecValueData as String:data,
                               kSecAttrAccessible as String:kSecAttrAccessibleAfterFirstUnlock]
    SecItemDelete(query as CFDictionary)
    SecItemAdd(query as CFDictionary, nil)
  }
  static func get(_ key: String) -> String {
    let query: [String:Any] = [kSecClass as String:kSecClassGenericPassword,
                               kSecAttrAccount as String:key,
                               kSecReturnData as String:true,
                               kSecMatchLimit as String:kSecMatchLimitOne]
    var out: AnyObject?
    if SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
       let data = out as? Data,
       let s = String(data: data, encoding: .utf8) { return s }
    return ""
  }
}
