import SwiftUI
import Security
import UniformTypeIdentifiers

// ============================================================================
// ProStüdyo Shared Profile Sync Engine (v1.0)
// Çift Modlu Çapraz Platform Profil Senkronizasyonu (iOS 16 / iPhone 5s / Android / Windows 11)
// 1) Çevrimdışı: Tek dosya .prostudyo (JSON) dışa aktarım ve içe aktarım
// 2) Canlı Bulut: Ücretsiz Supabase Auth + PostgREST HTTPS API (Keychain korumalı)
// ============================================================================

struct ProStudyoProfileSnapshot: Codable {
    var schemaVersion: Int = 1
    var updatedAtISO: String
    var devicePlatform: String
    var themePresetRaw: String
    var fontChoiceRaw: String
    var liquidAquaEnabled: Bool
    var eqEnabled: Bool
    var eq10BandGains: [Float]
    var favoriteFileNames: [String]
    var playlists: [ProStudyoSyncPlaylist]
    var studioNotes: [ProStudyoSyncNote]

    struct ProStudyoSyncPlaylist: Codable {
        var name: String
        var icon: String
        var colorHex: String
        var songFileNames: [String]
    }

    struct ProStudyoSyncNote: Codable {
        var title: String
        var content: String
        var linkedSongFileName: String?
        var bpm: Int?
        var musicalKey: String?
        var updatedAtISO: String
    }
}

final class ProfileSyncKeychain {
    static let service = "com.kisisel.prostudyo.profilesync"

    static func save(_ value: String, account: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    static func load(account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

@MainActor
final class ProfileSyncManager: ObservableObject {
    static let shared = ProfileSyncManager()

    @Published var supabaseURL: String {
        didSet { ProfileSyncKeychain.save(supabaseURL.trimmingCharacters(in: .whitespacesAndNewlines), account: "supabase_url") }
    }
    @Published var supabaseAnonKey: String {
        didSet { ProfileSyncKeychain.save(supabaseAnonKey.trimmingCharacters(in: .whitespacesAndNewlines), account: "supabase_anon_key") }
    }
    @Published var signedInEmail: String {
        didSet { ProfileSyncKeychain.save(signedInEmail, account: "supabase_email") }
    }
    @Published var isBusy: Bool = false
    @Published var statusMessage: String = ""
    @Published var lastSyncText: String = UserDefaults.standard.string(forKey: "prostudyo_last_sync_text") ?? "Henüz senkronize edilmedi"

    private var accessToken: String {
        get { ProfileSyncKeychain.load(account: "supabase_access_token") }
        set { ProfileSyncKeychain.save(newValue, account: "supabase_access_token") }
    }

    private var userId: String {
        get { ProfileSyncKeychain.load(account: "supabase_user_id") }
        set { ProfileSyncKeychain.save(newValue, account: "supabase_user_id") }
    }

    var isSignedIn: Bool {
        !accessToken.isEmpty && !userId.isEmpty
    }

    var isSupabaseConfigured: Bool {
        supabaseURL.hasPrefix("https://") && supabaseAnonKey.count >= 20
    }

    private init() {
        self.supabaseURL = ProfileSyncKeychain.load(account: "supabase_url")
        self.supabaseAnonKey = ProfileSyncKeychain.load(account: "supabase_anon_key")
        self.signedInEmail = ProfileSyncKeychain.load(account: "supabase_email")
    }

    // MARK: - 1. Snapshot Build & Apply (Ortak Şema)

    func buildSnapshot(design: DesignStore, audioEngine: AudioEngine, studioManager: StudioManager) -> ProStudyoProfileSnapshot {
        let iso = ISO8601DateFormatter().string(from: Date())
        let pls = audioEngine.playlists.map { pl in
            ProStudyoProfileSnapshot.ProStudyoSyncPlaylist(
                name: pl.name,
                icon: pl.icon,
                colorHex: pl.colorHex,
                songFileNames: pl.songFileNames
            )
        }
        let notes = studioManager.notes.map { n in
            ProStudyoProfileSnapshot.ProStudyoSyncNote(
                title: n.title,
                content: n.content,
                linkedSongFileName: n.linkedSongFileName,
                bpm: n.bpm,
                musicalKey: n.musicalKey,
                updatedAtISO: ISO8601DateFormatter().string(from: n.updatedAt)
            )
        }
        return ProStudyoProfileSnapshot(
            schemaVersion: 1,
            updatedAtISO: iso,
            devicePlatform: "apple-ios16",
            themePresetRaw: design.config.preset.rawValue,
            fontChoiceRaw: design.config.fontChoice.rawValue,
            liquidAquaEnabled: design.config.liquidAquaEnabled,
            eqEnabled: audioEngine.eqEnabled,
            eq10BandGains: audioEngine.eq10BandGains,
            favoriteFileNames: Array(audioEngine.favoriteFileNames).sorted(),
            playlists: pls,
            studioNotes: notes
        )
    }

    func applySnapshot(_ snap: ProStudyoProfileSnapshot, design: DesignStore, audioEngine: AudioEngine, studioManager: StudioManager) {
        if let preset = ThemePreset(rawValue: snap.themePresetRaw) {
            design.config.preset = preset
        }
        if let font = AppFontChoice(rawValue: snap.fontChoiceRaw) {
            design.config.fontChoice = font
        }
        design.config.liquidAquaEnabled = snap.liquidAquaEnabled
        audioEngine.toggleEQ(snap.eqEnabled)
        if snap.eq10BandGains.count == 10 {
            for (idx, gain) in snap.eq10BandGains.enumerated() {
                audioEngine.set10BandGain(index: idx, gain: gain)
            }
        }
        for fileName in snap.favoriteFileNames {
            if !audioEngine.favoriteFileNames.contains(fileName),
               let song = audioEngine.songs.first(where: { $0.fileName == fileName }) {
                audioEngine.toggleFavorite(song)
            }
        }
        for pl in snap.playlists {
            if let existing = audioEngine.playlists.first(where: { $0.name.lowercased() == pl.name.lowercased() }) {
                for fn in pl.songFileNames where !existing.songFileNames.contains(fn) {
                    if let song = audioEngine.songs.first(where: { $0.fileName == fn }) {
                        audioEngine.addSong(song, to: existing.id)
                    }
                }
            } else {
                audioEngine.createPlaylist(name: pl.name, icon: pl.icon, colorHex: pl.colorHex, patternRaw: "solid")
                if let created = audioEngine.playlists.last {
                    for fn in pl.songFileNames {
                        if let song = audioEngine.songs.first(where: { $0.fileName == fn }) {
                            audioEngine.addSong(song, to: created.id)
                        }
                    }
                }
            }
        }
        for n in snap.studioNotes {
            if !studioManager.notes.contains(where: { $0.title.lowercased() == n.title.lowercased() && $0.content == n.content }) {
                let newNote = StudioNote(
                    title: n.title,
                    content: n.content,
                    bpm: n.bpm,
                    musicalKey: n.musicalKey ?? "",
                    linkedSongFileName: n.linkedSongFileName
                )
                studioManager.notes.insert(newNote, at: 0)
                studioManager.saveNotes()
            }
        }
        markSynced("Profil uygulandı")
    }

    // MARK: - 2. Offline .prostudyo File Export / Import

    func exportOfflineProfileFile(design: DesignStore, audioEngine: AudioEngine, studioManager: StudioManager) -> URL? {
        let snap = buildSnapshot(design: design, audioEngine: audioEngine, studioManager: studioManager)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(snap) else {
            statusMessage = "Profil dosyası oluşturulamadı."
            return nil
        }
        let stamp = Int(Date().timeIntervalSince1970)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyo_Profil_\(stamp).prostudyo")
        do {
            try data.write(to: url, options: .atomic)
            statusMessage = "Çevrimdışı profil dosyası (.prostudyo) hazır."
            return url
        } catch {
            statusMessage = "Dosya yazma hatası: \(error.localizedDescription)"
            return nil
        }
    }

    func importOfflineProfileFile(url: URL, design: DesignStore, audioEngine: AudioEngine, studioManager: StudioManager) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let snap = try JSONDecoder().decode(ProStudyoProfileSnapshot.self, from: data)
            applySnapshot(snap, design: design, audioEngine: audioEngine, studioManager: studioManager)
            statusMessage = "Çevrimdışı .prostudyo profili başarıyla yüklendi (\(snap.devicePlatform))."
        } catch {
            statusMessage = "Geçersiz .prostudyo dosyası: \(error.localizedDescription)"
        }
    }

    // MARK: - 3. Supabase Live Cloud Auth & Sync (HTTPS Only)

    func signInOrSignUp(email: String, password: String, isSignUp: Bool) async {
        guard isSupabaseConfigured else {
            statusMessage = "Önce geçerli HTTPS Supabase URL ve Anon Key gir."
            return
        }
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmail.isEmpty, password.count >= 6 else {
            statusMessage = "Geçerli bir e-posta ve en az 6 karakterli şifre gir."
            return
        }
        isBusy = true
        defer { isBusy = false }

        let base = supabaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let endpoint = isSignUp ? "\(base)/auth/v1/signup" : "\(base)/auth/v1/token?grant_type=password"
        guard let url = URL(string: endpoint) else {
            statusMessage = "Geçersiz Supabase URL."
            return
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        let body: [String: String] = ["email": cleanEmail, "password": password]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard (200...299).contains(code),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                statusMessage = "Giriş/Kayıt başarısız (HTTP \(code)). Bilgileri kontrol et."
                return
            }
            if let token = obj["access_token"] as? String,
               let userObj = obj["user"] as? [String: Any],
               let uid = userObj["id"] as? String {
                self.accessToken = token
                self.userId = uid
                self.signedInEmail = cleanEmail
                statusMessage = "Supabase hesabına bağlanıldı: \(cleanEmail)"
            } else if isSignUp {
                statusMessage = "Kayıt alındı. E-posta onayından sonra Giriş Yap'a dokun."
            } else {
                statusMessage = "Oturum anahtarı alınamadı."
            }
        } catch {
            statusMessage = "Bağlantı hatası: \(error.localizedDescription)"
        }
    }

    func signOut() {
        accessToken = ""
        userId = ""
        signedInEmail = ""
        statusMessage = "Bulut oturumu kapatıldı."
    }

    func pushProfileToSupabase(design: DesignStore, audioEngine: AudioEngine, studioManager: StudioManager) async {
        guard isSupabaseConfigured, isSignedIn else {
            statusMessage = "Önce Supabase hesabına giriş yap."
            return
        }
        isBusy = true
        defer { isBusy = false }

        let snap = buildSnapshot(design: design, audioEngine: audioEngine, studioManager: studioManager)
        guard let snapData = try? JSONEncoder().encode(snap),
              let snapObj = try? JSONSerialization.jsonObject(with: snapData) else {
            statusMessage = "Profil kodlanamadı."
            return
        }

        let base = supabaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(base)/rest/v1/prostudyo_profiles?on_conflict=user_id") else { return }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")

        let payload: [String: Any] = [
            "user_id": userId,
            "profile_json": snapObj,
            "updated_at": snap.updatedAtISO
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: payload)

        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if (200...299).contains(code) {
                markSynced("Buluta yüklendi")
                statusMessage = "Profil buluta kaydedildi (iPhone 5s / Android / Windows hazır)."
            } else {
                statusMessage = "Bulut yükleme hatası (HTTP \(code)). SQL tablosunu kontrol et."
            }
        } catch {
            statusMessage = "Ağ hatası: \(error.localizedDescription)"
        }
    }

    func pullProfileFromSupabase(design: DesignStore, audioEngine: AudioEngine, studioManager: StudioManager) async {
        guard isSupabaseConfigured, isSignedIn else {
            statusMessage = "Önce Supabase hesabına giriş yap."
            return
        }
        isBusy = true
        defer { isBusy = false }

        let base = supabaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(base)/rest/v1/prostudyo_profiles?user_id=eq.\(userId)&select=profile_json") else { return }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 15
        req.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard (200...299).contains(code),
                  let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
                  let first = arr.first,
                  let profileObj = first["profile_json"],
                  let profileData = try? JSONSerialization.data(withJSONObject: profileObj) else {
                statusMessage = "Bulutta kayıtlı profil bulunamadı (HTTP \(code))."
                return
            }
            let snap = try JSONDecoder().decode(ProStudyoProfileSnapshot.self, from: profileData)
            applySnapshot(snap, design: design, audioEngine: audioEngine, studioManager: studioManager)
            statusMessage = "Bulut profili çekildi ve uygulandı (\(snap.devicePlatform))."
        } catch {
            statusMessage = "Buluttan çekme hatası: \(error.localizedDescription)"
        }
    }

    private func markSynced(_ label: String) {
        let f = DateFormatter()
        f.dateFormat = "dd.MM HH:mm"
        let text = "\(label) · \(f.string(from: Date()))"
        lastSyncText = text
        UserDefaults.standard.set(text, forKey: "prostudyo_last_sync_text")
    }
}

// MARK: - Profile Sync Sheet UI (4 Tema Uyumlu)
struct ProfileSyncSheet: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @ObservedObject private var sync = ProfileSyncManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var emailInput: String = ""
    @State private var passwordInput: String = ""
    @State private var shareFileURL: URL? = nil
    @State private var showImportPicker: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Üst Durum Kartı
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundColor(design.cyan)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Ortak Profil & Senkronizasyon")
                                .font(design.font(15, weight: .bold))
                                .foregroundColor(design.textPrimary)
                            Text("iPhone 5s · iPhone 16 · Android 8+ · Windows 11")
                                .font(design.font(11))
                                .foregroundColor(design.textSecondary)
                            Text(sync.lastSyncText)
                                .font(design.font(10.5, weight: .semibold))
                                .foregroundColor(design.cyan)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(design.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))

                    // 1. Çevrimdışı .prostudyo Dosyası
                    VStack(alignment: .leading, spacing: 10) {
                        Label("1. Çevrimdışı Profil Yedeği (.prostudyo)", systemImage: "doc.badge.arrow.up")
                            .font(design.font(13.5, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        Text("Hesap açmadan 4 temanı, EQ ayarlarını, listelerini ve notlarını tek dosya olarak diğer cihazlarına aktar.")
                            .font(design.font(11.5))
                            .foregroundColor(design.textSecondary)

                        HStack(spacing: 10) {
                            Button {
                                shareFileURL = sync.exportOfflineProfileFile(design: design, audioEngine: audioEngine, studioManager: studioManager)
                            } label: {
                                Label("Dışa Aktar", systemImage: "square.and.arrow.up")
                                    .font(design.font(12, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(design.accent, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(TactilePlainButtonStyle())

                            Button {
                                showImportPicker = true
                            } label: {
                                Label("Profil Yükle", systemImage: "square.and.arrow.down")
                                    .font(design.font(12, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(design.elevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(design.border, lineWidth: 1))
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                    }
                    .padding(14)
                    .background(design.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))

                    // 2. Canlı Bulut Senkronizasyonu (Supabase)
                    VStack(alignment: .leading, spacing: 10) {
                        Label("2. Canlı Bulut Profili (Supabase)", systemImage: "icloud.and.arrow.up")
                            .font(design.font(13.5, weight: .bold))
                            .foregroundColor(design.textPrimary)

                        TextField("https://PROJE.supabase.co", text: $sync.supabaseURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(design.font(12))
                            .padding(10)
                            .background(design.elevated, in: RoundedRectangle(cornerRadius: 10))
                            .foregroundColor(design.textPrimary)

                        SecureField("Supabase Anon Key (Keychain'de saklanır)", text: $sync.supabaseAnonKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(design.font(12))
                            .padding(10)
                            .background(design.elevated, in: RoundedRectangle(cornerRadius: 10))
                            .foregroundColor(design.textPrimary)

                        if sync.isSignedIn {
                            HStack {
                                Label(sync.signedInEmail, systemImage: "checkmark.seal.fill")
                                    .font(design.font(12, weight: .bold))
                                    .foregroundColor(.green)
                                Spacer()
                                Button("Çıkış") { sync.signOut() }
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(design.accent)
                            }
                            .padding(.top, 4)

                            HStack(spacing: 10) {
                                Button {
                                    Task { await sync.pushProfileToSupabase(design: design, audioEngine: audioEngine, studioManager: studioManager) }
                                } label: {
                                    Label("Buluta Yükle", systemImage: "icloud.and.arrow.up.fill")
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(design.cyan, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                                .disabled(sync.isBusy)

                                Button {
                                    Task { await sync.pullProfileFromSupabase(design: design, audioEngine: audioEngine, studioManager: studioManager) }
                                } label: {
                                    Label("Buluttan Çek", systemImage: "icloud.and.arrow.down.fill")
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(design.studio, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                                .disabled(sync.isBusy)
                            }
                        } else {
                            TextField("E-posta adresin", text: $emailInput)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(design.font(12))
                                .padding(10)
                                .background(design.elevated, in: RoundedRectangle(cornerRadius: 10))
                                .foregroundColor(design.textPrimary)

                            SecureField("Şifre (en az 6 karakter)", text: $passwordInput)
                                .font(design.font(12))
                                .padding(10)
                                .background(design.elevated, in: RoundedRectangle(cornerRadius: 10))
                                .foregroundColor(design.textPrimary)

                            HStack(spacing: 10) {
                                Button {
                                    Task { await sync.signInOrSignUp(email: emailInput, password: passwordInput, isSignUp: false) }
                                } label: {
                                    Text(sync.isBusy ? "Bağlanıyor..." : "Giriş Yap")
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(design.accent, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                                .disabled(sync.isBusy)

                                Button {
                                    Task { await sync.signInOrSignUp(email: emailInput, password: passwordInput, isSignUp: true) }
                                } label: {
                                    Text("Kayıt Ol")
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(design.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(design.elevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(design.border, lineWidth: 1))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                                .disabled(sync.isBusy)
                            }
                        }
                    }
                    .padding(14)
                    .background(design.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))

                    if !sync.statusMessage.isEmpty {
                        Text(sync.statusMessage)
                            .font(design.font(12, weight: .semibold))
                            .foregroundColor(design.cyan)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(design.surface, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(16)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("Profil & Senkronizasyon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .foregroundColor(design.accent)
                }
            }
        }
        .preferredColorScheme(design.preferredColorScheme)
        .sheet(isPresented: Binding(get: { shareFileURL != nil }, set: { if !$0 { shareFileURL = nil } })) {
            if let url = shareFileURL {
                ShareSheet(items: [url])
            }
        }
        .fileImporter(isPresented: $showImportPicker, allowedContentTypes: [.data, .json]) { result in
            if case .success(let url) = result {
                sync.importOfflineProfileFile(url: url, design: design, audioEngine: audioEngine, studioManager: studioManager)
            }
        }
    }
}
