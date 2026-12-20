import Foundation
import AVFoundation
import MediaPlayer

struct Song5s: Equatable {
    let url: URL
    let fileName: String
    let title: String
    let artist: String
    let duration: TimeInterval
}

final class AudioEngine5s {
    static let shared = AudioEngine5s()
    static let stateChanged = Notification.Name("ProStudyo5sAudioStateChanged")

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let eq = AVAudioUnitEQ(numberOfBands: 10)
    private let eqFreqs: [Float] = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]

    private(set) var songs: [Song5s] = []
    private(set) var currentSong: Song5s?
    private(set) var isPlaying: Bool = false
    private(set) var eqEnabled: Bool = false
    private(set) var eqGains: [Float] = Array(repeating: 0, count: 10)
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var vuLeftDB: Float = -20.0
    private(set) var vuRightDB: Float = -20.0
    private(set) var sleepTimerRemaining: TimeInterval?

    private var audioFile: AVAudioFile?
    private var seekFrameOffset: AVAudioFramePosition = 0
    private var isTapInstalled = false
    private var smoothedL: Float = -20.0
    private var smoothedR: Float = -20.0
    private var lastDispatch: CFTimeInterval = 0
    private var sleepTimer: Timer?

    private init() {
        setupSession()
        setupGraph()
        refreshLibrary()
    }

    private func setupSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.allowBluetoothA2DP])
        try? session.setActive(true)
    }

    private func setupGraph() {
        engine.attach(player)
        engine.attach(eq)
        for i in 0..<10 {
            let b = eq.bands[i]
            b.filterType = .parametric
            b.frequency = eqFreqs[i]
            b.bandwidth = 1.0
            b.gain = 0
            b.bypass = true
        }
        engine.connect(player, to: eq, format: nil)
        engine.connect(eq, to: engine.mainMixerNode, format: nil)
        engine.mainMixerNode.outputVolume = 1.0
    }

    func refreshLibrary() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let exts = Set(["mp3", "m4a", "wav", "flac", "aac", "aiff"])
        let urls = (try? FileManager.default.contentsOfDirectory(at: docs, includingPropertiesForKeys: nil)) ?? []
        songs = urls.filter { exts.contains($0.pathExtension.lowercased()) }.sorted { $0.lastPathComponent < $1.lastPathComponent }.map { url in
            let asset = AVURLAsset(url: url)
            let dur = CMTimeGetSeconds(asset.duration)
            let name = url.deletingPathExtension().lastPathComponent
            return Song5s(url: url, fileName: url.lastPathComponent, title: name, artist: "ProStüdyo", duration: dur.isFinite ? dur : 0)
        }
        NotificationCenter.default.post(name: AudioEngine5s.stateChanged, object: nil)
    }

    func importFile(url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dest = docs.appendingPathComponent(url.lastPathComponent)
        if !FileManager.default.fileExists(atPath: dest.path) {
            try? FileManager.default.copyItem(at: url, to: dest)
        }
        refreshLibrary()
    }

    func playSong(_ song: Song5s) {
        do {
            let file = try AVAudioFile(forReading: song.url)
            audioFile = file
            currentSong = song
            duration = Double(file.length) / max(1, file.processingFormat.sampleRate)
            seekFrameOffset = 0
            player.stop()
            if !engine.isRunning { try engine.start() }
            player.scheduleFile(file, at: nil, completionHandler: nil)
            player.play()
            isPlaying = true
            NotificationCenter.default.post(name: AudioEngine5s.stateChanged, object: nil)
        } catch {
            isPlaying = false
        }
    }

    func togglePlayPause() {
        if isPlaying {
            player.pause()
            isPlaying = false
        } else if let _ = audioFile {
            if !engine.isRunning { try? engine.start() }
            player.play()
            isPlaying = true
        } else if let first = songs.first {
            playSong(first)
        }
        NotificationCenter.default.post(name: AudioEngine5s.stateChanged, object: nil)
    }

    func nextTrack() {
        guard !songs.isEmpty else { return }
        if let cur = currentSong, let idx = songs.firstIndex(of: cur) {
            playSong(songs[(idx + 1) % songs.count])
        } else if let first = songs.first {
            playSong(first)
        }
    }

    func previousTrack() {
        guard !songs.isEmpty else { return }
        if let cur = currentSong, let idx = songs.firstIndex(of: cur) {
            playSong(songs[(idx - 1 + songs.count) % songs.count])
        }
    }

    func updatePlaybackClock() {
        guard isPlaying, let file = audioFile,
              let nodeTime = player.lastRenderTime,
              let playerTime = player.playerTime(forNodeTime: nodeTime) else { return }
        let frames = seekFrameOffset + playerTime.sampleTime
        currentTime = min(duration, max(0, Double(frames) / max(1, file.processingFormat.sampleRate)))
    }

    func setEQEnabled(_ enabled: Bool) {
        eqEnabled = enabled
        for i in 0..<10 {
            eq.bands[i].bypass = !enabled
            eq.bands[i].gain = enabled ? eqGains[i] : 0
        }
    }

    func setEQGain(index: Int, gain: Float) {
        guard index >= 0 && index < 10 else { return }
        eqGains[index] = max(-12, min(12, gain))
        if eqEnabled { eq.bands[index].gain = eqGains[index] }
    }

    func resetToPureStudioAudio() {
        setEQEnabled(false)
        NotificationCenter.default.post(name: AudioEngine5s.stateChanged, object: nil)
    }

    func startSleepTimer(minutes: Int) {
        cancelSleepTimer()
        sleepTimerRemaining = TimeInterval(minutes * 60)
        sleepTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, let rem = self.sleepTimerRemaining else { return }
            if rem <= 1 {
                self.cancelSleepTimer()
                if self.isPlaying { self.togglePlayPause() }
            } else {
                self.sleepTimerRemaining = rem - 1
            }
        }
    }

    func cancelSleepTimer() {
        sleepTimer?.invalidate()
        sleepTimer = nil
        sleepTimerRemaining = nil
    }

    func setVUMonitoring(_ active: Bool) {
        if active {
            guard !isTapInstalled else { return }
            let mixer = engine.mainMixerNode
            let format = mixer.outputFormat(forBus: 0)
            guard format.channelCount > 0, format.sampleRate > 0 else { return }
            isTapInstalled = true
            mixer.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                guard let self = self, self.isPlaying, let data = buffer.floatChannelData else { return }
                let now = CACurrentMediaTime()
                guard now - self.lastDispatch >= 0.04 else { return }
                self.lastDispatch = now
                let ch0 = data[0]
                let ch1 = buffer.format.channelCount > 1 ? data[1] : ch0
                let n = Int(buffer.frameLength)
                guard n >= 64 else { return }
                var sumL: Float = 0, sumR: Float = 0
                for k in 0..<n {
                    sumL += ch0[k] * ch0[k]
                    sumR += ch1[k] * ch1[k]
                }
                let dbL = min(3.0, max(-20.0, 20.0 * log10(max(sqrt(sumL / Float(n)), 0.00001)) + 14.0))
                let dbR = min(3.0, max(-20.0, 20.0 * log10(max(sqrt(sumR / Float(n)), 0.00001)) + 14.0))
                let aL: Float = dbL > self.smoothedL ? 0.45 : 0.22
                let aR: Float = dbR > self.smoothedR ? 0.45 : 0.22
                self.smoothedL += (dbL - self.smoothedL) * aL
                self.smoothedR += (dbR - self.smoothedR) * aR
                DispatchQueue.main.async {
                    self.vuLeftDB = self.smoothedL
                    self.vuRightDB = self.smoothedR
                }
            }
        } else if isTapInstalled {
            engine.mainMixerNode.removeTap(onBus: 0)
            isTapInstalled = false
            smoothedL = -20; smoothedR = -20
            vuLeftDB = -20; vuRightDB = -20
        }
    }

    static func formatTime(_ sec: TimeInterval) -> String {
        let s = max(0, Int(sec))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}
