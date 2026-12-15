import Foundation
import AVFoundation
import MediaPlayer
import UIKit
import Security

// MARK: - Çift Yönlü iOS Donanım Ses Seviyesi Köprüsü (v5.3)

/// Uygulama içi ses kaydırıcısı (HiddenVerticalVolumeFader) ve sessize alma (toggleMute) ile
/// iPhone'un gerçek sistem sesini (yan tuşlar, Denetim Merkezi, Kilit Ekranı) 1:1 çift yönlü senkronlar.
final class SystemVolumeBridge {
    static let shared = SystemVolumeBridge()

    private var hiddenVolumeView: MPVolumeView?
    private weak var hardwareSlider: UISlider?
    private var lastProgrammaticSetAt: Date = .distantPast

    /// Programatik sistem sesi yazıldıktan hemen sonraki kısa pencerede KVO geri besleme döngüsünü yumuşatır.
    var isRecentlyProgrammaticallyUpdated: Bool {
        Date().timeIntervalSince(lastProgrammaticSetAt) < 0.12
    }

    private init() {}

    /// Gizli MPVolumeView'ı aktif UIWindow'a bir kez güvenli şekilde bağlar.
    func ensureAttached() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if let existing = self.hiddenVolumeView, existing.superview != nil {
                if self.hardwareSlider == nil {
                    self.hardwareSlider = Self.findVolumeSlider(in: existing)
                }
                return
            }

            let volumeView = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 1, height: 1))
            volumeView.alpha = 0.0001
            volumeView.isUserInteractionEnabled = false
            volumeView.clipsToBounds = true

            if let window = Self.activeKeyWindow() {
                window.addSubview(volumeView)
            }

            self.hiddenVolumeView = volumeView
            self.hardwareSlider = Self.findVolumeSlider(in: volumeView)
        }
    }

    /// iPhone'un gerçek donanım sistem sesini (0.0 ... 1.0) ayarlar.
    func setSystemVolume(_ value: Float) {
        let clamped = max(0.0, min(1.0, value))
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.ensureAttached()
            guard let slider = self.hardwareSlider ?? self.hiddenVolumeView.flatMap({ Self.findVolumeSlider(in: $0) }) else {
                return
            }
            self.hardwareSlider = slider
            self.lastProgrammaticSetAt = Date()
            if abs(slider.value - clamped) > 0.003 {
                slider.setValue(clamped, animated: false)
                slider.sendActions(for: .valueChanged)
            }
        }
    }

    /// Mevcut iOS sistem ses seviyesini döndürür.
    var currentSystemVolume: Float {
        max(0.0, min(1.0, AVAudioSession.sharedInstance().outputVolume))
    }

    private static func findVolumeSlider(in view: UIView) -> UISlider? {
        for subview in view.subviews {
            if let slider = subview as? UISlider {
                return slider
            }
            if let nested = findVolumeSlider(in: subview) {
                return nested
            }
        }
        return nil
    }

    private static func activeKeyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        if let activeScene = scenes.first(where: { $0.activationState == .foregroundActive }),
           let key = activeScene.windows.first(where: { $0.isKeyWindow }) ?? activeScene.windows.first {
            return key
        }
        return scenes.first?.windows.first
    }
}

// MARK: - Referans Sayaçlı Ekran Uyanık Tutma Yöneticisi (Teleprompter / DJ / Tam Ekran Söz)

/// Birden fazla performans ekranı aynı anda açıkken `isIdleTimerDisabled` çakışmasını önler.
final class ScreenAwakeManager {
    static let shared = ScreenAwakeManager()
    private var activeReasons: Set<String> = []

    private init() {
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { _ in
            // Arka planda ekran kilidi asla devre dışı kalmaz (OLED yanması & cep ısınması koruması)
            UIApplication.shared.isIdleTimerDisabled = false
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            UIApplication.shared.isIdleTimerDisabled = !self.activeReasons.isEmpty
        }
    }

    func acquire(reason: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.activeReasons.insert(reason)
            UIApplication.shared.isIdleTimerDisabled = true
        }
    }

    func release(reason: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.activeReasons.remove(reason)
            if self.activeReasons.isEmpty {
                UIApplication.shared.isIdleTimerDisabled = false
            }
        }
    }
}

// MARK: - Sistem Dokunsal Geri Bildirim (Haptics)

enum SystemHaptics {
    private static let lightGen = UIImpactFeedbackGenerator(style: .light)
    private static let rigidGen = UIImpactFeedbackGenerator(style: .rigid)

    static func lightTap() {
        DispatchQueue.main.async {
            lightGen.impactOccurred(intensity: 0.65)
        }
    }

    static func boundarySnap() {
        DispatchQueue.main.async {
            rigidGen.impactOccurred(intensity: 0.85)
        }
    }
}


// MARK: - iOS Donanım Keychain Güvenli Anahtar Deposu (Apple App Store Güvenlik Standardı)

/// API anahtarları ve hassas belirteçleri düz metin UserDefaults yerine
/// donanım şifrelemeli iOS Keychain (kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly) içinde saklar.
enum SecureKeychainStore {
    private static let service = "com.kisisel.prostudyo.secure"

    static func save(_ value: String, account: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        delete(account: account)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func load(account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let text = String(data: data, encoding: .utf8) else {
            return ""
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
