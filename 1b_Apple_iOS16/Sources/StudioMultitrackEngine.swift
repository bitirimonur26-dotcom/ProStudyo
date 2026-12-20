import SwiftUI
import AVFoundation

// MARK: - Sütun 1: Çok Kanallı Stüdyo Kayıt, Punch-In/Out, Vocal Comping & Scale-Lock

enum StudioTrackRole: String, CaseIterable, Identifiable, Codable {
    case beat = "Beat / Altyapı"
    case leadVocal = "Ana Vokal"
    case doubleVocal = "Double / Back"
    case adLib = "Ad-Lib / FX"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .beat: return "waveform"
        case .leadVocal: return "mic.fill"
        case .doubleVocal: return "person.2.wave.2.fill"
        case .adLib: return "sparkles"
        }
    }

    var accentHex: String {
        switch self {
        case .beat: return "#38CCEB"
        case .leadVocal: return "#FAAE3D"
        case .doubleVocal: return "#A855F7"
        case .adLib: return "#EC4899"
        }
    }
}

struct StudioTrackTake: Identifiable, Codable, Equatable {
    let id: UUID
    var label: String
    var filePath: String
    var recordedAt: Date
    var duration: TimeInterval

    var fileURL: URL { URL(fileURLWithPath: filePath) }
}

struct StudioChannelStrip: Identifiable, Equatable {
    let id: UUID
    let role: StudioTrackRole
    var volume: Float = 0.85      // 0...1.2
    var pan: Float = 0.0          // -1 (L) ... +1 (R)
    var isMuted: Bool = false
    var isSolo: Bool = false
    var takes: [StudioTrackTake] = []
    var activeTakeIndex: Int = 0

    var activeTake: StudioTrackTake? {
        guard !takes.isEmpty else { return nil }
        let safeIdx = max(0, min(takes.count - 1, activeTakeIndex))
        return takes[safeIdx]
    }
}

final class StudioMultitrackEngine: ObservableObject {
    static let shared = StudioMultitrackEngine()

    @Published var channels: [StudioChannelStrip] = [
        StudioChannelStrip(id: UUID(), role: .beat, volume: 0.82, pan: 0.0),
        StudioChannelStrip(id: UUID(), role: .leadVocal, volume: 1.0, pan: 0.0),
        StudioChannelStrip(id: UUID(), role: .doubleVocal, volume: 0.65, pan: -0.28),
        StudioChannelStrip(id: UUID(), role: .adLib, volume: 0.60, pan: 0.32)
    ]

    @Published var selectedRecordRole: StudioTrackRole = .leadVocal
    @Published var isPlaying: Bool = false
    @Published var isRecording: Bool = false
    @Published var countdownBeatsLeft: Int = 0
    @Published var currentTime: TimeInterval = 0
    @Published var totalDuration: TimeInterval = 0

    // Punch-In / Punch-Out
    @Published var punchEnabled: Bool = false
    @Published var punchInSec: TimeInterval = 0
    @Published var punchOutSec: TimeInterval = 16

    // Scale-Lock Monitoring (Tonalite Kilidi)
    @Published var scaleLockEnabled: Bool = true
    @Published var scaleLockKey: String = "A Minör"
    @Published var scaleLockStrength: Float = 0.35
    @Published var statusMessage: String = ""

    static let availableScales: [String] = [
        "A Minör", "C Minör", "D Minör", "E Minör", "F# Minör", "G Minör",
        "C Majör", "D Majör", "G Majör", "F Majör"
    ]

    private let engine = AVAudioEngine()
    private var players: [StudioTrackRole: AVAudioPlayerNode] = [:]
    private var recorder: AVAudioRecorder? = nil
    private var activeRecordingURL: URL? = nil
    private var scopedBeatURL: URL? = nil
    private var playbackTimer: Timer? = nil
    private var countdownTimer: Timer? = nil
    private var startTimestamp: Date? = nil

    private init() {
        for role in StudioTrackRole.allCases {
            let node = AVAudioPlayerNode()
            players[role] = node
            engine.attach(node)
        }
    }

    func loadBeat(from song: Song) {
        if let prev = scopedBeatURL {
            prev.stopAccessingSecurityScopedResource()
            scopedBeatURL = nil
        }
        let url = song.fileURL
        if song.isExternalInPlace && url.startAccessingSecurityScopedResource() {
            scopedBeatURL = url
        }
        let dur = (try? AVAudioFile(forReading: url)).map { Double($0.length) / max(1, $0.processingFormat.sampleRate) } ?? song.duration
        if let idx = channels.firstIndex(where: { $0.role == .beat }) {
            let take = StudioTrackTake(id: UUID(), label: song.title, filePath: url.path, recordedAt: Date(), duration: dur)
            channels[idx].takes = [take]
            channels[idx].activeTakeIndex = 0
            totalDuration = max(totalDuration, dur)
            statusMessage = "Beat kanala yüklendi: \(song.title)"
        }
    }

    func updateChannelMix(role: StudioTrackRole, volume: Float? = nil, pan: Float? = nil, toggleMute: Bool = false, toggleSolo: Bool = false) {
        guard let idx = channels.firstIndex(where: { $0.role == role }) else { return }
        if let v = volume { channels[idx].volume = max(0, min(1.2, v)) }
        if let p = pan { channels[idx].pan = max(-1, min(1, p)) }
        if toggleMute { channels[idx].isMuted.toggle() }
        if toggleSolo { channels[idx].isSolo.toggle() }
        applyLiveMixLevels()
    }

    func selectTake(role: StudioTrackRole, index: Int) {
        guard let idx = channels.firstIndex(where: { $0.role == role }) else { return }
        channels[idx].activeTakeIndex = max(0, min(max(0, channels[idx].takes.count - 1), index))
    }

    private func applyLiveMixLevels() {
        let anySolo = channels.contains(where: { $0.isSolo })
        for ch in channels {
            guard let node = players[ch.role] else { continue }
            let muted = ch.isMuted || (anySolo && !ch.isSolo)
            node.volume = muted ? 0.0 : ch.volume
            node.pan = ch.pan
        }
    }

    func playAll(from startSec: TimeInterval = 0) {
        stopAll()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
        try? session.setActive(true)

        var maxDur: TimeInterval = 0
        for ch in channels {
            guard let take = ch.activeTake,
                  let node = players[ch.role],
                  let file = try? AVAudioFile(forReading: take.fileURL) else { continue }
            let sr = file.processingFormat.sampleRate
            let dur = Double(file.length) / max(1, sr)
            maxDur = max(maxDur, dur)
            engine.disconnectNodeOutput(node)
            engine.connect(node, to: engine.mainMixerNode, format: file.processingFormat)

            let startFrame = AVAudioFramePosition(max(0, startSec) * sr)
            if startFrame < file.length {
                let rem = AVAudioFrameCount(file.length - startFrame)
                node.scheduleSegment(file, startingFrame: startFrame, frameCount: rem, at: nil, completionHandler: nil)
            }
        }

        applyLiveMixLevels()
        do {
            try engine.start()
            for ch in channels where ch.activeTake != nil {
                players[ch.role]?.play()
            }
            totalDuration = max(totalDuration, maxDur)
            currentTime = startSec
            startTimestamp = Date().addingTimeInterval(-startSec)
            isPlaying = true

            playbackTimer?.invalidate()
            let pt = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
                guard let self = self, let st = self.startTimestamp else { return }
                let now = Date().timeIntervalSince(st)
                self.currentTime = now
                if self.isRecording && self.punchEnabled && now >= self.punchOutSec {
                    self.stopRecordingOnly()
                    self.statusMessage = "Punch-Out tamamlandı (\(String(format: "%.1f", self.punchOutSec)) sn) ✓"
                }
                if self.totalDuration > 0 && now >= self.totalDuration {
                    self.stopAll()
                }
            }
            pt.tolerance = 0.03
            playbackTimer = pt
        } catch {
            statusMessage = "Çok kanallı oynatma başlatılamadı: \(error.localizedDescription)"
        }
    }

    func startPunchOrDirectRecording(bpm: Int) {
        let safeBPM = max(60, min(180, bpm))
        let beatSec = 60.0 / Double(safeBPM)
        countdownBeatsLeft = 4
        statusMessage = "4 vuruş geri sayım..."

        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: beatSec, repeats: true) { [weak self] timer in
            guard let self = self else { timer.invalidate(); return }
            if self.countdownBeatsLeft > 1 {
                self.countdownBeatsLeft -= 1
            } else {
                timer.invalidate()
                self.countdownBeatsLeft = 0
                self.beginActualRecording()
            }
        }
    }

    private func beginActualRecording() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
        try? session.setActive(true)

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyoMultitrack", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let roleSlug = selectedRecordRole == .leadVocal ? "lead" : (selectedRecordRole == .doubleVocal ? "double" : "adlib")
        let outURL = dir.appendingPathComponent("\(roleSlug)_take_\(UUID().uuidString.prefix(5)).m4a")
        activeRecordingURL = outURL

        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        do {
            let rec = try AVAudioRecorder(url: outURL, settings: settings)
            rec.prepareToRecord()
            rec.record()
            recorder = rec
            isRecording = true

            let startPoint = punchEnabled ? max(0, punchInSec) : 0
            playAll(from: startPoint)
            statusMessage = punchEnabled
                ? "Punch-In Kayıt Aktif (\(String(format: "%.1f", punchInSec))–\(String(format: "%.1f", punchOutSec)) sn)"
                : "\(selectedRecordRole.rawValue) kaydediliyor..."
        } catch {
            statusMessage = "Mikrofon kaydı başlatılamadı: \(error.localizedDescription)"
        }
    }

    func stopRecordingOnly() {
        guard isRecording else { return }
        let dur = recorder?.currentTime ?? 0
        recorder?.stop()
        recorder = nil
        isRecording = false

        if let url = activeRecordingURL,
           let idx = channels.firstIndex(where: { $0.role == selectedRecordRole }) {
            let takeNum = channels[idx].takes.count + 1
            let newTake = StudioTrackTake(
                id: UUID(),
                label: "Take \(takeNum)",
                filePath: url.path,
                recordedAt: Date(),
                duration: max(0.5, dur)
            )
            channels[idx].takes.append(newTake)
            channels[idx].activeTakeIndex = channels[idx].takes.count - 1
            statusMessage = "\(selectedRecordRole.rawValue) • Take \(takeNum) kaydedildi ✓"
        }
        activeRecordingURL = nil
    }

    func stopAll() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        countdownBeatsLeft = 0
        if isRecording { stopRecordingOnly() }
        playbackTimer?.invalidate()
        playbackTimer = nil
        for node in players.values { node.stop() }
        if engine.isRunning { engine.stop() }
        isPlaying = false
    }

    /// 4 kanalı tek stereo .m4a miksine dönüştür (Bounce Mixdown)
    func bounceMixdown(completion: @escaping (Result<URL, Error>) -> Void) {
        let snapshotChannels = self.channels
        let anySolo = snapshotChannels.contains(where: { $0.isSolo })

        DispatchQueue.global(qos: .userInitiated).async {
            let comp = AVMutableComposition()
            var audioParams: [AVMutableAudioMixInputParameters] = []
            var addedCount = 0

            for ch in snapshotChannels {
                let muted = ch.isMuted || (anySolo && !ch.isSolo)
                guard !muted, let take = ch.activeTake else { continue }
                let asset = AVURLAsset(url: take.fileURL)
                guard let srcTrack = asset.tracks(withMediaType: .audio).first,
                      let compTrack = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { continue }
                do {
                    try compTrack.insertTimeRange(CMTimeRange(start: .zero, duration: asset.duration), of: srcTrack, at: .zero)
                    let param = AVMutableAudioMixInputParameters(track: compTrack)
                    param.setVolume(min(1.0, ch.volume), at: .zero)
                    audioParams.append(param)
                    addedCount += 1
                } catch {
                    continue
                }
            }

            guard addedCount > 0 else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "ProStudyoMultitrack", code: 400, userInfo: [NSLocalizedDescriptionKey: "Miks için en az 1 aktif kanal gerekli."])))
                }
                return
            }

            let outURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("ProStudyo_Multitrack_Mix_\(UUID().uuidString.prefix(5)).m4a")
            try? FileManager.default.removeItem(at: outURL)

            guard let exporter = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetAppleM4A) else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "ProStudyoMultitrack", code: 500, userInfo: [NSLocalizedDescriptionKey: "Export oturumu açılamadı."])))
                }
                return
            }

            let mix = AVMutableAudioMix()
            mix.inputParameters = audioParams
            exporter.audioMix = mix
            exporter.outputURL = outURL
            exporter.outputFileType = .m4a
            exporter.exportAsynchronously {
                DispatchQueue.main.async {
                    if exporter.status == .completed {
                        completion(.success(outURL))
                    } else {
                        completion(.failure(exporter.error ?? NSError(domain: "ProStudyoMultitrack", code: 502, userInfo: [NSLocalizedDescriptionKey: "Bounce tamamlanamadı."])))
                    }
                }
            }
        }
    }
}

struct StudioMultitrackRecorderView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @ObservedObject private var mt = StudioMultitrackEngine.shared
    let targetBPM: Int

    @State private var exportedItem: ExportURLItem? = nil
    @State private var isBouncing: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Üst Kontrol Barı
            HStack(spacing: 8) {
                Button {
                    if let cur = audioEngine.currentSong {
                        mt.loadBeat(from: cur)
                    }
                } label: {
                    Label("Çalanı Beat Yap", systemImage: "arrow.down.circle.fill")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.cyan.opacity(0.22), in: Capsule())
                        .foregroundColor(.cyan)
                }

                Spacer()

                Button {
                    if mt.isPlaying { mt.stopAll() } else { mt.playAll() }
                } label: {
                    Image(systemName: mt.isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .frame(width: 36, height: 32)
                        .background(design.elevated, in: RoundedRectangle(cornerRadius: 10))
                        .foregroundColor(design.textPrimary)
                }

                Button {
                    if mt.isRecording {
                        mt.stopRecordingOnly()
                    } else {
                        mt.startPunchOrDirectRecording(bpm: targetBPM)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(mt.isRecording ? Color.white : Color.red)
                            .frame(width: 8, height: 8)
                        Text(mt.countdownBeatsLeft > 0 ? "\(mt.countdownBeatsLeft)..." : (mt.isRecording ? "Durdur" : "Kaydet"))
                            .font(.caption.weight(.heavy))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(mt.isRecording ? Color.red : Color.red.opacity(0.24), in: Capsule())
                    .foregroundColor(.white)
                }
            }

            // Punch-In / Punch-Out + Scale-Lock
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Toggle("Otomatik Punch-In / Out", isOn: $mt.punchEnabled)
                        .font(.caption.weight(.bold))
                        .tint(AppColors.studioAccent)
                }
                if mt.punchEnabled {
                    HStack(spacing: 10) {
                        Stepper("Giriş: \(Int(mt.punchInSec))s", value: $mt.punchInSec, in: 0...max(10, mt.punchOutSec - 1), step: 1)
                            .font(.caption2)
                        Stepper("Çıkış: \(Int(mt.punchOutSec))s", value: $mt.punchOutSec, in: (mt.punchInSec + 2)...300, step: 1)
                            .font(.caption2)
                    }
                }

                HStack {
                    Toggle("Scale-Lock", isOn: $mt.scaleLockEnabled)
                        .font(.caption.weight(.bold))
                        .tint(.cyan)
                    Spacer()
                    Picker("Ton", selection: $mt.scaleLockKey) {
                        ForEach(StudioMultitrackEngine.availableScales, id: \.self) { s in
                            Text(s).tag(s)
                        }
                    }
                    .pickerStyle(.menu)
                    .font(.caption.weight(.bold))
                }
            }
            .padding(10)
            .background(design.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(design.border, lineWidth: 1))

            // 4 Kanal Mikser & Vocal Comping Take Seçici
            ForEach(mt.channels) { ch in
                let isRecTarget = (ch.role == mt.selectedRecordRole)
                let accent = Color(hex: ch.role.accentHex)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: ch.role.icon)
                            .foregroundColor(accent)
                        Text(ch.role.rawValue)
                            .font(.caption.weight(.bold))
                            .foregroundColor(design.textPrimary)
                        Spacer()
                        if ch.role != .beat {
                            Button(isRecTarget ? "REC AKTİF" : "REC") {
                                mt.selectedRecordRole = ch.role
                            }
                            .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(isRecTarget ? Color.red : design.elevated, in: Capsule())
                            .foregroundColor(isRecTarget ? .white : design.textPrimary)
                        }
                        Button("M") { mt.updateChannelMix(role: ch.role, toggleMute: true) }
                            .font(.system(size: 10, weight: .heavy))
                            .frame(width: 24, height: 24)
                            .background(ch.isMuted ? Color.red : design.elevated, in: RoundedRectangle(cornerRadius: 6))
                            .foregroundColor(ch.isMuted ? .white : design.textPrimary)
                        Button("S") { mt.updateChannelMix(role: ch.role, toggleSolo: true) }
                            .font(.system(size: 10, weight: .heavy))
                            .frame(width: 24, height: 24)
                            .background(ch.isSolo ? AppColors.studioAccent : design.elevated, in: RoundedRectangle(cornerRadius: 6))
                            .foregroundColor(ch.isSolo ? .black : design.textPrimary)
                    }

                    HStack(spacing: 8) {
                        Text("Ses")
                            .font(.caption2)
                            .foregroundColor(design.textSecondary)
                        Slider(
                            value: Binding(
                                get: { Double(ch.volume) },
                                set: { mt.updateChannelMix(role: ch.role, volume: Float($0)) }
                            ),
                            in: 0...1.2
                        )
                        .tint(accent)

                        Text("Pan \(ch.pan < -0.05 ? "L" : (ch.pan > 0.05 ? "R" : "C"))")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(design.textSecondary)
                            .frame(width: 38)
                        Slider(
                            value: Binding(
                                get: { Double(ch.pan) },
                                set: { mt.updateChannelMix(role: ch.role, pan: Float($0)) }
                            ),
                            in: -1...1
                        )
                        .frame(width: 72)
                        .tint(.white)
                    }

                    // Vocal Comping Take Seçici
                    if !ch.takes.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(Array(ch.takes.enumerated()), id: \.element.id) { idx, take in
                                    let active = idx == ch.activeTakeIndex
                                    Button {
                                        mt.selectTake(role: ch.role, index: idx)
                                    } label: {
                                        Text("\(take.label) (\(Int(take.duration))s)")
                                            .font(.system(size: 10, weight: .bold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(active ? accent : design.elevated, in: Capsule())
                                            .foregroundColor(active ? .black : design.textPrimary)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(10)
                .background(design.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(design.border, lineWidth: 1))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isRecTarget ? Color.red.opacity(0.45) : accent.opacity(0.22), lineWidth: 1)
                )
            }

            // Bounce Mixdown
            Button {
                isBouncing = true
                mt.bounceMixdown { result in
                    isBouncing = false
                    switch result {
                    case .success(let url):
                        mt.statusMessage = "4 Kanallı Miks (Bounce) hazır ✓"
                        exportedItem = ExportURLItem(url: url)
                    case .failure(let err):
                        mt.statusMessage = err.localizedDescription
                    }
                }
            } label: {
                HStack {
                    if isBouncing { ProgressView().tint(.black) }
                    Image(systemName: "waveform.badge.plus")
                    Text("4 Kanalı Tek Miks Olarak Birleştir (.m4a)")
                        .font(.subheadline.weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(AppColors.studioAccent, in: RoundedRectangle(cornerRadius: 12))
                .foregroundColor(.black)
            }
            .disabled(isBouncing)

            if !mt.statusMessage.isEmpty {
                Text(mt.statusMessage)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.cyan)
            }
        }
        .sheet(item: $exportedItem) { item in
            ShareSheet(items: [item.url])
        }
    }
}
