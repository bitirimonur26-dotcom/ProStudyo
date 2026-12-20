import Foundation
import Security

struct ProfileSnapshot5s: Codable {
    var schemaVersion: Int = 1
    var updatedAtISO: String
    var devicePlatform: String
    var themePresetRaw: String
    var fontChoiceRaw: String
    var liquidAquaEnabled: Bool
    var eqEnabled: Bool
    var eq10BandGains: [Float]
    var favoriteFileNames: [String]
}

final class ProfileSync5s {
    static let shared = ProfileSync5s()
    private let service = "com.kisisel.prostudyo5s.sync"

    func saveSecret(_ value: String, account: String) {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }
        var add = query
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    func loadSecret(account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &ref) == errSecSuccess, let data = ref as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    func exportOfflineFile() -> URL? {
        let snap = ProfileSnapshot5s(
            updatedAtISO: ISO8601DateFormatter().string(from: Date()),
            devicePlatform: "apple-iphone5s-ios12",
            themePresetRaw: ThemeStore5s.shared.current.rawValue,
            fontChoiceRaw: "Inter",
            liquidAquaEnabled: true,
            eqEnabled: AudioEngine5s.shared.eqEnabled,
            eq10BandGains: AudioEngine5s.shared.eqGains,
            favoriteFileNames: []
        )
        let enc = JSONEncoder()
        enc.outputFormatting = .prettyPrinted
        guard let data = try? enc.encode(snap) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyo5s_Profil.prostudyo")
        try? data.write(to: url, options: .atomic)
        return url
    }

    func importOfflineFile(url: URL) -> Bool {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let snap = try? JSONDecoder().decode(ProfileSnapshot5s.self, from: data) else { return false }
        apply(snap)
        return true
    }

    func apply(_ snap: ProfileSnapshot5s) {
        if let preset = ThemePreset5s(rawValue: snap.themePresetRaw) {
            ThemeStore5s.shared.current = preset
        }
        AudioEngine5s.shared.setEQEnabled(snap.eqEnabled)
        if snap.eq10BandGains.count == 10 {
            for (i, g) in snap.eq10BandGains.enumerated() {
                AudioEngine5s.shared.setEQGain(index: i, gain: g)
            }
        }
    }

    func pullFromSupabase(completion: @escaping (String) -> Void) {
        let base = loadSecret(account: "supabase_url").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let key = loadSecret(account: "supabase_anon_key")
        let token = loadSecret(account: "supabase_access_token")
        let uid = loadSecret(account: "supabase_user_id")
        guard base.hasPrefix("https://"), !key.isEmpty, !token.isEmpty, !uid.isEmpty,
              let url = URL(string: "\(base)/rest/v1/prostudyo_profiles?user_id=eq.\(uid)&select=profile_json") else {
            completion("Önce Supabase bilgilerini gir.")
            return
        }
        var req = URLRequest(url: url)
        req.setValue(key, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        URLSession.shared.dataTask(with: req) { data, _, err in
            DispatchQueue.main.async {
                guard err == nil, let data = data,
                      let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
                      let first = arr.first, let obj = first["profile_json"],
                      let pdata = try? JSONSerialization.data(withJSONObject: obj),
                      let snap = try? JSONDecoder().decode(ProfileSnapshot5s.self, from: pdata) else {
                    completion("Bulut profili çekilemedi.")
                    return
                }
                self.apply(snap)
                completion("Bulut profili uygulandı.")
            }
        }.resume()
    }
}
