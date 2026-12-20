import Foundation
import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit

// MARK: - Models

struct Song: Identifiable, Codable, Equatable {
    let id: UUID
    let fileName: String
    var title: String
    var artist: String
    var duration: TimeInterval
    var dateAdded: Date
    var folderCategory: String
    var playCount: Int
    var isDemoted: Bool
    var externalBookmarkData: Data?
    var originalPathDisplay: String?
    var isTransientLink: Bool = false

    var isExternalInPlace: Bool {
        externalBookmarkData != nil
    }

    var fileURL: URL {
        if let bm = externalBookmarkData {
            var isStale = false
            if let resolved = try? URL(resolvingBookmarkData: bm, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale) {
                return resolved
            }
        }
        let fm = FileManager.default
        let fmMgr = ProStudyoFolderManager.shared
        let candidates = [
            fmMgr.songsFolderURL.appendingPathComponent(fileName),
            fmMgr.beatsFolderURL.appendingPathComponent(fileName),
            AudioEngine.musicDirectory.appendingPathComponent(fileName)
        ]
        for url in candidates where fm.fileExists(atPath: url.path) {
            return url
        }
        return folderCategory == "Beat"
            ? fmMgr.beatsFolderURL.appendingPathComponent(fileName)
            : fmMgr.songsFolderURL.appendingPathComponent(fileName)
    }

    var prettyOriginalLocation: String {
        let raw = originalPathDisplay ?? fileURL.path
        if let range = raw.range(of: "/Documents/") {
            let rel = String(raw[range.upperBound...])
            return "iPhone'umda / " + rel
        }
        if let range = raw.range(of: "File Provider Storage/") {
            let rel = String(raw[range.upperBound...])
            return "Dosyalar / " + rel
        }
        let parent = URL(fileURLWithPath: raw).deletingLastPathComponent().lastPathComponent
        return parent.isEmpty ? fileName : "\(parent) / \(fileName)"
    }

    init(
        id: UUID = UUID(),
        fileName: String,
        title: String,
        artist: String = "Bilinmeyen Sanatçı",
        duration: TimeInterval = 0,
        dateAdded: Date = Date(),
        folderCategory: String = "Şarkılar",
        playCount: Int = 0,
        isDemoted: Bool = false,
        externalBookmarkData: Data? = nil,
        originalPathDisplay: String? = nil,
        isTransientLink: Bool = false
    ) {
        self.id = id
        self.fileName = fileName
        self.title = title
        self.artist = artist
        self.duration = duration
        self.dateAdded = dateAdded
        self.folderCategory = folderCategory
        self.playCount = playCount
        self.isDemoted = isDemoted
        self.externalBookmarkData = externalBookmarkData
        self.originalPathDisplay = originalPathDisplay
        self.isTransientLink = isTransientLink
    }

    enum CodingKeys: String, CodingKey {
        case id, fileName, title, artist, duration, dateAdded, folderCategory, playCount, isDemoted, externalBookmarkData, originalPathDisplay
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        fileName = try c.decode(String.self, forKey: .fileName)
        title = try c.decode(String.self, forKey: .title)
        artist = try c.decodeIfPresent(String.self, forKey: .artist) ?? "Bilinmeyen Sanatçı"
        duration = try c.decodeIfPresent(TimeInterval.self, forKey: .duration) ?? 0
        dateAdded = try c.decodeIfPresent(Date.self, forKey: .dateAdded) ?? Date()
        folderCategory = try c.decodeIfPresent(String.self, forKey: .folderCategory) ?? "Şarkılar"
        playCount = try c.decodeIfPresent(Int.self, forKey: .playCount) ?? 0
        isDemoted = try c.decodeIfPresent(Bool.self, forKey: .isDemoted) ?? false
        externalBookmarkData = try c.decodeIfPresent(Data.self, forKey: .externalBookmarkData)
        originalPathDisplay = try c.decodeIfPresent(String.self, forKey: .originalPathDisplay)
    }
}

struct Playlist: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var songFileNames: [String]
    var createdAt: Date
    var icon: String
    var colorHex: String
    var patternRaw: String

    init(id: UUID = UUID(), name: String, songFileNames: [String] = [], createdAt: Date = Date(), icon: String = "🎧", colorHex: String = "#F55C73", patternRaw: String = "Gradyan") {
        self.id = id
        self.name = name
        self.songFileNames = songFileNames
        self.createdAt = createdAt
        self.icon = icon
        self.colorHex = colorHex
        self.patternRaw = patternRaw
    }

    enum CodingKeys: String, CodingKey {
        case id, name, songFileNames, createdAt, icon, colorHex, patternRaw
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        songFileNames = try c.decodeIfPresent([String].self, forKey: .songFileNames) ?? []
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "🎧"
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#F55C73"
        patternRaw = try c.decodeIfPresent(String.self, forKey: .patternRaw) ?? "Gradyan"
    }
}

struct PlaylistBackup: Codable {
    var version: Int = 3
    var exportedAt: Date = Date()
    var playlists: [Playlist]
    var favoriteFileNames: [String]
}

struct LyricLine: Identifiable, Equatable {
    let id = UUID()
    let time: TimeInterval
    let text: String
}

struct EQPreset: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let gains: [Float] // 60Hz, 230Hz, 910Hz, 4kHz, 14kHz
}

enum LibrarySortOption: String, CaseIterable, Identifiable {
    case artist = "Sanatçı"
    case titleAZ = "A–Z (Şarkı)"
    case newest = "En Yeni"
    case mostPlayed = "En Çok Dinlenen"
    var id: String { rawValue }
}

enum RepeatMode: String, CaseIterable {
    case off = "Kapalı"
    case all = "Tümü"
    case one = "Tek Şarkı"

    var icon: String {
        switch self {
        case .off: return "repeat"
        case .all: return "repeat"
        case .one: return "repeat.1"
        }
    }
}

struct SongVersionGroup: Identifiable, Equatable {
    let id: String
    let displayTitle: String
    let songs: [Song]
}

// MARK: - AudioEngine

final class AudioEngine: NSObject, ObservableObject {
    static let musicDirectory: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("MusicFiles", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    // MARK: Published State
    @Published var songs: [Song] = []
    @Published var playlists: [Playlist] = []
    @Published var favoriteFileNames: Set<String> = []
    @Published var upNextQueue: [Song] = []
    @Published var sortOption: LibrarySortOption = .newest

    @Published var currentSong: Song?
    @Published var currentArtwork: UIImage?
    @Published var isPlaying: Bool = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var formatBadge: String = ""

    @Published var isShuffle: Bool = false {
        didSet { syncRemoteCommandStates() }
    }
    @Published var repeatMode: RepeatMode = .off {
        didSet { syncRemoteCommandStates() }
    }
    @Published var playbackRate: Float = 1.0
    @Published var crossfadeDuration: Double = 0.0

    // A-B Loop (Stüdyo & Prova için)
    @Published var abLoopStart: TimeInterval? = nil
    @Published var abLoopEnd: TimeInterval? = nil
    @Published var isABLoopEnabled: Bool = false

    // Active Output Route (Tek tuşla cihaz değişimi göstergesi)
    @Published var currentOutputName: String = "iPhone"
    @Published var currentOutputIcon: String = "iphone"
    @Published var currentOutputPathInfo: AudioOutputPathInfo = AudioOutputPathInfo.current()

    // EQ
    // v3.0 Player & Studio Pro Features
    @Published var pinnedFileNames: Set<String> = []
    @Published var currentWaveform: [Float] = []
    @Published var currentSections: [SongSection] = []
    @Published var ambientColorHex: String = "#F55C73"
    @Published var autoLevelEnabled: Bool = true
    @Published var autoMixEnabled: Bool = false
    @Published var groupVersionsEnabled: Bool = false
    @Published var pitchSemitones: Float = 0.0 // -12...+12 yarım ton
    @Published var metronomeEnabled: Bool = false
    @Published var metronomeBPM: Int = 92
    @Published var countInBeat: Int = 0 // 0 = yok, 1..4 = geri sayım

    @Published var eqEnabled: Bool = true
    @Published var vocalReductionAmount: Float = 0.0 // 0.0...1.0 Karaoke vokal kısma
    @Published var isPreparingKaraokeTrack: Bool = false
    @Published var playCounts: [String: Int] = [:]
    @Published var libraryFilter: String = "Tümü"
    @Published var eqGains: [Float] = [0, 0, 0, 0, 0]
    @Published var parametric10BandEnabled: Bool = true
    @Published var eq10BandGains: [Float] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    @Published var selectedHeadphonePreset: HeadphoneEQPreset = .flat
    @Published var spectrumBands: [CGFloat] = Array(repeating: 0.08, count: 16)
    @Published var vuLeftDB: Float = -20.0
    @Published var vuRightDB: Float = -20.0
    @Published var vuLeftPeakDB: Float = -20.0
    @Published var vuRightPeakDB: Float = -20.0
    private var smoothedVULeftDB: Float = -20.0
    private var smoothedVURightDB: Float = -20.0
    @Published var crossfeedEnabled: Bool = false
    @Published var crossfeedStrength: Float = 0.35
    @Published var alcEnabled: Bool = false
    @Published var subsonicFilterEnabled: Bool = false
    @Published var stereoBalance: Float = 0.0
    @Published var monoOutputEnabled: Bool = false
    @Published var gaplessEnabled: Bool = true
    @Published var skipSilenceEnabled: Bool = false
    @Published var replayGainMode: ReplayGainMode = .off
    @Published var activeReplayGainInfo: String? = nil
    @Published var bufferProfile: AudioBufferProfile = .ultraStablePlayback
    @Published var nativeSampleRateMatching: Bool = true
    @Published var thermalStateLabel: String = "Serin"
    @Published var isThermalThrottling: Bool = false
    @Published var isLowPowerMode: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Published var routeRecoveryCount: Int = 0
    @Published var selectedPresetName: String = "Düz (Flat)"

    // Sleep Timer
    @Published var sleepTimerRemaining: TimeInterval? = nil
    @Published var stopAfterCurrentTrack: Bool = false

    // Synced Lyrics
    @Published var lyrics: [LyricLine] = []

    // Status Banner
    @Published var statusMessage: String? = nil

    // EQ Presets (10 genre presets: 60Hz, 230Hz, 910Hz, 4kHz, 14kHz)
    static let eqFrequencies: [Float] = [60, 230, 910, 4000, 14000]
    static let eqPresetList: [EQPreset] = [
        EQPreset(name: "Düz (Referans)", gains: [0, 0, 0, 0, 0]),
        EQPreset(name: "Stüdyo Master", gains: [3.0, 1.5, 0.5, 2.5, 3.0]),
        EQPreset(name: "Hip-Hop / Boom-Bap", gains: [5.5, 2.5, -0.5, 2.0, 3.5]),
        EQPreset(name: "Derin 808 Bas", gains: [6.5, 3.5, 0.0, 1.0, 2.0]),
        EQPreset(name: "Vokal Netliği", gains: [-0.5, 0.5, 3.5, 4.0, 2.5]),
        EQPreset(name: "Akustik / Canlı", gains: [2.0, 1.5, 1.0, 2.5, 3.5]),
        EQPreset(name: "Gece / Kulaklık", gains: [4.0, 2.0, 0.5, 1.5, 2.5]),
        EQPreset(name: "Elektronik / Club", gains: [5.0, 2.0, -0.5, 3.0, 4.5]),
        EQPreset(name: "Rock / Güçlü", gains: [3.5, 1.0, 2.0, 3.5, 2.5]),
        EQPreset(name: "Podcast / Söz", gains: [-1.5, 1.0, 4.0, 3.5, 1.5])
    ]

    // MARK: Private Audio Graph
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 5)
    private let parametricEQNode = AVAudioUnitEQ(numberOfBands: 10)
    private let audiophileEQNode = AVAudioUnitEQ(numberOfBands: 4)
    private let crossfeedReverb = AVAudioUnitReverb()
    private static let parametric10Freqs: [Float] = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    private var isSpectrumTapInstalled: Bool = false
    private var wantsSpectrumMonitoring: Bool = false
    private var lastSpectrumDispatchTime: CFTimeInterval = 0
    private var isAppInBackground: Bool = false
    private var idleEngineSleepWorkItem: DispatchWorkItem? = nil
    private let eq10BandKey = "mc_eq10_gains_v43"
    private let headphonePresetKey = "mc_headphone_preset_v43" 
    private let vocalNotchEQ = AVAudioUnitEQ(numberOfBands: 3)
    private var hasCountedCurrentPlayback: Bool = false
    private let playCountsKey = "mc_play_counts_85_v2"
    private let pinnedKey = "mc_pinned_songs_v3"
    private let autoLevelKey = "mc_auto_level_v3"
    private let autoMixKey = "mc_auto_mix_v3"
    private var waveformCache: [String: ([Float], [SongSection], Float)] = [:]
    private var currentReplayGainDb: Float = 0.0
    private let metronomeNode = AVAudioPlayerNode()
    private var metronomeTimer: Timer?
    private var metronomeBeatIndex: Int = 0

    private var audioFile: AVAudioFile?
    private var originalAudioFile: AVAudioFile?
    private var karaokeAudioFile: AVAudioFile?
    private var karaokeCacheSongId: String?
    private var activeScopedURL: URL?
    private var sampleRate: Double = 44100.0
    private var totalFrames: AVAudioFramePosition = 0
    private var seekFrameOffset: AVAudioFramePosition = 0
    private var playbackGeneration: Int = 0
    private var fadeGeneration: Int = 0
    private var isRecoveringRoute: Bool = false
    private var wasPlayingBeforeInterruption: Bool = false
    private var nowPlayingSyncCounter: Int = 0
    @Published var linkedFolders: [String] = []
    @Published var isAIMasterEnabled: Bool = false
    @Published var abGainCompensationDb: Float = 0.0
    @Published var userVolume: Float = 1.0
    private var lastNonZeroVolume: Float = 1.0
    private var systemVolumeObservation: NSKeyValueObservation?
    @Published var autoResumeAfterCall: Bool = UserDefaults.standard.object(forKey: "prostudyo_auto_resume_call") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoResumeAfterCall, forKey: "prostudyo_auto_resume_call") }
    }
    private var linkedFolderBookmarks: [Data] = []
    private let linkedFoldersKey = "ProStudyo_LinkedFolderBookmarks_v4"
    private var isCrossfadingOut: Bool = false

    private var progressTimer: Timer?
    private var sleepTimer: Timer?

    private let metadataKey = "mc_saved_songs_v2"
    private let playlistsKey = "mc_saved_playlists_v2"
    private let favoritesKey = "mc_saved_favorites_v2"
    private let lastTrackKey = "mc_last_track_filename"
    private let lastPosKey = "mc_last_track_position"
    private let eqGainsKey = "mc_eq_gains"
    private let eqEnabledKey = "mc_eq_enabled"
    private let eqPresetKey = "mc_eq_preset"

    // MARK: Init

    override init() {
        super.init()
        configureAudioSession()
        setupAudioGraph()
        setupSystemVolumeObserver()
        setupRemoteCommandCenter()
        setupNotifications()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleShortcutAction(_:)),
            name: .proStudyoShortcutAction,
            object: nil
        )
        loadPersistedSettings()
        refreshLibrary()
        restoreLastPlayedTrack()
        updateCurrentOutputRoute()
    }

    deinit {
        systemVolumeObservation?.invalidate()
        systemVolumeObservation = nil
        NotificationCenter.default.removeObserver(self)
        progressTimer?.invalidate()
        sleepTimer?.invalidate()
        metronomeTimer?.invalidate()
    }

    // MARK: Audio Session & Graph

    func configureAudioSession(forRecording: Bool = false) {
        let session = AVAudioSession.sharedInstance()
        do {
            if forRecording {
                if session.category != .playAndRecord {
                    try session.setCategory(
                        .playAndRecord,
                        mode: .default,
                        options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP]
                    )
                    try session.setActive(true)
                }
            } else {
                if session.category != .playback {
                    try session.setCategory(.playback, mode: .default, options: [])
                    try session.setActive(true)
                }
            }
        } catch {
            print("AVAudioSession error: \(error)")
        }
        updateCurrentOutputRoute()
    }

    /// Pre-warms .playAndRecord session in StüdyoMod so tapping 'Ses Kayıt' starts with ZERO latency and zero lost seconds.
    func prewarmRecordingSessionIfPermitted() {
        let session = AVAudioSession.sharedInstance()
        guard session.recordPermission == .granted else { return }
        if session.category != .playAndRecord {
            configureAudioSession(forRecording: true)
        }
    }

    /// Kayıt dışı modlarda mikrofon donanımını (ADC/preamp) kapatıp düşük güç .playback oturumuna döner.
    func restorePlaybackAudioSessionIfIdle() {
        let session = AVAudioSession.sharedInstance()
        if session.category == .playAndRecord {
            configureAudioSession(forRecording: false)
        }
    }

    private func setupAudioGraph() {
        engine.attach(playerNode)
        engine.attach(timePitch)
        engine.attach(vocalNotchEQ)
        engine.attach(eqNode)
        engine.attach(parametricEQNode)
        engine.attach(audiophileEQNode)
        engine.attach(crossfeedReverb)
        engine.attach(metronomeNode)
        configure10BandParametricEQ()
        configureAudiophileDSPDefaults()
        configureVocalNotchBands()

        for (index, freq) in Self.eqFrequencies.enumerated() {
            let band = eqNode.bands[index]
            band.filterType = .parametric
            band.frequency = freq
            band.bandwidth = 1.0
            band.gain = eqGains[index]
            band.bypass = !eqEnabled
        }

        connectGraph(format: nil)
    }

    private func connectGraph(format: AVAudioFormat?) {
        engine.disconnectNodeOutput(playerNode)
        engine.disconnectNodeOutput(timePitch)
        engine.disconnectNodeOutput(vocalNotchEQ)
        engine.disconnectNodeOutput(eqNode)
        engine.disconnectNodeOutput(parametricEQNode)
        engine.disconnectNodeOutput(audiophileEQNode)
        engine.disconnectNodeOutput(crossfeedReverb)
        engine.disconnectNodeOutput(metronomeNode)

        engine.connect(playerNode, to: timePitch, format: format)
        engine.connect(timePitch, to: vocalNotchEQ, format: format)
        engine.connect(vocalNotchEQ, to: eqNode, format: format)
        engine.connect(eqNode, to: parametricEQNode, format: format)
        engine.connect(parametricEQNode, to: audiophileEQNode, format: format)
        engine.connect(audiophileEQNode, to: crossfeedReverb, format: format)
        let outFormat: AVAudioFormat? = (monoOutputEnabled && format != nil)
            ? AVAudioFormat(standardFormatWithSampleRate: format!.sampleRate, channels: 1)
            : format
        engine.connect(crossfeedReverb, to: engine.mainMixerNode, format: outFormat)
        if let clickFmt = AVAudioFormat(standardFormatWithSampleRate: 44100.0, channels: 1) {
            engine.connect(metronomeNode, to: engine.mainMixerNode, format: clickFmt)
        }
    }

    private func ensureEngineRunning() {
        if !engine.isRunning {
            do {
                engine.prepare()
                try engine.start()
            } catch {
                print("Engine start failed: \(error)")
            }
        }
    }

    // MARK: Notifications (Bluetooth Fix #1 & Control Center Fix #2)

    private func setupNotifications() {
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(handleAudioInterruption(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleRouteChange(_:)), name: AVAudioSession.routeChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleEngineConfigChange(_:)), name: .AVAudioEngineConfigurationChange, object: engine)
        nc.addObserver(self, selector: #selector(handleAppWillEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleAppDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleThermalOrPowerChange), name: ProcessInfo.thermalStateDidChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleThermalOrPowerChange), name: NSNotification.Name.NSProcessInfoPowerStateDidChange, object: nil)
        refreshThermalAndPowerState()
        nc.addObserver(self, selector: #selector(handleMediaServicesReset), name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleSecondaryAudioHint(_:)), name: AVAudioSession.silenceSecondaryAudioHintNotification, object: nil)
    }

    @objc private func handleAppDidEnterBackground() {
        DispatchQueue.main.async {
            self.isAppInBackground = true
            self.removeSpectrumTap()
            if self.isPlaying {
                // Arka planda 1.0 sn adaptif zamanlayıcıya geç (CPU uyanmalarını %95 azaltır)
                self.startProgressTimer()
            } else {
                self.stopProgressTimer()
                self.cancelIdleEngineSleep()
                if self.engine.isRunning {
                    self.engine.pause()
                }
                self.restorePlaybackAudioSessionIfIdle()
            }
            self.updateNowPlayingInfo()
        }
    }

    @objc private func handleAppWillEnterForeground() {
        DispatchQueue.main.async {
            self.isAppInBackground = false
            self.refreshThermalAndPowerState()
            if self.wantsSpectrumMonitoring && !self.isThermalThrottling {
                self.installLiveSpectrumTapIfNeeded()
            }
            if self.isPlaying {
                self.startProgressTimer()
            }
            self.updateCurrentOutputRoute()
            self.reconcilePlaybackAndNowPlaying()
        }
    }

    @objc private func handleThermalOrPowerChange() {
        DispatchQueue.main.async {
            self.refreshThermalAndPowerState()
        }
    }

    private func refreshThermalAndPowerState() {
        let info = ProcessInfo.processInfo
        isLowPowerMode = info.isLowPowerModeEnabled
        switch info.thermalState {
        case .nominal:
            thermalStateLabel = "Serin"
            isThermalThrottling = false
        case .fair:
            thermalStateLabel = "Ilık"
            isThermalThrottling = false
        case .serious:
            thermalStateLabel = "Isı Koruması"
            isThermalThrottling = true
        case .critical:
            thermalStateLabel = "Yüksek Isı Koruması"
            isThermalThrottling = true
        @unknown default:
            thermalStateLabel = "Serin"
            isThermalThrottling = false
        }
        if isThermalThrottling || isLowPowerMode {
            // Isınma veya Düşük Güç Modunda otomatik Ultra-Kararlı 1024 tampona geç ve spektrumu duraklat
            if bufferProfile != .ultraStablePlayback {
                setBufferProfile(.ultraStablePlayback)
            }
            removeSpectrumTap()
        }
    }

    func setBufferProfile(_ profile: AudioBufferProfile) {
        bufferProfile = profile
        let session = AVAudioSession.sharedInstance()
        try? session.setPreferredIOBufferDuration(profile.durationSeconds)
    }

    private func scheduleIdleEngineSleep(delay: TimeInterval = 12.0) {
        idleEngineSleepWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, !self.isPlaying else { return }
            self.removeSpectrumTap()
            if self.engine.isRunning {
                self.engine.pause()
            }
        }
        idleEngineSleepWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelIdleEngineSleep() {
        idleEngineSleepWorkItem?.cancel()
        idleEngineSleepWorkItem = nil
    }

    @objc private func handleMediaServicesReset() {
        DispatchQueue.main.async {
            self.routeRecoveryCount += 1
            let resumeTime = self.currentTime
            let shouldResume = self.isPlaying
            self.configureAudioSession()
            if let file = self.audioFile {
                self.connectGraph(format: file.processingFormat)
                self.applyEQSettings()
                self.applyAutoLevelGain()
            }
            if shouldResume {
                self.recoverPlaybackAfterRouteOrConfigChange(resumeAt: resumeTime)
            } else {
                self.updateNowPlayingInfo()
            }
        }
    }

    @objc private func handleSecondaryAudioHint(_ notification: Notification) {
        guard let info = notification.userInfo,
              let typeVal = info[AVAudioSessionSilenceSecondaryAudioHintTypeKey] as? UInt,
              let hintType = AVAudioSession.SilenceSecondaryAudioHintType(rawValue: typeVal) else { return }
        DispatchQueue.main.async {
            if hintType == .begin && self.isPlaying {
                self.wasPlayingBeforeInterruption = true
                self.pause()
            } else if hintType == .end && self.wasPlayingBeforeInterruption {
                self.wasPlayingBeforeInterruption = false
                self.recoverPlaybackAfterRouteOrConfigChange(resumeAt: self.currentTime, forceResume: true)
            }
        }
    }

    @objc private func handleAudioInterruption(_ notification: Notification) {
        guard let info = notification.userInfo,
              let typeValue = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }

        DispatchQueue.main.async {
            if type == .began {
                self.wasPlayingBeforeInterruption = self.isPlaying
                if self.isPlaying {
                    self.pause()
                } else {
                    self.updateNowPlayingInfo()
                }
            } else if type == .ended {
                let optionsValue = info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                let shouldResume = self.autoResumeAfterCall && (options.contains(.shouldResume) || self.wasPlayingBeforeInterruption) && self.currentSong != nil
                self.wasPlayingBeforeInterruption = false
                if shouldResume {
                    self.recoverPlaybackAfterRouteOrConfigChange(resumeAt: self.currentTime, forceResume: true)
                } else {
                    self.isPlaying = false
                    self.updateNowPlayingInfo()
                }
            }
        }
    }

    private func reconcilePlaybackAndNowPlaying() {
        if isPlaying {
            if !engine.isRunning || !playerNode.isPlaying {
                if currentSong != nil && audioFile != nil && !isRecoveringRoute {
                    recoverPlaybackAfterRouteOrConfigChange(resumeAt: currentTime, forceResume: true)
                    return
                }
                isPlaying = false
                stopProgressTimer()
            }
        }
        updateNowPlayingInfo()
    }

    @objc private func handleRouteChange(_ notification: Notification) {
        guard let info = notification.userInfo,
              let reasonValue = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else { return }

        DispatchQueue.main.async {
            self.updateCurrentOutputRoute()

            switch reason {
            case .oldDeviceUnavailable:
                // Kulaklık çekildi / Bluetooth koptu -> güvenli şekilde duraklat
                if self.isPlaying {
                    self.pause()
                }
            case .newDeviceAvailable, .categoryChange, .override, .routeConfigurationChange:
                // Yeni Bluetooth kulaklık/hoparlör bağlandı veya çıkış kaynağı değiştirildi
                if self.isPlaying {
                    let resumePoint = self.currentTime
                    self.recoverPlaybackAfterRouteOrConfigChange(resumeAt: resumePoint)
                } else {
                    self.updateNowPlayingInfo()
                }
            default:
                self.updateNowPlayingInfo()
            }
        }
    }

    @objc private func handleEngineConfigChange(_ notification: Notification) {
        DispatchQueue.main.async {
            self.updateCurrentOutputRoute()
            if self.isPlaying {
                let resumePoint = self.currentTime
                self.recoverPlaybackAfterRouteOrConfigChange(resumeAt: resumePoint)
            } else {
                self.updateNowPlayingInfo()
            }
        }
    }

    /// Bluetooth bağlandığında veya donanım örnekleme hızı değiştiğinde
    /// AVAudioEngine'i ve AVAudioPlayerNode segmentini mevcut saniyeden temizce yeniden başlatır.
    private func recoverPlaybackAfterRouteOrConfigChange(resumeAt time: TimeInterval, forceResume: Bool = false) {
        guard !isRecoveringRoute, let file = audioFile else { return }
        isRecoveringRoute = true
        let resumeDesired = self.isPlaying || forceResume

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { [weak self] in
            guard let self = self else { return }
            defer { self.isRecoveringRoute = false }

            self.configureAudioSession()
            try? AVAudioSession.sharedInstance().setActive(true)
            self.playerNode.stop()
            self.engine.stop()
            self.connectGraph(format: file.processingFormat)
            self.applyEQSettings()
            self.configureVocalNotchBands()
            self.timePitch.rate = self.playbackRate
            self.timePitch.pitch = self.pitchSemitones * 100.0
            self.applyAutoLevelGain()
            self.ensureEngineRunning()

            if resumeDesired {
                self.scheduleAndPlay(from: time)
            } else {
                self.isPlaying = false
                self.updateNowPlayingInfo()
            }
        }
    }

    func updateCurrentOutputRoute() {
        currentOutputPathInfo = AudioOutputPathInfo.current()
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        guard let output = outputs.first else {
            currentOutputName = "iPhone"
            currentOutputIcon = "iphone"
            return
        }
        currentOutputName = output.portName
        switch output.portType {
        case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP:
            currentOutputIcon = "headphones"
        case .airPlay:
            currentOutputIcon = "airplayaudio"
        case .carAudio:
            currentOutputIcon = "car.fill"
        case .headphones, .usbAudio:
            currentOutputIcon = "headphones"
        case .builtInSpeaker, .builtInReceiver:
            currentOutputIcon = "iphone"
        default:
            currentOutputIcon = "hifispeaker.fill"
        }
    }

    // MARK: Remote Command Center & Now Playing (Fix #2)

    private func setupRemoteCommandCenter() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.play() }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.pause() }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.togglePlayPause() }
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.nextTrack() }
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.previousTrack() }
            return .success
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self = self,
                  let posEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            DispatchQueue.main.async { self.seek(to: posEvent.positionTime) }
            return .success
        }

        // Kilit Ekranı / CarPlay / Apple Watch Çift Yönlü İleri-Geri Sarma (±15 sn)
        center.skipForwardCommand.isEnabled = true
        center.skipForwardCommand.preferredIntervals = [15]
        center.skipForwardCommand.addTarget { [weak self] event in
            guard let self = self else { return .commandFailed }
            let delta = (event as? MPSkipIntervalCommandEvent)?.interval ?? 15
            DispatchQueue.main.async { self.seek(to: min(self.duration, self.currentTime + delta)) }
            return .success
        }

        center.skipBackwardCommand.isEnabled = true
        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.addTarget { [weak self] event in
            guard let self = self else { return .commandFailed }
            let delta = (event as? MPSkipIntervalCommandEvent)?.interval ?? 15
            DispatchQueue.main.async { self.seek(to: max(0, self.currentTime - delta)) }
            return .success
        }

        // Kilit Ekranı / CarPlay Tekrarla (Repeat) Senkronizasyonu
        center.changeRepeatModeCommand.isEnabled = true
        center.changeRepeatModeCommand.addTarget { [weak self] event in
            guard let self = self,
                  let repEvent = event as? MPChangeRepeatModeCommandEvent else { return .commandFailed }
            DispatchQueue.main.async {
                switch repEvent.repeatType {
                case .off: self.repeatMode = .off
                case .one: self.repeatMode = .one
                case .all: self.repeatMode = .all
                @unknown default: self.repeatMode = .off
                }
            }
            return .success
        }

        // Kilit Ekranı / CarPlay Karıştır (Shuffle) Senkronizasyonu
        center.changeShuffleModeCommand.isEnabled = true
        center.changeShuffleModeCommand.addTarget { [weak self] event in
            guard let self = self,
                  let shufEvent = event as? MPChangeShuffleModeCommandEvent else { return .commandFailed }
            DispatchQueue.main.async {
                self.isShuffle = (shufEvent.shuffleType != .off)
            }
            return .success
        }

        // Kilit Ekranı / CarPlay Favori (Kalp) Senkronizasyonu
        center.likeCommand.isEnabled = true
        center.likeCommand.localizedTitle = "Favorilere Ekle"
        center.likeCommand.localizedShortTitle = "Favori"
        center.likeCommand.addTarget { [weak self] _ in
            guard let self = self, let song = self.currentSong else { return .noActionableNowPlayingItem }
            DispatchQueue.main.async {
                self.toggleFavorite(song)
            }
            return .success
        }

        // Kilit Ekranı / CarPlay Oynatma Hızı Senkronizasyonu
        center.changePlaybackRateCommand.isEnabled = true
        center.changePlaybackRateCommand.supportedPlaybackRates = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
        center.changePlaybackRateCommand.addTarget { [weak self] event in
            guard let self = self,
                  let rateEvent = event as? MPChangePlaybackRateCommandEvent else { return .commandFailed }
            DispatchQueue.main.async {
                self.setPlaybackRate(rateEvent.playbackRate)
            }
            return .success
        }

        syncRemoteCommandStates()
    }

    func syncRemoteCommandStates() {
        let center = MPRemoteCommandCenter.shared()
        switch repeatMode {
        case .off: center.changeRepeatModeCommand.currentRepeatType = .off
        case .one: center.changeRepeatModeCommand.currentRepeatType = .one
        case .all: center.changeRepeatModeCommand.currentRepeatType = .all
        }
        center.changeShuffleModeCommand.currentShuffleType = isShuffle ? .items : .off
        if let song = currentSong {
            center.likeCommand.isActive = isFavorite(song)
        } else {
            center.likeCommand.isActive = false
        }
    }

    /// iPhone donanım ses seviyesi (yan tuşlar / Denetim Merkezi) değişikliklerini canlı KVO ile dinler.
    private func setupSystemVolumeObserver() {
        let session = AVAudioSession.sharedInstance()
        let initialVol = max(0.0, min(1.0, session.outputVolume))
        userVolume = initialVol
        if initialVol > 0.02 { lastNonZeroVolume = initialVol }
        engine.mainMixerNode.outputVolume = 1.0
        SystemVolumeBridge.shared.ensureAttached()

        systemVolumeObservation?.invalidate()
        systemVolumeObservation = session.observe(\.outputVolume, options: [.initial, .new]) { [weak self] _, change in
            guard let self = self, let newVol = change.newValue else { return }
            let clamped = max(0.0, min(1.0, newVol))
            DispatchQueue.main.async {
                if abs(self.userVolume - clamped) > 0.005 {
                    self.userVolume = clamped
                }
                if clamped > 0.02 {
                    self.lastNonZeroVolume = clamped
                }
                self.refreshALCForCurrentVolume()
            }
        }
    }

    /// Uygulama ön plana döndüğünde tüm sistem entegrasyonlarını (donanım sesi, DAC/çıkış, ALC, Kilit Ekranı) senkronlar.
    func syncSystemIntegrationState() {
        SystemVolumeBridge.shared.ensureAttached()
        let hwVol = SystemVolumeBridge.shared.currentSystemVolume
        if abs(userVolume - hwVol) > 0.005 {
            userVolume = hwVol
        }
        if hwVol > 0.02 { lastNonZeroVolume = hwVol }
        if isPlaying && !isCrossfadingOut {
            engine.mainMixerNode.outputVolume = 1.0
        }
        refreshALCForCurrentVolume()
        updateCurrentOutputRoute()
        updateNowPlayingInfo()
        syncRemoteCommandStates()
    }

    @objc private func handleShortcutAction(_ notification: Notification) {
        guard let action = notification.object as? ProStudyoDeepLinkAction else { return }
        DispatchQueue.main.async {
            switch action {
            case .playLast:
                if let cur = self.currentSong {
                    if !self.isPlaying { self.togglePlayPause() }
                    else { self.playSong(cur) }
                } else if let first = self.songs.first {
                    self.playSong(first)
                }
            case .playFavorites:
                let favs = self.songs.filter { self.favoriteFileNames.contains($0.fileName) }
                if let firstFav = favs.first {
                    self.playSong(firstFav)
                } else if let first = self.songs.first {
                    self.playSong(first)
                }
            case .togglePlayPause:
                self.togglePlayPause()
            case .openStudioMod:
                break
            }
        }
    }

    func updateNowPlayingInfo() {
        let center = MPNowPlayingInfoCenter.default()
        guard let song = currentSong else {
            center.nowPlayingInfo = nil
            center.playbackState = .stopped
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: song.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(playbackRate),
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: false
        ]

        if let art = currentArtwork ?? AppIconArtworkLoader.appIconImage {
            let artwork = MPMediaItemArtwork(boundsSize: art.size) { _ in art }
            info[MPMediaItemPropertyArtwork] = artwork
        }

        let currentIdx = songs.firstIndex(where: { $0.id == song.id }) ?? 0
        CarPlayAudioBridge.shared.publishCarPlayQueueMetadata(
            currentIndex: currentIdx,
            totalCount: songs.count,
            nowPlayingInfo: &info
        )

        center.nowPlayingInfo = info
        // KRİTİK DÜZELTME: Denetim Merkezi & Kilit Ekranı durumunu açıkça senkronla
        center.playbackState = isPlaying ? .playing : .paused
        syncRemoteCommandStates()

        WidgetSnapshotBridge.shared.save(
            songTitle: song.title,
            artist: song.artist,
            isPlaying: isPlaying,
            duration: duration,
            currentTime: currentTime
        )
    }

    // MARK: Playback Core

    func playSong(_ song: Song, startAt: TimeInterval = 0) {
        if let prev = activeScopedURL {
            prev.stopAccessingSecurityScopedResource()
            activeScopedURL = nil
        }
        let resolvedURL = song.fileURL
        if song.isExternalInPlace && resolvedURL.startAccessingSecurityScopedResource() {
            activeScopedURL = resolvedURL
        }
        guard FileManager.default.fileExists(atPath: resolvedURL.path) else {
            showStatus("Orijinal dosya bulunamadı: \(song.fileName)")
            return
        }

        do {
            let file = try AVAudioFile(forReading: resolvedURL)
            self.originalAudioFile = file
            self.karaokeAudioFile = nil
            self.karaokeCacheSongId = nil
            self.audioFile = file
            self.sampleRate = file.processingFormat.sampleRate
            self.totalFrames = file.length
            self.duration = Double(file.length) / sampleRate
            self.currentSong = song
            self.currentTime = startAt
            self.isCrossfadingOut = false
        hasCountedCurrentPlayback = false
            self.abLoopStart = nil
            self.abLoopEnd = nil
            self.isABLoopEnabled = false

            let ext = song.fileURL.pathExtension.uppercased()
            let khz = String(format: "%.1f kHz", sampleRate / 1000.0)
            self.formatBadge = "\(ext) · \(khz)"

            self.currentArtwork = loadCustomArtwork(for: song) ?? extractArtwork(from: song.fileURL)
            self.applyReplayGainForFile(url: resolvedURL)
            self.refreshALCForCurrentVolume()
            if self.skipSilenceEnabled && startAt == 0 {
                let leadSkip = self.detectLeadingSilenceSeconds(file: file)
                if leadSkip > 0.25 && leadSkip < self.duration * 0.25 {
                    self.currentTime = leadSkip
                }
            }
            self.updateAmbientColor(from: self.currentArtwork)
            self.loadLyrics(for: song)
            self.loadWaveformAndSections(for: song)

            cancelIdleEngineSleep()
            configureAudioSession()
            let session = AVAudioSession.sharedInstance()
            try? session.setPreferredIOBufferDuration(bufferProfile.durationSeconds)
            if nativeSampleRateMatching {
                try? session.setPreferredSampleRate(file.processingFormat.sampleRate)
            }
            playerNode.stop()
            engine.stop()
            connectGraph(format: file.processingFormat)
            applyEQSettings()
            configureVocalNotchBands()
            timePitch.rate = playbackRate
            timePitch.pitch = pitchSemitones * 100.0
            applyAutoLevelGain()
            ensureEngineRunning()

            scheduleAndPlay(from: self.currentTime)
            saveLastPlayedTrack()
            if vocalReductionAmount > 0.05 {
                prepareMidSideKaraokeIfNeeded()
            }
        } catch {
            showStatus("Parça açılamadı: \(error.localizedDescription)")
        }
    }

    private func scheduleAndPlay(from time: TimeInterval) {
        guard let file = audioFile else { return }
        let clampedTime = max(0, min(time, max(0, duration - 0.05)))
        let startFrame = AVAudioFramePosition(clampedTime * sampleRate)
        let remainingFrames = totalFrames - startFrame

        guard remainingFrames > 0 else {
            handleTrackFinished()
            return
        }

        playbackGeneration += 1
        let gen = playbackGeneration

        playerNode.stop()
        seekFrameOffset = startFrame
        currentTime = clampedTime

        ensureEngineRunning()

        playerNode.scheduleSegment(
            file,
            startingFrame: startFrame,
            frameCount: AVAudioFrameCount(remainingFrames),
            at: nil
        ) { [weak self] in
            DispatchQueue.main.async {
                guard let self = self, self.playbackGeneration == gen, self.isPlaying else { return }
                self.handleTrackFinished()
            }
        }

        let ef = effectiveCrossfadeSeconds
        if ef > 0 && clampedTime < 0.2 {
            engine.mainMixerNode.outputVolume = 0.05
            playerNode.play()
            fadeVolume(to: 1.0, duration: min(ef * 0.5, 2.2))
        } else {
            // 18 ms De-Click Mikro Fade-In (Çıtırtı/Patlama Önleyici — Çıkış Sesini Kısmaz)
            engine.mainMixerNode.outputVolume = 0.0
            playerNode.play()
            fadeVolume(to: 1.0, duration: 0.018)
        }

        isPlaying = true
        startProgressTimer()
        updateNowPlayingInfo()
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        cancelIdleEngineSleep()
        if currentSong == nil {
            if let first = sortedSongs.first {
                playSong(first)
            }
            return
        }
        guard audioFile != nil else {
            if let song = currentSong { playSong(song, startAt: currentTime) }
            return
        }
        configureAudioSession()
        if !engine.isRunning {
            ensureEngineRunning()
            scheduleAndPlay(from: currentTime)
        } else {
            if !playerNode.isPlaying {
                scheduleAndPlay(from: currentTime)
            } else {
                isPlaying = true
                startProgressTimer()
                updateNowPlayingInfo()
            }
        }
    }

    func pause() {
        playbackGeneration += 1
        fadeGeneration += 1
        updateCurrentTimeFromNode()
        playerNode.pause()
        removeSpectrumTap()
        // KRİTİK DÜZELTME (Kilit Ekranı / Bildirim Ekranı + Pil/Isı):
        // AVAudioEngine çalışır bırakılırsa iOS mediaserverd aktif ses akışı algılayıp
        // Bildirim/Kilit ekranında Play tuşunu "çalıyor" (||) halinde kilitler ve CPU'yu %8-15 yorar.
        if engine.isRunning {
            engine.pause()
        }
        isPlaying = false
        stopProgressTimer()
        saveLastPlayedTrack()
        updateNowPlayingInfo()
    }

    func seek(to time: TimeInterval) {
        let clamped = max(0, min(time, duration))
        currentTime = clamped
        if isPlaying {
            scheduleAndPlay(from: clamped)
        } else {
            seekFrameOffset = AVAudioFramePosition(clamped * sampleRate)
            saveLastPlayedTrack()
            updateNowPlayingInfo()
        }
    }

    func skip(by seconds: TimeInterval) {
        seek(to: currentTime + seconds)
    }

    func nextTrack() {
        if !upNextQueue.isEmpty {
            let next = upNextQueue.removeFirst()
            playSong(next)
            return
        }
        let list = sortedSongs
        guard !list.isEmpty else { return }
        if isShuffle {
            let candidates = list.filter { $0.id != currentSong?.id }
            if let randomSong = candidates.randomElement() ?? list.first {
                playSong(randomSong)
            }
            return
        }
        if let current = currentSong, let idx = list.firstIndex(where: { $0.id == current.id }) {
            let nextIdx = (idx + 1) % list.count
            playSong(list[nextIdx])
        } else if let first = list.first {
            playSong(first)
        }
    }

    func previousTrack() {
        if currentTime > 3.0 {
            seek(to: 0)
            return
        }
        let list = sortedSongs
        guard !list.isEmpty else { return }
        if let current = currentSong, let idx = list.firstIndex(where: { $0.id == current.id }) {
            let prevIdx = (idx - 1 + list.count) % list.count
            playSong(list[prevIdx])
        } else if let first = list.first {
            playSong(first)
        }
    }

    private func handleTrackFinished() {
        if stopAfterCurrentTrack {
            stopAfterCurrentTrack = false
            pause()
            currentTime = 0
            updateNowPlayingInfo()
            return
        }

        if repeatMode == .one, let song = currentSong {
            playSong(song, startAt: 0)
            return
        }

        if !upNextQueue.isEmpty {
            nextTrack()
            return
        }

        let list = sortedSongs
        if let current = currentSong, let idx = list.firstIndex(where: { $0.id == current.id }) {
            if idx + 1 < list.count || repeatMode == .all || isShuffle {
                nextTrack()
            } else {
                pause()
                currentTime = 0
                updateNowPlayingInfo()
            }
        }
    }

    private func startProgressTimer() {
        stopProgressTimer()
        // Pil & Isı Optimizasyonu: Ön planda ~6.6 Hz (0.15s), arka planda 1 Hz (1.0s) + donanım toleransı
        let interval: TimeInterval = isAppInBackground ? 1.0 : 0.15
        let syncThreshold: Int = isAppInBackground ? 3 : 12
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self = self, self.isPlaying else { return }
            if !self.engine.isRunning || !self.playerNode.isPlaying {
                if !self.isRecoveringRoute {
                    self.recoverPlaybackAfterRouteOrConfigChange(resumeAt: self.currentTime, forceResume: true)
                }
                return
            }
            self.updateCurrentTimeFromNode()
            self.nowPlayingSyncCounter += 1
            if self.nowPlayingSyncCounter >= syncThreshold {
                self.nowPlayingSyncCounter = 0
                self.updateNowPlayingInfo()
            }

            // %85+ Dinleme Sayacı Kuralı (Oturumda 1 kez +1)
            if !self.hasCountedCurrentPlayback,
               self.duration > 5,
               (self.currentTime / self.duration) >= 0.85,
               let cur = self.currentSong {
                self.hasCountedCurrentPlayback = true
                self.incrementPlayCount(for: cur)
            }

            // A-B Loop kontrolü
            if self.isABLoopEnabled,
               let start = self.abLoopStart,
               let end = self.abLoopEnd,
               end > start + 0.5,
               self.currentTime >= end {
                self.seek(to: start)
                return
            }

            // Crossfade / Mini AutoMix (BPM-Eşli) fade-out kontrolü
            let effectiveFade = self.effectiveCrossfadeSeconds
            if effectiveFade > 0,
               !self.isCrossfadingOut,
               self.duration > effectiveFade + 2,
               self.currentTime >= self.duration - effectiveFade {
                self.isCrossfadingOut = true
                self.fadeVolume(to: 0.05, duration: effectiveFade)
            }
        }
        timer.tolerance = isAppInBackground ? 0.25 : 0.04
        progressTimer = timer
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func updateCurrentTimeFromNode() {
        guard let nodeTime = playerNode.lastRenderTime,
              let playerTime = playerNode.playerTime(forNodeTime: nodeTime) else { return }
        let elapsed = Double(seekFrameOffset + playerTime.sampleTime) / sampleRate
        if elapsed >= 0 && elapsed <= duration + 0.5 {
            currentTime = min(elapsed, duration)
        }
    }

    private func fadeVolume(to target: Float, duration: Double) {
        fadeGeneration += 1
        let gen = fadeGeneration
        let steps = duration <= 0.05 ? 3 : 10
        let interval = max(0.006, duration / Double(steps))
        let startVol = engine.mainMixerNode.outputVolume
        let delta = (target - startVol) / Float(steps)
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(i)) { [weak self] in
                guard let self = self, self.fadeGeneration == gen else { return }
                self.engine.mainMixerNode.outputVolume = max(0.0, min(1.0, startVol + delta * Float(i)))
            }
        }
    }

    // MARK: A-B Loop Controls

    func setABLoopPoint() {
        if abLoopStart == nil {
            abLoopStart = currentTime
            abLoopEnd = nil
            isABLoopEnabled = false
            showStatus("A noktası ayarlandı (\(Self.formatTime(currentTime)))")
        } else if abLoopEnd == nil {
            if currentTime > (abLoopStart ?? 0) + 0.5 {
                abLoopEnd = currentTime
                isABLoopEnabled = true
                showStatus("A–B Döngü aktif")
            } else {
                showStatus("B noktası A'dan sonra olmalı")
            }
        } else {
            clearABLoop()
        }
    }

    func clearABLoop() {
        abLoopStart = nil
        abLoopEnd = nil
        isABLoopEnabled = false
    }

    // MARK: Speed & EQ

    func setPlaybackRate(_ rate: Float) {
        playbackRate = max(0.5, min(2.0, rate))
        timePitch.rate = playbackRate
        updateNowPlayingInfo()
    }

    func applyEQPreset(_ preset: EQPreset) {
        selectedPresetName = preset.name
        eqGains = preset.gains
        applyEQSettings()
        saveEQSettings()
    }

    func setEQBand(index: Int, gain: Float) {
        guard index >= 0 && index < 5 else { return }
        eqGains[index] = gain
        selectedPresetName = "Özel"
        applyEQSettings()
        saveEQSettings()
    }

    func toggleEQ(_ enabled: Bool) {
        eqEnabled = enabled
        applyEQSettings()
        saveEQSettings()
    }

    private func applyEQSettings() {
        // Loudness-matched studio EQ: never drops volume when enabled!
        let avgGain = eqGains.reduce(0, +) / Float(max(1, eqGains.count))
        let compensation = max(-1.2, min(2.4, 1.0 - avgGain * 0.30))
        eqNode.globalGain = eqEnabled ? compensation : 0
        for i in 0..<5 {
            eqNode.bands[i].gain = eqGains[i]
            eqNode.bands[i].bypass = !eqEnabled
        }
    }

    // MARK: Sleep Timer

    func startSleepTimer(minutes: Int) {
        cancelSleepTimer()
        sleepTimerRemaining = TimeInterval(minutes * 60)
        let t = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, let rem = self.sleepTimerRemaining else { return }
            if rem <= 1 {
                self.cancelSleepTimer()
                self.pause()
            } else {
                self.sleepTimerRemaining = rem - 1
            }
        }
        t.tolerance = 0.25
        sleepTimer = t
    }

    func cancelSleepTimer() {
        sleepTimer?.invalidate()
        sleepTimer = nil
        sleepTimerRemaining = nil
        stopAfterCurrentTrack = false
    }

    /// Tek dokunuşla tüm DSP efektlerini kapatıp saf stüdyo master sesine döner.
    func resetToPureStudioAudio() {
        toggleEQ(false)
        setCrossfeed(enabled: false, strength: crossfeedStrength)
        setALCEnabled(false)
        setSubsonicFilterEnabled(false)
        setStereoBalance(0.0)
        setMonoOutputEnabled(false)
        setReplayGainMode(.off)
        setPitchSemitones(0.0)
        setPlaybackRate(1.0)
    }

    // MARK: Library Management

    var sortedSongs: [Song] {
        let filtered: [Song]
        if libraryFilter == "Şarkılar" {
            filtered = songs.filter { $0.folderCategory == "Şarkılar" }
        } else if libraryFilter == "Beatler" {
            filtered = songs.filter { $0.folderCategory == "Beat" }
        } else {
            filtered = songs
        }
        return filtered.sorted { a, b in
            let pinA = pinnedFileNames.contains(a.fileName)
            let pinB = pinnedFileNames.contains(b.fileName)
            if pinA != pinB { return pinA }
            if a.isDemoted != b.isDemoted { return !a.isDemoted }
            switch sortOption {
            case .newest:
                return a.dateAdded > b.dateAdded
            case .titleAZ:
                return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            case .artist:
                return a.artist.localizedCaseInsensitiveCompare(b.artist) == .orderedAscending
            case .mostPlayed:
                let pa = playCounts[a.fileName] ?? a.playCount
                let pb = playCounts[b.fileName] ?? b.playCount
                if pa != pb { return pa > pb }
                return a.dateAdded > b.dateAdded
            }
        }
    }

    func playCount(for song: Song) -> Int {
        playCounts[song.fileName] ?? song.playCount
    }

    func incrementPlayCount(for song: Song) {
        let next = (playCounts[song.fileName] ?? song.playCount) + 1
        playCounts[song.fileName] = next
        if let idx = songs.firstIndex(where: { $0.id == song.id }) {
            songs[idx].playCount = next
        }
        UserDefaults.standard.set(playCounts, forKey: playCountsKey)
        saveSongs()
    }

    func moveSongToBottom(_ song: Song) {
        guard let idx = songs.firstIndex(where: { $0.id == song.id }) else { return }
        var item = songs.remove(at: idx)
        item.isDemoted = true
        songs.append(item)
        saveSongs()
        showStatus("\(item.title) listenin en altına alındı")
    }

    func setVocalReduction(_ amount: Float) {
        let clamped = max(0.0, min(1.0, amount))
        let wasActive = vocalReductionAmount > 0.05
        vocalReductionAmount = clamped
        let isNowActive = clamped > 0.05
        configureVocalNotchBands()

        if isNowActive {
            if let kFile = karaokeAudioFile, karaokeCacheSongId == currentSong?.fileName {
                if audioFile !== kFile {
                    swapActiveAudioFileSeamlessly(to: kFile)
                }
            } else if !wasActive || karaokeAudioFile == nil {
                prepareMidSideKaraokeIfNeeded()
            }
        } else {
            if let orig = originalAudioFile, audioFile !== orig {
                swapActiveAudioFileSeamlessly(to: orig)
            }
        }
    }

    /// 3-Band Crossover Mid-Side Vocal Cancellation:
    /// Keeps <175 Hz Kick/Sub-Bass & >5.6 kHz Hi-Hats/Air 100% intact, cancelling ONLY center-panned vocal band (175Hz-5.6kHz) so beat never sounds muffled!
    private func prepareMidSideKaraokeIfNeeded() {
        guard let song = currentSong, let orig = originalAudioFile else { return }
        guard orig.processingFormat.channelCount >= 2 else { return }
        let targetId = song.fileName
        if karaokeCacheSongId == targetId, let cached = karaokeAudioFile {
            swapActiveAudioFileSeamlessly(to: cached)
            return
        }
        guard !isPreparingKaraokeTrack else { return }
        isPreparingKaraokeTrack = true
        let srcURL = song.fileURL
        let isExternal = song.isExternalInPlace

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let accessed = isExternal ? srcURL.startAccessingSecurityScopedResource() : false
            defer { if accessed { srcURL.stopAccessingSecurityScopedResource() } }

            let outURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("prostudyo_ms_karaoke_\(abs(targetId.hashValue)).caf")
            try? FileManager.default.removeItem(at: outURL)

            guard let reader = try? AVAudioFile(forReading: srcURL) else {
                DispatchQueue.main.async { self?.isPreparingKaraokeTrack = false }
                return
            }
            let fmt = reader.processingFormat
            let sr = Float(fmt.sampleRate)
            guard fmt.channelCount >= 2,
                  let writer = try? AVAudioFile(forWriting: outURL, settings: fmt.settings) else {
                DispatchQueue.main.async { self?.isPreparingKaraokeTrack = false }
                return
            }

            // 1-pole crossover coefficients
            let dt = 1.0 / max(1.0, sr)
            let rcLow = 1.0 / (2.0 * Float.pi * 175.0)
            let alphaLow = dt / (rcLow + dt)
            let rcHigh = 1.0 / (2.0 * Float.pi * 5600.0)
            let alphaHigh = rcHigh / (rcHigh + dt)

            var lowL: Float = 0, lowR: Float = 0
            var highL: Float = 0, highR: Float = 0
            var prevL: Float = 0, prevR: Float = 0

            let chunkFrames: AVAudioFrameCount = 32768
            guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: chunkFrames) else {
                DispatchQueue.main.async { self?.isPreparingKaraokeTrack = false }
                return
            }

            while reader.framePosition < reader.length {
                do {
                    try reader.read(into: buf, frameCount: chunkFrames)
                } catch { break }
                let count = Int(buf.frameLength)
                guard count > 0, let ch = buf.floatChannelData else { break }
                let left = ch[0]
                let right = ch[1]

                for i in 0..<count {
                    let inL = left[i]
                    let inR = right[i]

                    // 1) Sub-bass & Kick (<175Hz) preserved 100%
                    lowL += alphaLow * (inL - lowL)
                    lowR += alphaLow * (inR - lowR)

                    // 2) Hi-Hats & Air (>5.6kHz) preserved 100%
                    highL = alphaHigh * (highL + inL - prevL)
                    highR = alphaHigh * (highR + inR - prevR)
                    prevL = inL
                    prevR = inR

                    // 3) Vocal Mid-Band (175Hz - 5.6kHz): Cancel Center (Mid), boost Stereo Side
                    let midBandL = inL - lowL - highL
                    let midBandR = inR - lowR - highR
                    let center = (midBandL + midBandR) * 0.5
                    let side = (midBandL - midBandR) * 0.5

                    // Keep only 6% of center vocal, 122% stereo instruments + full bass & crisp air
                    let outL = lowL + (side * 1.22 + center * 0.06) + highL * 1.08
                    let outR = lowR + (-side * 1.22 + center * 0.06) + highR * 1.08

                    left[i] = max(-0.98, min(0.98, outL))
                    right[i] = max(-0.98, min(0.98, outR))
                }
                try? writer.write(from: buf)
            }

            let finishedFile = try? AVAudioFile(forReading: outURL)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isPreparingKaraokeTrack = false
                guard self.currentSong?.fileName == targetId, let kFile = finishedFile else { return }
                self.karaokeAudioFile = kFile
                self.karaokeCacheSongId = targetId
                if self.vocalReductionAmount > 0.05 {
                    self.swapActiveAudioFileSeamlessly(to: kFile)
                    self.showStatus("🎤 Net Vokal Kısma (Mid-Side) aktif ✓")
                }
            }
        }
    }

    private func swapActiveAudioFileSeamlessly(to newFile: AVAudioFile) {
        let wasPlaying = isPlaying
        let pos = currentTime
        self.audioFile = newFile
        self.totalFrames = newFile.length
        if wasPlaying {
            scheduleAndPlay(from: pos)
        } else {
            seekFrameOffset = AVAudioFramePosition(pos * sampleRate)
        }
    }

    private func configureVocalNotchBands() {
        let active = vocalReductionAmount > 0.01
        vocalNotchEQ.bypass = !active
        // Gentle clarity-preserving surgical EQ (never muddy!) + air sparkle compensation
        let hasMidSide = (karaokeAudioFile != nil && karaokeCacheSongId == currentSong?.fileName)
        let freqs: [Float] = [95, 1350, 8200]
        let bws: [Float] = [1.0, 0.75, 1.1]
        let gains: [Float] = hasMidSide
            ? [1.8 * vocalReductionAmount, -3.5 * vocalReductionAmount, 2.4 * vocalReductionAmount]
            : [1.5 * vocalReductionAmount, -9.0 * vocalReductionAmount, 2.0 * vocalReductionAmount]
        let types: [AVAudioUnitEQFilterType] = [.lowShelf, .parametric, .highShelf]
        for i in 0..<3 {
            let band = vocalNotchEQ.bands[i]
            band.filterType = types[i]
            band.frequency = freqs[i]
            band.bandwidth = bws[i]
            band.gain = gains[i]
            band.bypass = !active
        }
    }

    func updatePlaylistAppearance(id: UUID, name: String, icon: String, colorHex: String, patternRaw: String) {
        guard let idx = playlists.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { playlists[idx].name = trimmed }
        playlists[idx].icon = icon
        playlists[idx].colorHex = colorHex
        playlists[idx].patternRaw = patternRaw
        savePlaylists()
        showStatus("Liste görünümü güncellendi")
    }

    func createPlaylist(name: String, icon: String, colorHex: String, patternRaw: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        playlists.append(Playlist(name: trimmed, icon: icon, colorHex: colorHex, patternRaw: patternRaw))
        savePlaylists()
        showStatus("\(trimmed) listesi oluşturuldu")
    }

    func refreshLibrary() {
        let playCountsSnapshot = self.playCounts
        let startedAt = Date()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let allowedExts: Set<String> = ["mp3", "flac", "wav", "m4a", "aac", "aiff", "caf"]
            let savedMap = Dictionary(uniqueKeysWithValues: self.loadSavedSongs().map { ($0.fileName, $0) })

            ProStudyoFolderManager.shared.ensureFolderStructure()
            let scanSources: [(URL, String)] = [
                (ProStudyoFolderManager.shared.songsFolderURL, "Şarkılar"),
                (ProStudyoFolderManager.shared.beatsFolderURL, "Beat"),
                (Self.musicDirectory, "Şarkılar")
            ]

            var loaded: [Song] = []
            var seenNames: Set<String> = []
            for (dirURL, category) in scanSources {
                let files = (try? FileManager.default.contentsOfDirectory(
                    at: dirURL,
                    includingPropertiesForKeys: [.creationDateKey],
                    options: [.skipsHiddenFiles]
                )) ?? []
                for url in files {
                    let ext = url.pathExtension.lowercased()
                    guard allowedExts.contains(ext) else { continue }
                    let fileName = url.lastPathComponent
                    guard !seenNames.contains(fileName) else { continue }
                    seenNames.insert(fileName)
                    if var existing = savedMap[fileName] {
                        existing.folderCategory = category
                        existing.playCount = playCountsSnapshot[fileName] ?? existing.playCount
                        loaded.append(existing)
                    } else {
                        let meta = self.extractMetadata(from: url)
                        let date = (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
                        loaded.append(Song(
                            fileName: fileName,
                            title: meta.title,
                            artist: meta.artist,
                            duration: meta.duration,
                            dateAdded: date,
                            folderCategory: category,
                            playCount: playCountsSnapshot[fileName] ?? 0
                        ))
                    }
                }
            }

            // Keep all external in-place bookmarked songs right where they live (never copied!)
            for savedSong in savedMap.values where savedSong.isExternalInPlace {
                if !seenNames.contains(savedSong.fileName) {
                    seenNames.insert(savedSong.fileName)
                    var kept = savedSong
                    kept.playCount = playCountsSnapshot[kept.fileName] ?? kept.playCount
                    loaded.append(kept)
                }
            }

            let elapsedMs = Int(Date().timeIntervalSince(startedAt) * 1000)
            DiagnosticsTelemetryManager.shared.recordIndexingPerformance(trackCount: loaded.count, durationMs: elapsedMs)

            DispatchQueue.main.async {
                self.songs = loaded
                self.saveSongs()
                if let current = self.currentSong {
                    self.loadLyrics(for: current)
                }
            }
        }
    }

    func importFiles(urls: [URL]) {
        let playCountsSnapshot = self.playCounts
        let startedAt = Date()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let audioExts: Set<String> = ["mp3", "flac", "wav", "m4a", "aac", "aiff", "caf", "ogg", "opus"]
            var batchBuffer: [Song] = []
            var newFolderBookmarks: [(Data, String)] = []
            var importedCount = 0

            func buildSong(for fileURL: URL) -> Song {
                let bookmark = try? fileURL.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
                let meta = self.extractMetadata(from: fileURL)
                let fileName = fileURL.lastPathComponent
                let category = fileName.lowercased().contains("beat") ? "Beat" : "Şarkılar"
                return Song(
                    fileName: fileName,
                    title: meta.title,
                    artist: meta.artist,
                    duration: meta.duration,
                    dateAdded: Date(),
                    folderCategory: category,
                    playCount: playCountsSnapshot[fileName] ?? 0,
                    isDemoted: false,
                    externalBookmarkData: bookmark,
                    originalPathDisplay: fileURL.path
                )
            }

            func flushBatch(_ items: [Song]) {
                guard !items.isEmpty else { return }
                DispatchQueue.main.async {
                    for song in items {
                        if let existingIdx = self.songs.firstIndex(where: { $0.originalPathDisplay == song.originalPathDisplay || $0.fileName == song.fileName }) {
                            self.songs[existingIdx] = song
                        } else {
                            self.songs.insert(song, at: 0)
                        }
                    }
                }
            }

            for url in urls {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }

                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                    if let folderBM = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) {
                        newFolderBookmarks.append((folderBM, url.lastPathComponent))
                    }
                    if let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) {
                        for case let fileURL as URL in enumerator {
                            if audioExts.contains(fileURL.pathExtension.lowercased()) {
                                batchBuffer.append(buildSong(for: fileURL))
                                importedCount += 1
                                if batchBuffer.count >= 40 {
                                    flushBatch(batchBuffer)
                                    batchBuffer.removeAll(keepingCapacity: true)
                                }
                            }
                        }
                    }
                    continue
                }

                let ext = url.pathExtension.lowercased()
                if audioExts.contains(ext) {
                    batchBuffer.append(buildSong(for: url))
                    importedCount += 1
                    if batchBuffer.count >= 40 {
                        flushBatch(batchBuffer)
                        batchBuffer.removeAll(keepingCapacity: true)
                    }
                }
            }

            flushBatch(batchBuffer)
            let elapsedMs = Int(Date().timeIntervalSince(startedAt) * 1000)
            DiagnosticsTelemetryManager.shared.recordIndexingPerformance(trackCount: importedCount, durationMs: elapsedMs)

            DispatchQueue.main.async {
                for (bm, folderName) in newFolderBookmarks {
                    if !self.linkedFolderBookmarks.contains(bm) {
                        self.linkedFolderBookmarks.append(bm)
                        UserDefaults.standard.set(self.linkedFolderBookmarks, forKey: self.linkedFoldersKey)
                    }
                    if !self.linkedFolders.contains(folderName) {
                        self.linkedFolders.append(folderName)
                    }
                }
                self.saveSongs()
                if importedCount > 0 {
                    self.showStatus("\(importedCount) parça kopyalanmadan kendi klasöründen bağlandı ✓")
                }
            }
        }
    }

    @discardableResult
    private func addInPlaceSong(url: URL) -> Bool {
        let bookmark = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        let meta = extractMetadata(from: url)
        let fileName = url.lastPathComponent
        let category = fileName.lowercased().contains("beat") ? "Beat" : "Şarkılar"
        let song = Song(
            fileName: fileName,
            title: meta.title,
            artist: meta.artist,
            duration: meta.duration,
            dateAdded: Date(),
            folderCategory: category,
            playCount: playCounts[fileName] ?? 0,
            isDemoted: false,
            externalBookmarkData: bookmark,
            originalPathDisplay: url.path
        )
        if let existingIdx = songs.firstIndex(where: { $0.originalPathDisplay == url.path || $0.fileName == fileName }) {
            songs[existingIdx] = song
        } else {
            songs.insert(song, at: 0)
        }
        return true
    }

    private func linkFolderInPlace(folderURL: URL, audioExts: Set<String>) -> Int {
        if let folderBM = try? folderURL.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) {
            if !linkedFolderBookmarks.contains(folderBM) {
                linkedFolderBookmarks.append(folderBM)
                UserDefaults.standard.set(linkedFolderBookmarks, forKey: linkedFoldersKey)
            }
            if !linkedFolders.contains(folderURL.lastPathComponent) {
                linkedFolders.append(folderURL.lastPathComponent)
            }
        }
        var count = 0
        if let enumerator = FileManager.default.enumerator(at: folderURL, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) {
            for case let fileURL as URL in enumerator {
                if audioExts.contains(fileURL.pathExtension.lowercased()) {
                    if addInPlaceSong(url: fileURL) {
                        count += 1
                    }
                }
            }
        }
        return count
    }

    func playTransientLinkAudio(resolved: ResolvedLinkAudio) {
        let meta = extractMetadata(from: resolved.localTempURL)
        let song = Song(
            fileName: resolved.localTempURL.lastPathComponent,
            title: resolved.title,
            artist: resolved.artist,
            duration: meta.duration,
            dateAdded: Date(),
            folderCategory: "Web Akışı",
            playCount: 0,
            isDemoted: false,
            externalBookmarkData: try? resolved.localTempURL.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil),
            originalPathDisplay: resolved.sourceURLString,
            isTransientLink: true
        )
        songs.removeAll { $0.isTransientLink && $0.originalPathDisplay == resolved.sourceURLString }
        songs.insert(song, at: 0)
        playSong(song)
        if let art = resolved.artwork {
            self.currentArtwork = art
            self.updateNowPlayingInfo()
        }
        if let rawLyrics = resolved.extractedLyrics, !rawLyrics.isEmpty {
            let totalDur = meta.duration > 10 ? meta.duration : 150.0
            let parsedLRC = parseLRC(rawLyrics)
            if !parsedLRC.isEmpty {
                self.lyrics = parsedLRC
            } else {
                // Strip structural tags ([Intro], [Verse 1], [Chorus], etc.) so they don't shift sung lines
                let sungLines = rawLyrics
                    .components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty && !($0.hasPrefix("[") && $0.hasSuffix("]")) }

                let tempURL = resolved.localTempURL
                let targetSongId = song.id
                DispatchQueue.global(qos: .userInitiated).async {
                    let onsets = StudioAIEngine.shared.detectVocalOnsets(url: tempURL, maxDuration: totalDur)
                    let startVocal = onsets.first ?? min(8.0, totalDur * 0.08)
                    let endVocal = max(startVocal + 10.0, (onsets.last ?? (totalDur * 0.90)))
                    let span = max(8.0, endVocal - startVocal)

                    let weights: [Double] = sungLines.map { Double(max(6, $0.count)) }
                    let totalWeight = max(1.0, weights.reduce(0, +))

                    var aligned: [LyricLine] = []
                    var accum: Double = 0
                    for (idx, line) in sungLines.enumerated() {
                        let rawT = startVocal + (accum / totalWeight) * span
                        var snappedT = rawT
                        var bestDist = 0.65
                        for o in onsets {
                            let d = abs(o - rawT)
                            if d < bestDist {
                                bestDist = d
                                snappedT = o
                            }
                        }
                        if let prev = aligned.last, snappedT <= prev.time + 0.35 {
                            snappedT = prev.time + 0.45
                        }
                        aligned.append(LyricLine(time: snappedT, text: line))
                        accum += weights[idx]
                    }

                    DispatchQueue.main.async {
                        if self.currentSong?.id == targetSongId {
                            self.lyrics = aligned
                        }
                    }
                }
            }
        }
        showStatus("🔗 Geçici akıştan çalınıyor (telefon hafızasında kopya yok)")
    }

    func deleteSong(_ song: Song) {
        if currentSong?.id == song.id {
            pause()
            currentSong = nil
            audioFile = nil
            updateNowPlayingInfo()
        }
        if !song.isExternalInPlace {
            try? FileManager.default.removeItem(at: song.fileURL)
        }
        songs.removeAll { $0.id == song.id }
        favoriteFileNames.remove(song.fileName)
        upNextQueue.removeAll { $0.id == song.id }
        for i in playlists.indices {
            playlists[i].songFileNames.removeAll { $0 == song.fileName }
        }
        saveSongs()
        savePlaylists()
        saveFavorites()
    }

    func updateSongMetadata(songId: UUID, newTitle: String, newArtist: String) {
        guard let idx = songs.firstIndex(where: { $0.id == songId }) else { return }
        songs[idx].title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? songs[idx].title : newTitle
        songs[idx].artist = newArtist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Bilinmeyen Sanatçı" : newArtist
        if currentSong?.id == songId {
            currentSong = songs[idx]
            updateNowPlayingInfo()
        }
        saveSongs()
    }

    // MARK: Favorites & Queue

    func toggleFavorite(_ song: Song) {
        if favoriteFileNames.contains(song.fileName) {
            favoriteFileNames.remove(song.fileName)
        } else {
            favoriteFileNames.insert(song.fileName)
        }
        saveFavorites()
        syncRemoteCommandStates()
    }

    func isFavorite(_ song: Song) -> Bool {
        favoriteFileNames.contains(song.fileName)
    }

    func playNext(_ song: Song) {
        upNextQueue.insert(song, at: 0)
        showStatus("Sıradaki parça: \(song.title)")
    }

    func addToQueue(_ song: Song) {
        upNextQueue.append(song)
        showStatus("Sıraya eklendi: \(song.title)")
    }

    func removeFromQueue(at offsets: IndexSet) {
        upNextQueue.remove(atOffsets: offsets)
    }

    func removeFromQueue(songId: UUID) {
        upNextQueue.removeAll { $0.id == songId }
    }

    func moveInQueue(from source: IndexSet, to destination: Int) {
        upNextQueue.move(fromOffsets: source, toOffset: destination)
    }

    func clearQueue() {
        upNextQueue.removeAll()
        showStatus("Sıradaki şarkılar temizlendi")
    }

    func shuffleQueue() {
        upNextQueue.shuffle()
        showStatus("Sıradaki şarkılar karıştırıldı")
    }

    // MARK: 10-Band Parametric EQ & Live Spectrum (v4.3)

    private func configure10BandParametricEQ() {
        if let saved = UserDefaults.standard.array(forKey: eq10BandKey) as? [Float], saved.count == 10 {
            eq10BandGains = saved
        }
        if let rawPreset = UserDefaults.standard.string(forKey: headphonePresetKey),
           let preset = HeadphoneEQPreset(rawValue: rawPreset) {
            selectedHeadphonePreset = preset
        }
        for i in 0..<10 {
            let band = parametricEQNode.bands[i]
            band.filterType = (i == 0) ? .lowShelf : ((i == 9) ? .highShelf : .parametric)
            band.frequency = Self.parametric10Freqs[i]
            band.bandwidth = 1.0
            band.gain = eq10BandGains[i]
            band.bypass = !parametric10BandEnabled
        }
    }

    func setParametric10BandEnabled(_ enabled: Bool) {
        parametric10BandEnabled = enabled
        for i in 0..<10 {
            parametricEQNode.bands[i].bypass = !enabled
        }
    }

    func set10BandGain(index: Int, gain: Float) {
        guard index >= 0 && index < 10 else { return }
        eq10BandGains[index] = max(-12, min(12, gain))
        parametricEQNode.bands[index].gain = eq10BandGains[index]
        parametricEQNode.bands[index].bypass = !parametric10BandEnabled
        UserDefaults.standard.set(eq10BandGains, forKey: eq10BandKey)
    }

    func applyHeadphonePreset(_ preset: HeadphoneEQPreset) {
        selectedHeadphonePreset = preset
        parametric10BandEnabled = true
        eq10BandGains = preset.gains
        for i in 0..<10 {
            parametricEQNode.bands[i].gain = preset.gains[i]
            parametricEQNode.bands[i].bypass = false
        }
        UserDefaults.standard.set(eq10BandGains, forKey: eq10BandKey)
        UserDefaults.standard.set(preset.rawValue, forKey: headphonePresetKey)
        showStatus("EQ Profili: \(preset.rawValue)")
    }

    // MARK: Audiophile Hi-Fi DSP (v5.1 — Sıfır Ses Kısma Garantili)

    private func configureAudiophileDSPDefaults() {
        // Band 0: Subsonic <24 Hz High-Pass (0 dB çıkış kaybı, sadece duyulmayan çamuru temizler)
        audiophileEQNode.bands[0].filterType = .highPass
        audiophileEQNode.bands[0].frequency = 24.0
        audiophileEQNode.bands[0].bypass = !subsonicFilterEnabled

        // Band 1: ALC Low-Shelf (60 Hz)
        audiophileEQNode.bands[1].filterType = .lowShelf
        audiophileEQNode.bands[1].frequency = 60.0
        audiophileEQNode.bands[1].gain = 0
        audiophileEQNode.bands[1].bypass = !alcEnabled

        // Band 2: ALC High-Shelf (12 kHz)
        audiophileEQNode.bands[2].filterType = .highShelf
        audiophileEQNode.bands[2].frequency = 12000.0
        audiophileEQNode.bands[2].gain = 0
        audiophileEQNode.bands[2].bypass = !alcEnabled

        // Band 3: Crossfeed natural studio monitor warmth (650 Hz)
        audiophileEQNode.bands[3].filterType = .parametric
        audiophileEQNode.bands[3].frequency = 650.0
        audiophileEQNode.bands[3].bandwidth = 1.4
        audiophileEQNode.bands[3].gain = 0.8
        audiophileEQNode.bands[3].bypass = !crossfeedEnabled

        crossfeedReverb.loadFactoryPreset(.smallRoom)
        crossfeedReverb.wetDryMix = crossfeedEnabled ? (crossfeedStrength * 11.0) : 0.0
    }

    func setCrossfeed(enabled: Bool, strength: Float? = nil) {
        crossfeedEnabled = enabled
        if let s = strength { crossfeedStrength = max(0.1, min(1.0, s)) }
        crossfeedReverb.wetDryMix = enabled ? (crossfeedStrength * 11.0) : 0.0
        audiophileEQNode.bands[3].bypass = !enabled
    }

    func setALCEnabled(_ enabled: Bool) {
        alcEnabled = enabled
        refreshALCForCurrentVolume()
    }

    func refreshALCForCurrentVolume() {
        guard alcEnabled else {
            audiophileEQNode.bands[1].bypass = true
            audiophileEQNode.bands[2].bypass = true
            return
        }
        let vol = AVAudioSession.sharedInstance().outputVolume // 0.0 ... 1.0
        // Düşük seste (<0.55) Fletcher-Munson telafisi; yüksek seste 0 dB
        let lowFactor = max(0.0, min(1.0, (0.55 - vol) / 0.45))
        audiophileEQNode.bands[1].gain = lowFactor * 4.5
        audiophileEQNode.bands[2].gain = lowFactor * 3.0
        audiophileEQNode.bands[1].bypass = false
        audiophileEQNode.bands[2].bypass = false
    }

    func setSubsonicFilterEnabled(_ enabled: Bool) {
        subsonicFilterEnabled = enabled
        audiophileEQNode.bands[0].bypass = !enabled
    }

    func setStereoBalance(_ balance: Float) {
        stereoBalance = max(-1.0, min(1.0, balance))
        playerNode.pan = stereoBalance
    }

    func setMonoOutputEnabled(_ enabled: Bool) {
        monoOutputEnabled = enabled
        if let file = audioFile {
            let wasPlaying = isPlaying
            let pos = currentTime
            playerNode.stop()
            connectGraph(format: file.processingFormat)
            if wasPlaying, let cur = currentSong {
                playSong(cur, startAt: pos)
            }
        }
    }

    func setReplayGainMode(_ mode: ReplayGainMode) {
        replayGainMode = mode
        if let cur = currentSong {
            applyReplayGainForFile(url: cur.fileURL)
        }
    }

    func applyAutoEQ10BandGains(_ gains: [Float], label: String) {
        guard gains.count == 10 else { return }
        parametric10BandEnabled = true
        eq10BandGains = gains
        for i in 0..<10 {
            parametricEQNode.bands[i].gain = gains[i]
            parametricEQNode.bands[i].bypass = false
        }
        UserDefaults.standard.set(eq10BandGains, forKey: eq10BandKey)
        showStatus("AutoEQ Uygulandı: \(label)")
    }

    private func applyReplayGainForFile(url: URL) {
        let tags = ReplayGainTagReader.shared.readTags(from: url)
        if let tg = tags.trackGainDB {
            activeReplayGainInfo = String(format: "Track %+.1f dB", tg) + (tags.albumGainDB != nil ? String(format: " · Album %+.1f dB", tags.albumGainDB!) : "")
        } else if let ag = tags.albumGainDB {
            activeReplayGainInfo = String(format: "Album %+.1f dB", ag)
        } else {
            activeReplayGainInfo = nil
        }

        guard replayGainMode != .off else {
            audiophileEQNode.globalGain = 0
            return
        }
        let targetDB: Float? = (replayGainMode == .track) ? (tags.trackGainDB ?? tags.albumGainDB) : (tags.albumGainDB ?? tags.trackGainDB)
        if let db = targetDB {
            // Sadece makul aralıkta uygula
            audiophileEQNode.globalGain = max(-6.0, min(6.0, db))
        } else {
            audiophileEQNode.globalGain = 0
        }
    }

    private func detectLeadingSilenceSeconds(file: AVAudioFile) -> TimeInterval {
        let fmt = file.processingFormat
        let sr = fmt.sampleRate
        let maxFrames = AVAudioFrameCount(min(Int64(sr * 6.0), file.length))
        guard maxFrames > 1024,
              let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: maxFrames) else { return 0 }
        let savedPos = file.framePosition
        file.framePosition = 0
        try? file.read(into: buf, frameCount: maxFrames)
        file.framePosition = savedPos

        guard let ch0 = buf.floatChannelData?[0] else { return 0 }
        let n = Int(buf.frameLength)
        let threshold: Float = 0.004 // ~ -48 dBFS
        for i in stride(from: 0, to: n, by: 128) {
            if abs(ch0[i]) >= threshold {
                return max(0, Double(i) / max(1, sr) - 0.08)
            }
        }
        return 0
    }

    func setSpectrumMonitoringActive(_ active: Bool) {
        wantsSpectrumMonitoring = active
        if active && !isAppInBackground && !isThermalThrottling {
            installLiveSpectrumTapIfNeeded()
        } else {
            removeSpectrumTap()
        }
    }

    private func removeSpectrumTap() {
        guard isSpectrumTapInstalled else { return }
        engine.mainMixerNode.removeTap(onBus: 0)
        isSpectrumTapInstalled = false
        smoothedVULeftDB = -20.0
        smoothedVURightDB = -20.0
        DispatchQueue.main.async {
            self.vuLeftDB = -20.0
            self.vuRightDB = -20.0
            self.vuLeftPeakDB = -20.0
            self.vuRightPeakDB = -20.0
        }
    }

    private func installLiveSpectrumTapIfNeeded() {
        guard !isSpectrumTapInstalled, !isAppInBackground, !isThermalThrottling, !isLowPowerMode else { return }
        isSpectrumTapInstalled = true
        let mixer = engine.mainMixerNode
        let format = mixer.outputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0 else {
            isSpectrumTapInstalled = false
            return
        }
        mixer.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self = self, self.isPlaying else { return }
            // 20 FPS UI Throttle (Pil & Isı Koruması: saniyede en fazla 20 ana-thread güncellemesi)
            let now = CACurrentMediaTime()
            guard now - self.lastSpectrumDispatchTime >= 0.05 else { return }
            self.lastSpectrumDispatchTime = now

            guard let channelData = buffer.floatChannelData else { return }
            let ch0 = channelData[0]
            let ch1 = buffer.format.channelCount > 1 ? channelData[1] : ch0
            let n = Int(buffer.frameLength)
            guard n >= 64 else { return }

            // True Stereo Left & Right RMS + Peak -> Analog VU (-20 dB ... +3 dB, 0 VU = -14 dBFS)
            var sumSqL: Float = 0
            var sumSqR: Float = 0
            var peakL: Float = 0
            var peakR: Float = 0
            for k in 0..<n {
                let l = ch0[k]
                let r = ch1[k]
                sumSqL += l * l
                sumSqR += r * r
                let al = abs(l)
                let ar = abs(r)
                if al > peakL { peakL = al }
                if ar > peakR { peakR = ar }
            }
            let rmsL = sqrt(sumSqL / Float(n))
            let rmsR = sqrt(sumSqR / Float(n))
            let dbfsL = 20.0 * log10(max(rmsL, 0.00001))
            let dbfsR = 20.0 * log10(max(rmsR, 0.00001))
            let peakDbfsL = 20.0 * log10(max(peakL, 0.00001))
            let peakDbfsR = 20.0 * log10(max(peakR, 0.00001))

            // Map -14 dBFS -> 0 VU, clamped to authentic VU arc range [-20, +3]
            let rawVUL = min(3.0, max(-20.0, dbfsL + 14.0))
            let rawVUR = min(3.0, max(-20.0, dbfsR + 14.0))
            let rawPeakVUL = min(3.0, max(-20.0, peakDbfsL + 11.0))
            let rawPeakVUR = min(3.0, max(-20.0, peakDbfsR + 11.0))

            // Analog VU needle ballistics: fast attack (0.45), smooth release (0.22)
            let alphaL: Float = rawVUL > self.smoothedVULeftDB ? 0.45 : 0.22
            let alphaR: Float = rawVUR > self.smoothedVURightDB ? 0.45 : 0.22
            self.smoothedVULeftDB += (rawVUL - self.smoothedVULeftDB) * alphaL
            self.smoothedVURightDB += (rawVUR - self.smoothedVURightDB) * alphaR
            let finalL = self.smoothedVULeftDB
            let finalR = self.smoothedVURightDB

            let bandCount = 16
            let chunk = max(1, n / bandCount)
            var out = [CGFloat](repeating: 0.08, count: bandCount)
            for b in 0..<bandCount {
                let start = b * chunk
                let end = min(n, start + chunk)
                var sumSq: Float = 0
                for k in start..<end {
                    let s = (ch0[k] + ch1[k]) * 0.5
                    sumSq += s * s
                }
                let rms = sqrt(sumSq / Float(max(1, end - start)))
                let weight: Float = 1.0 + Float(b) * 0.14
                out[b] = min(1.0, max(0.08, CGFloat(rms * 4.5 * weight)))
            }
            DispatchQueue.main.async {
                self.spectrumBands = out
                self.vuLeftDB = finalL
                self.vuRightDB = finalR
                self.vuLeftPeakDB = rawPeakVUL
                self.vuRightPeakDB = rawPeakVUR
            }
        }
    }

    // MARK: Custom Metadata & Cover Art Override (Zero-Copy Safe)

    static var customArtworkDirectory: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("ProStudyoCustomArtworks", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func customArtworkImage(forFileName fileName: String) -> UIImage? {
        let safe = fileName.replacingOccurrences(of: "/", with: "_")
        let url = customArtworkDirectory.appendingPathComponent(safe + ".jpg")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func loadCustomArtwork(for song: Song) -> UIImage? {
        Self.customArtworkImage(forFileName: song.fileName)
    }

    func updateSongMetadata(
        songId: UUID,
        title: String,
        artist: String,
        category: String,
        customArtwork: UIImage?
    ) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let idx = songs.firstIndex(where: { $0.id == songId }) else { return }

        if !cleanTitle.isEmpty { songs[idx].title = cleanTitle }
        songs[idx].artist = cleanArtist.isEmpty ? "Bilinmeyen Sanatçı" : cleanArtist
        songs[idx].folderCategory = category

        let updatedSong = songs[idx]
        if let art = customArtwork, let data = art.jpegData(compressionQuality: 0.85) {
            let safe = updatedSong.fileName.replacingOccurrences(of: "/", with: "_")
            let url = Self.customArtworkDirectory.appendingPathComponent(safe + ".jpg")
            try? data.write(to: url, options: .atomic)
            if currentSong?.id == songId {
                self.currentArtwork = art
                self.updateAmbientColor(from: art)
            }
        }
        if currentSong?.id == songId {
            self.currentSong = updatedSong
            self.updateNowPlayingInfo()
        }
        saveSongs()
        showStatus("Şarkı bilgileri güncellendi ✓")
    }

    // MARK: Playlists + Export / Import (Feature #4)

    func createPlaylist(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        playlists.append(Playlist(name: trimmed))
        savePlaylists()
    }

    func deletePlaylist(_ playlist: Playlist) {
        playlists.removeAll { $0.id == playlist.id }
        savePlaylists()
    }

    func addSong(_ song: Song, to playlistId: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        if !playlists[idx].songFileNames.contains(song.fileName) {
            playlists[idx].songFileNames.append(song.fileName)
            savePlaylists()
            showStatus("\"\(playlists[idx].name)\" listesine eklendi")
        }
    }

    func addSongs(_ songList: [Song], to playlistId: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        var added = 0
        for song in songList {
            if !playlists[idx].songFileNames.contains(song.fileName) {
                playlists[idx].songFileNames.append(song.fileName)
                added += 1
            }
        }
        if added > 0 {
            savePlaylists()
            showStatus("\(added) şarkı \"\(playlists[idx].name)\" listesine eklendi")
        }
    }

    func removeSong(_ fileName: String, from playlistId: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        playlists[idx].songFileNames.removeAll { $0 == fileName }
        savePlaylists()
    }

    func songsInPlaylist(_ playlist: Playlist) -> [Song] {
        playlist.songFileNames.compactMap { fname in
            songs.first { $0.fileName == fname }
        }
    }

    func exportPlaylistsBackupFile() -> URL? {
        let backup = PlaylistBackup(
            playlists: playlists,
            favoriteFileNames: Array(favoriteFileNames)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(backup) else { return nil }
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyo_Listeler_Yedek.json")
        do {
            try data.write(to: tempURL, options: .atomic)
            return tempURL
        } catch {
            return nil
        }
    }

    func importPlaylistsBackup(from url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let ext = url.pathExtension.lowercased()
        if ext == "m3u" || ext == "m3u8" {
            importM3UPlaylist(from: url)
            return
        }

        guard let data = try? Data(contentsOf: url),
              let backup = try? JSONDecoder().decode(PlaylistBackup.self, from: data) else {
            showStatus("Yedek dosyası okunamadı")
            return
        }

        var addedPlaylists = 0
        for imported in backup.playlists {
            if let existingIdx = playlists.firstIndex(where: { $0.name.lowercased() == imported.name.lowercased() }) {
                for fname in imported.songFileNames where !playlists[existingIdx].songFileNames.contains(fname) {
                    playlists[existingIdx].songFileNames.append(fname)
                }
            } else {
                playlists.append(imported)
                addedPlaylists += 1
            }
        }
        for fav in backup.favoriteFileNames {
            favoriteFileNames.insert(fav)
        }
        savePlaylists()
        saveFavorites()
        showStatus("\(addedPlaylists) yeni liste ve favoriler geri yüklendi")
    }

    private func importM3UPlaylist(from url: URL) {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            showStatus("M3U dosyası okunamadı")
            return
        }
        let name = url.deletingPathExtension().lastPathComponent
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }

        var matchedFiles: [String] = []
        for line in lines {
            let base = URL(fileURLWithPath: line).lastPathComponent
            if let match = songs.first(where: { $0.fileName.lowercased() == base.lowercased() || $0.title.lowercased() == base.lowercased() }) {
                if !matchedFiles.contains(match.fileName) {
                    matchedFiles.append(match.fileName)
                }
            }
        }

        playlists.append(Playlist(name: name, songFileNames: matchedFiles))
        savePlaylists()
        showStatus("\"\(name)\" içe aktarıldı (\(matchedFiles.count) şarkı eşleşti)")
    }

    // MARK: Metadata, Artwork & LRC Lyrics

    private func extractMetadata(from url: URL) -> (title: String, artist: String, duration: TimeInterval) {
        let asset = AVURLAsset(url: url)
        let duration = CMTimeGetSeconds(asset.duration)
        var title = url.deletingPathExtension().lastPathComponent
        var artist = "Bilinmeyen Sanatçı"

        for item in asset.commonMetadata {
            if item.commonKey == .commonKeyTitle, let val = item.stringValue, !val.isEmpty {
                title = val
            } else if item.commonKey == .commonKeyArtist, let val = item.stringValue, !val.isEmpty {
                artist = val
            }
        }
        return (title, artist, duration.isFinite ? duration : 0)
    }

    private func extractArtwork(from url: URL) -> UIImage? {
        let asset = AVURLAsset(url: url)
        for item in asset.commonMetadata {
            if item.commonKey == .commonKeyArtwork, let data = item.dataValue, let img = UIImage(data: data) {
                return img
            }
        }
        return nil
    }

    func loadLyrics(for song: Song) {
        if let lrcURL = ProStudyoFolderManager.shared.findLyricsFile(for: song.fileURL),
           let content = try? String(contentsOf: lrcURL, encoding: .utf8) {
            let parsed = parseLRC(content)
            if !parsed.isEmpty {
                lyrics = parsed
                return
            }
            // Plain text fallback timed softly across track duration
            let plainLines = content.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            if !plainLines.isEmpty {
                let step = max(2.5, (duration > 10 ? duration : Double(plainLines.count * 4)) / Double(plainLines.count))
                lyrics = plainLines.enumerated().map { LyricLine(time: Double($0.offset) * step, text: $0.element) }
                return
            }
        }
        // Embedded audio lyrics (ID3 USLT / M4A ©lyr) fallback
        let asset = AVURLAsset(url: song.fileURL)
        if let embedded = asset.lyrics, !embedded.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let parsed = parseLRC(embedded)
            if !parsed.isEmpty {
                lyrics = parsed
                return
            }
            let plainLines = embedded.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            let step = max(2.5, (duration > 10 ? duration : Double(max(1, plainLines.count) * 4)) / Double(max(1, plainLines.count)))
            lyrics = plainLines.enumerated().map { LyricLine(time: Double($0.offset) * step, text: $0.element) }
            return
        }
        lyrics = []
    }

    private func parseLRC(_ content: String) -> [LyricLine] {
        var result: [LyricLine] = []
        let pattern = #"\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]\s*(.*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        for line in content.components(separatedBy: .newlines) {
            let ns = line as NSString
            let range = NSRange(location: 0, length: ns.length)
            if let match = regex.firstMatch(in: line, range: range) {
                let min = Double(ns.substring(with: match.range(at: 1))) ?? 0
                let sec = Double(ns.substring(with: match.range(at: 2))) ?? 0
                var frac: Double = 0
                if match.range(at: 3).location != NSNotFound {
                    let fracStr = ns.substring(with: match.range(at: 3))
                    frac = (Double(fracStr) ?? 0) / (fracStr.count == 3 ? 1000.0 : 100.0)
                }
                let text = ns.substring(with: match.range(at: 4)).trimmingCharacters(in: .whitespaces)
                if !text.isEmpty {
                    result.append(LyricLine(time: min * 60 + sec + frac, text: text))
                }
            }
        }
        return result.sorted { $0.time < $1.time }
    }

    // MARK: Persistence

    private func loadSavedSongs() -> [Song] {
        guard let data = UserDefaults.standard.data(forKey: metadataKey),
              let decoded = try? JSONDecoder().decode([Song].self, from: data) else { return [] }
        return decoded
    }

    private func saveSongs() {
        if let data = try? JSONEncoder().encode(songs) {
            UserDefaults.standard.set(data, forKey: metadataKey)
        }
    }

    private func savePlaylists() {
        if let data = try? JSONEncoder().encode(playlists) {
            UserDefaults.standard.set(data, forKey: playlistsKey)
        }
    }

    private func saveFavorites() {
        UserDefaults.standard.set(Array(favoriteFileNames), forKey: favoritesKey)
    }

    private func saveEQSettings() {
        UserDefaults.standard.set(eqGains, forKey: eqGainsKey)
        UserDefaults.standard.set(eqEnabled, forKey: eqEnabledKey)
        UserDefaults.standard.set(selectedPresetName, forKey: eqPresetKey)
    }

    private func loadPersistedSettings() {
        if let data = UserDefaults.standard.data(forKey: playlistsKey),
           let decoded = try? JSONDecoder().decode([Playlist].self, from: data) {
            playlists = decoded
        }
        if let favs = UserDefaults.standard.stringArray(forKey: favoritesKey) {
            favoriteFileNames = Set(favs)
        }
        if let gains = UserDefaults.standard.array(forKey: eqGainsKey) as? [Float], gains.count == 5 {
            eqGains = gains
        }
        if UserDefaults.standard.object(forKey: eqEnabledKey) != nil {
            eqEnabled = UserDefaults.standard.bool(forKey: eqEnabledKey)
        }
        if let preset = UserDefaults.standard.string(forKey: eqPresetKey) {
            selectedPresetName = preset
        }
        if let savedCounts = UserDefaults.standard.dictionary(forKey: playCountsKey) as? [String: Int] {
            playCounts = savedCounts
        }
        if let savedPins = UserDefaults.standard.stringArray(forKey: pinnedKey) {
            pinnedFileNames = Set(savedPins)
        }
        if UserDefaults.standard.object(forKey: autoLevelKey) != nil {
            autoLevelEnabled = UserDefaults.standard.bool(forKey: autoLevelKey)
        }
        if UserDefaults.standard.object(forKey: autoMixKey) != nil {
            autoMixEnabled = UserDefaults.standard.bool(forKey: autoMixKey)
        }
        applyEQSettings()
    }

    private func saveLastPlayedTrack() {
        if let song = currentSong {
            UserDefaults.standard.set(song.fileName, forKey: lastTrackKey)
            UserDefaults.standard.set(currentTime, forKey: lastPosKey)
        }
    }

    private func restoreLastPlayedTrack() {
        guard let fname = UserDefaults.standard.string(forKey: lastTrackKey),
              let song = songs.first(where: { $0.fileName == fname }) else { return }
        let savedPos = UserDefaults.standard.double(forKey: lastPosKey)
        currentSong = song
        currentArtwork = extractArtwork(from: song.fileURL)
        duration = song.duration
        currentTime = min(savedPos, song.duration)
        loadLyrics(for: song)
        if let file = try? AVAudioFile(forReading: song.fileURL) {
            audioFile = file
            sampleRate = file.processingFormat.sampleRate
            totalFrames = file.length
            duration = Double(file.length) / sampleRate
            let ext = song.fileURL.pathExtension.uppercased()
            let khz = String(format: "%.1f kHz", sampleRate / 1000.0)
            formatBadge = "\(ext) · \(khz)"
        }
    }

    func showStatus(_ msg: String) {
        DispatchQueue.main.async {
            self.statusMessage = msg
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                if self.statusMessage == msg {
                    self.statusMessage = nil
                }
            }
        }
    }

    static func formatTime(_ time: TimeInterval) -> String {
        guard time.isFinite && time >= 0 else { return "0:00" }
        let total = Int(time)
        let min = total / 60
        let sec = total % 60
        return String(format: "%d:%02d", min, sec)
    }

    static func formatLRCTime(_ time: TimeInterval) -> String {
        guard time.isFinite && time >= 0 else { return "[00:00]" }
        let total = Int(time)
        let min = total / 60
        let sec = total % 60
        return String(format: "[%02d:%02d]", min, sec)
    }

    static func formatTimeWithCentiseconds(_ time: TimeInterval) -> String {
        guard time.isFinite && time >= 0 else { return "00:00.00" }
        let totalMs = Int(round(time * 100.0))
        let min = totalMs / 6000
        let sec = (totalMs % 6000) / 100
        let cs = totalMs % 100
        return String(format: "%02d:%02d.%02d", min, sec, cs)
    }

    static func formatLRCTimeDetailed(_ time: TimeInterval) -> String {
        "[\(formatTimeWithCentiseconds(time))]"
    }

    // MARK: - v3.0 Pro Features (Pins, AutoMix, Auto-Level, Pitch, Metronome/Count-In, Waveform, Ambient Color, Version Groups)

    var effectiveCrossfadeSeconds: Double {
        if autoMixEnabled {
            // 2-bar musical transition locked to active BPM (clamped 3.0...6.5s)
            let beatSec = 60.0 / Double(max(70, min(165, metronomeBPM)))
            return max(3.0, min(6.5, beatSec * 8.0))
        }
        return crossfadeDuration
    }

    func togglePin(_ song: Song) {
        if pinnedFileNames.contains(song.fileName) {
            pinnedFileNames.remove(song.fileName)
            showStatus("\(song.title) sabitlemesi kaldırıldı")
        } else {
            pinnedFileNames.insert(song.fileName)
            showStatus("📌 \(song.title) başa sabitlendi")
        }
        UserDefaults.standard.set(Array(pinnedFileNames), forKey: pinnedKey)
    }

    func isPinned(_ song: Song) -> Bool {
        pinnedFileNames.contains(song.fileName)
    }

    func setAutoLevel(_ enabled: Bool) {
        autoLevelEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: autoLevelKey)
        applyAutoLevelGain()
    }

    func setAutoMix(_ enabled: Bool) {
        autoMixEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: autoMixKey)
        showStatus(enabled ? "Akıllı BPM AutoMix aktif" : "AutoMix kapatıldı")
    }

    func setPitchSemitones(_ semitones: Float) {
        pitchSemitones = max(-12, min(12, round(semitones)))
        timePitch.pitch = pitchSemitones * 100.0
    }

    func applyAutoLevelGain() {
        var totalDb: Float = abGainCompensationDb
        if autoLevelEnabled {
            totalDb += currentReplayGainDb
        }
        if isAIMasterEnabled {
            // AI Master Polish (-14 LUFS loudness-compensated presence)
            totalDb += 1.2
        }
        let linear = powf(10.0, totalDb / 20.0)
        playerNode.volume = max(0.25, min(1.65, linear))
    }

    func setAIMasterEnabled(_ enabled: Bool) {
        isAIMasterEnabled = enabled
        if enabled {
            // 5-band AI Mastering Polish (60Hz, 230Hz, 910Hz, 4000Hz, 14000Hz):
            // Tight sub (+1.5), mud cut (-1.8), vocal presence (+2.0), de-harsh (-2.2), air shelf (+1.5)
            eqEnabled = true
            eqGains = [1.5, -1.8, 2.0, -2.2, 1.5]
            applyEQSettings()
        }
        applyAutoLevelGain()
        showStatus(enabled ? "✨ AI Cila & Mastering aktif (-14 LUFS)" : "AI Mastering kapatıldı")
    }

    func setABGainCompensation(db: Float) {
        abGainCompensationDb = max(-12.0, min(12.0, db))
        applyAutoLevelGain()
    }

    func setUserVolume(_ value: Float) {
        let clamped = max(0.0, min(1.0, value))
        let hitBoundary = (clamped <= 0.005 && userVolume > 0.01) || (clamped >= 0.995 && userVolume < 0.99)
        userVolume = clamped
        if clamped > 0.02 {
            lastNonZeroVolume = clamped
        }
        // Çift yönlü iPhone donanım sistem sesi entegrasyonu (çift ses kısma yok: mainMixer 1.0 kalır)
        engine.mainMixerNode.outputVolume = 1.0
        SystemVolumeBridge.shared.setSystemVolume(clamped)
        refreshALCForCurrentVolume()
        if hitBoundary {
            SystemHaptics.boundarySnap()
        }
    }

    func toggleMute() {
        if userVolume <= 0.01 {
            setUserVolume(max(0.25, lastNonZeroVolume))
        } else {
            lastNonZeroVolume = userVolume
            setUserVolume(0.0)
        }
    }

    func loadWaveformAndSections(for song: Song) {
        if let cached = waveformCache[song.fileName] {
            self.currentWaveform = cached.0
            self.currentSections = cached.1
            self.currentReplayGainDb = cached.2
            self.applyAutoLevelGain()
            return
        }
        let targetFile = song.fileName
        StudioAIEngine.shared.generateWaveformAndSections(url: song.fileURL) { [weak self] peaks, sections, rgDb in
            guard let self = self else { return }
            self.waveformCache[targetFile] = (peaks, sections, rgDb)
            if self.currentSong?.fileName == targetFile {
                self.currentWaveform = peaks
                self.currentSections = sections
                self.currentReplayGainDb = rgDb
                self.applyAutoLevelGain()
            }
        }
    }

    func applySectionLoop(_ section: SongSection) {
        abLoopStart = section.startTime
        abLoopEnd = section.endTime
        isABLoopEnabled = true
        seek(to: section.startTime)
        showStatus("🔁 \(section.label) bölümü döngüye alındı")
    }

    var groupedSongs: [SongVersionGroup] {
        var map: [String: [Song]] = [:]
        var order: [String] = []
        for song in sortedSongs {
            let key = ProStudyoFolderManager.shared.versionGroupKey(for: song.fileName)
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(song)
        }
        return order.compactMap { key in
            guard let list = map[key], let first = list.first else { return nil }
            return SongVersionGroup(id: key, displayTitle: first.title, songs: list)
        }
    }

    // MARK: Adaptive Ambient Color Extractor (from Artwork or AppIcon)

    func updateAmbientColor(from image: UIImage?) {
        let source = image ?? AppIconArtworkLoader.appIconImage
        guard let cgImage = source?.cgImage else {
            ambientColorHex = "#F55C73"
            return
        }
        DispatchQueue.global(qos: .utility).async {
            let w = 12, h = 12
            var raw = [UInt8](repeating: 0, count: w * h * 4)
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(
                data: &raw, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))

            var bestR: Double = 245, bestG: Double = 92, bestB: Double = 115
            var bestScore: Double = -1
            for i in stride(from: 0, to: raw.count, by: 4) {
                let r = Double(raw[i])
                let g = Double(raw[i + 1])
                let b = Double(raw[i + 2])
                let maxC = max(r, max(g, b))
                let minC = min(r, min(g, b))
                let sat = maxC > 1 ? (maxC - minC) / maxC : 0
                let lum = (r + g + b) / (3.0 * 255.0)
                // Prefer rich, vivid mid-tones over black/white pixels
                let score = sat * (1.0 - abs(lum - 0.55))
                if score > bestScore && lum > 0.15 {
                    bestScore = score
                    bestR = r; bestG = g; bestB = b
                }
            }
            let hex = String(format: "#%02X%02X%02X", Int(bestR), Int(bestG), Int(bestB))
            DispatchQueue.main.async {
                self.ambientColorHex = hex
            }
        }
    }

    // MARK: Smart Metronome & 4-Beat Count-In

    func toggleMetronome(bpm: Int? = nil) {
        if let bpm = bpm { metronomeBPM = max(55, min(200, bpm)) }
        if metronomeEnabled {
            stopMetronome()
        } else {
            startMetronome(bpm: metronomeBPM)
        }
    }

    func startMetronome(bpm: Int) {
        stopMetronome()
        metronomeBPM = max(55, min(200, bpm))
        metronomeEnabled = true
        metronomeBeatIndex = 0
        ensureEngineRunning()
        if !metronomeNode.isPlaying { metronomeNode.play() }
        let interval = 60.0 / Double(metronomeBPM)
        playMetronomeClick(accent: true)
        metronomeTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self = self, self.metronomeEnabled else { return }
            self.metronomeBeatIndex = (self.metronomeBeatIndex + 1) % 4
            self.playMetronomeClick(accent: self.metronomeBeatIndex == 0)
        }
    }

    func stopMetronome() {
        metronomeEnabled = false
        metronomeTimer?.invalidate()
        metronomeTimer = nil
    }

    func startCountIn(bpm: Int, completion: @escaping () -> Void) {
        let clampedBPM = max(60, min(180, bpm))
        let beatSec = 60.0 / Double(clampedBPM)
        ensureEngineRunning()
        if !metronomeNode.isPlaying { metronomeNode.play() }

        for beat in 1...4 {
            let delay = beatSec * Double(beat - 1)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self = self else { return }
                self.countInBeat = beat
                self.playMetronomeClick(accent: beat == 1)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + beatSec * 4.0) { [weak self] in
            self?.countInBeat = 0
            completion()
        }
    }

    private func playMetronomeClick(accent: Bool) {
        let sr = 44100.0
        let frameCount: AVAudioFrameCount = 1600 // ~36ms crisp click
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1),
              let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: frameCount),
              let ptr = buf.floatChannelData?[0] else { return }
        buf.frameLength = frameCount
        let freq = accent ? 1320.0 : 880.0
        let amp: Float = accent ? 0.55 : 0.35
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sr
            let env = Float(exp(-t * 95.0))
            ptr[i] = amp * env * Float(sin(2.0 * Double.pi * freq * t))
        }
        metronomeNode.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        if !metronomeNode.isPlaying { metronomeNode.play() }
    }
}
