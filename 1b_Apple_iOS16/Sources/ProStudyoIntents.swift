import Foundation
import AppIntents
import UIKit
import MediaPlayer
import AVFoundation

// MARK: - 1. Siri, Kilit Ekranı Kısayolları & Widget Veri Köprüsü (AppIntents — iOS 16+)

enum ProStudyoDeepLinkAction: String {
    case playLast = "play_last"
    case playFavorites = "play_favorites"
    case openStudioMod = "open_studiomod"
    case togglePlayPause = "toggle_play_pause"
}

extension Notification.Name {
    static let proStudyoShortcutAction = Notification.Name("ProStudyoShortcutActionNotification")
}

struct WidgetPlaybackSnapshot: Codable {
    var songTitle: String
    var artist: String
    var isPlaying: Bool
    var duration: TimeInterval
    var currentTime: TimeInterval
    var updatedAt: Date
}

final class WidgetSnapshotBridge {
    static let shared = WidgetSnapshotBridge()
    private let fileName = "prostudyo_widget_snapshot.json"

    private var snapshotURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
            .appendingPathComponent(fileName)
    }

    func save(songTitle: String, artist: String, isPlaying: Bool, duration: TimeInterval, currentTime: TimeInterval) {
        let snap = WidgetPlaybackSnapshot(
            songTitle: songTitle,
            artist: artist,
            isPlaying: isPlaying,
            duration: duration,
            currentTime: currentTime,
            updatedAt: Date()
        )
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: snapshotURL, options: .atomic)
        }
    }

    func registerHomeScreenQuickActions() {
        DispatchQueue.main.async {
            UIApplication.shared.shortcutItems = [
                UIApplicationShortcutItem(
                    type: ProStudyoDeepLinkAction.playLast.rawValue,
                    localizedTitle: "Son Şarkıyı Çal",
                    localizedSubtitle: "Kaldığın yerden devam et",
                    icon: UIApplicationShortcutIcon(systemImageName: "play.circle.fill")
                ),
                UIApplicationShortcutItem(
                    type: ProStudyoDeepLinkAction.playFavorites.rawValue,
                    localizedTitle: "Favorileri Çal",
                    localizedSubtitle: "Beğendiğin parçaları başlat",
                    icon: UIApplicationShortcutIcon(systemImageName: "heart.fill")
                ),
                UIApplicationShortcutItem(
                    type: ProStudyoDeepLinkAction.openStudioMod.rawValue,
                    localizedTitle: "StüdyoMod Aç",
                    localizedSubtitle: "Hızlı söz & vokal kaydı",
                    icon: UIApplicationShortcutIcon(systemImageName: "waveform.and.mic")
                )
            ]
        }
    }
}

@available(iOS 16.0, *)
struct PlayLastSongIntent: AppIntent {
    static var title: LocalizedStringResource = "Son Şarkıyı Çal"
    static var description = IntentDescription("ProStüdyo'da son çalan şarkıyı kaldığı yerden başlatır.")
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            NotificationCenter.default.post(
                name: .proStudyoShortcutAction,
                object: ProStudyoDeepLinkAction.playLast,
                userInfo: ["action": ProStudyoDeepLinkAction.playLast.rawValue]
            )
        }
        return .result(dialog: "ProStüdyo'da son şarkı başlatılıyor.")
    }
}

@available(iOS 16.0, *)
struct PlayFavoritesIntent: AppIntent {
    static var title: LocalizedStringResource = "Favorileri Çal"
    static var description = IntentDescription("ProStüdyo favori şarkılarını çalmaya başlar.")
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            NotificationCenter.default.post(
                name: .proStudyoShortcutAction,
                object: ProStudyoDeepLinkAction.playFavorites,
                userInfo: ["action": ProStudyoDeepLinkAction.playFavorites.rawValue]
            )
        }
        return .result(dialog: "Favori şarkıların çalınıyor.")
    }
}

@available(iOS 16.0, *)
struct OpenStudioModIntent: AppIntent {
    static var title: LocalizedStringResource = "StüdyoMod Aç"
    static var description = IntentDescription("ProStüdyo StüdyoMod kayıt ve söz ekranını doğrudan açar.")
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            NotificationCenter.default.post(
                name: .proStudyoShortcutAction,
                object: ProStudyoDeepLinkAction.openStudioMod,
                userInfo: ["action": ProStudyoDeepLinkAction.openStudioMod.rawValue]
            )
        }
        return .result(dialog: "StüdyoMod açılıyor.")
    }
}

@available(iOS 17.0, *)
struct ProStudyoAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PlayLastSongIntent(),
            phrases: [
                "\(.applicationName) ile son şarkıyı çal",
                "\(.applicationName) müziği devam ettir"
            ],
            shortTitle: "Son Şarkıyı Çal",
            systemImageName: "play.circle.fill"
        )
        AppShortcut(
            intent: PlayFavoritesIntent(),
            phrases: [
                "\(.applicationName) favorileri çal",
                "\(.applicationName) favorilerimi aç"
            ],
            shortTitle: "Favorileri Çal",
            systemImageName: "heart.fill"
        )
        AppShortcut(
            intent: OpenStudioModIntent(),
            phrases: [
                "\(.applicationName) StüdyoMod aç",
                "\(.applicationName) kayıt başlat"
            ],
            shortTitle: "StüdyoMod",
            systemImageName: "waveform.and.mic"
        )
    }
}

// MARK: - 2. CarPlay / Araç İçi Medya & Direksiyon Kontrol Köprüsü

final class CarPlayAudioBridge {
    static let shared = CarPlayAudioBridge()

    var isCarPlayAudioRouteActive: Bool {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        return outputs.contains { $0.portType == .carAudio || $0.portName.lowercased().contains("carplay") }
    }

    func publishCarPlayQueueMetadata(currentIndex: Int, totalCount: Int, nowPlayingInfo: inout [String: Any]) {
        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackQueueIndex] = max(0, currentIndex)
        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackQueueCount] = max(1, totalCount)
    }
}
