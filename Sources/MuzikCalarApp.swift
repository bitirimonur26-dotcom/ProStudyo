import SwiftUI
import UIKit

final class ProStudyoAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        DiagnosticsTelemetryManager.shared.start()
        WidgetSnapshotBridge.shared.registerHomeScreenQuickActions()
        if let shortcutItem = launchOptions?[.shortcutItem] as? UIApplicationShortcutItem {
            handleShortcut(shortcutItem)
        }
        return true
    }

    func application(
        _ application: UIApplication,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let handled = handleShortcut(shortcutItem)
        completionHandler(handled)
    }

    @discardableResult
    private func handleShortcut(_ item: UIApplicationShortcutItem) -> Bool {
        let action: ProStudyoDeepLinkAction
        switch item.type {
        case "com.kisisel.prostudyo.playlast":
            action = .playLast
        case "com.kisisel.prostudyo.favorites":
            action = .playFavorites
        case "com.kisisel.prostudyo.studiomod":
            action = .openStudioMod
        default:
            return false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            NotificationCenter.default.post(name: .proStudyoShortcutAction, object: action)
        }
        return true
    }
}

@main
struct MuzikCalarApp: App {
    @UIApplicationDelegateAdaptor(ProStudyoAppDelegate.self) private var appDelegate
    @StateObject private var designStore = DesignStore()
    @StateObject private var audioEngine = AudioEngine()
    @StateObject private var studioManager = StudioManager()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showLaunchCinematic: Bool = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                .environmentObject(designStore)
                .environmentObject(audioEngine)
                .environmentObject(studioManager)
                .preferredColorScheme(designStore.preferredColorScheme)
                .onAppear {
                    DiagnosticsTelemetryManager.shared.start()
                    WidgetSnapshotBridge.shared.registerHomeScreenQuickActions()
                    ProStudyoFolderManager.shared.ensureFolderStructure()
                    SystemVolumeBridge.shared.ensureAttached()
                    audioEngine.refreshLibrary()
                    audioEngine.syncSystemIntegrationState()
                }
                .onOpenURL { url in
                    guard url.scheme?.lowercased() == "prostudyo" else { return }
                    let host = (url.host ?? "").lowercased()
                    if let action = ProStudyoDeepLinkAction(rawValue: host) {
                        NotificationCenter.default.post(name: .proStudyoShortcutAction, object: action)
                    }
                }
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        audioEngine.syncSystemIntegrationState()
                    } else {
                        audioEngine.updateCurrentOutputRoute()
                        audioEngine.updateNowPlayingInfo()
                    }
                }

                if showLaunchCinematic {
                    StudioBootCinematicView {
                        showLaunchCinematic = false
                    }
                    .transition(.opacity)
                    .zIndex(999)
                }
            }
        }
    }
}
