import SwiftUI
import AVFoundation

// MARK: - Canlı 2-Deck DJ Modu (Deck A/B, Crossfader, BPM Sync, 3-Bant Kill EQ, 4 Hot Cue, Echo Out & Filter)

final class DJDeckChannel: ObservableObject {
    let label: String
    let playerNode = AVAudioPlayerNode()
    let timePitch = AVAudioUnitTimePitch()
    let eq3Band = AVAudioUnitEQ(numberOfBands: 3)
    let filterEQ = AVAudioUnitEQ(numberOfBands: 1)
    let echoDelay = AVAudioUnitDelay()

    @Published var song: Song? = nil
    @Published var isPlaying: Bool = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var baseBPM: Double = 92.0
    @Published var rate: Float = 1.0

    @Published var killLow: Bool = false
    @Published var killMid: Bool = false
    @Published var killHigh: Bool = false
    @Published var filterValue: Float = 0.0   // -1 (LPF) ... 0 (Off) ... +1 (HPF)
    @Published var echoOutEnabled: Bool = false
    @Published var hotCues: [TimeInterval?] = [nil, nil, nil, nil]

    private var audioFile: AVAudioFile? = nil
    private var scopedURL: URL? = nil
    private var seekOffsetFrames: AVAudioFramePosition = 0
    private var sampleRate: Double = 44100.0

    init(label: String) {
        self.label = label
        configureEQDefaults()
    }

    private func configureEQDefaults() {
        let freqs: [Float] = [120, 1000, 6500]
        let types: [AVAudioUnitEQFilterType] = [.lowShelf, .parametric, .highShelf]
        for i in 0..<3 {
            eq3Band.bands[i].filterType = types[i]
            eq3Band.bands[i].frequency = freqs[i]
            eq3Band.bands[i].bandwidth = 1.1
            eq3Band.bands[i].gain = 0
            eq3Band.bands[i].bypass = false
        }
        filterEQ.bands[0].filterType = .lowPass
        filterEQ.bands[0].frequency = 20000
        filterEQ.bands[0].bypass = true

        echoDelay.delayTime = 0.32
        echoDelay.feedback = 48
        echoDelay.wetDryMix = 0
    }

    func attach(to engine: AVAudioEngine) {
        engine.attach(playerNode)
        engine.attach(timePitch)
        engine.attach(eq3Band)
        engine.attach(filterEQ)
        engine.attach(echoDelay)
    }

    func connect(in engine: AVAudioEngine, format: AVAudioFormat?) {
        engine.disconnectNodeOutput(playerNode)
        engine.disconnectNodeOutput(timePitch)
        engine.disconnectNodeOutput(eq3Band)
        engine.disconnectNodeOutput(filterEQ)
        engine.disconnectNodeOutput(echoDelay)

        engine.connect(playerNode, to: timePitch, format: format)
        engine.connect(timePitch, to: eq3Band, format: format)
        engine.connect(eq3Band, to: filterEQ, format: format)
        engine.connect(filterEQ, to: echoDelay, format: format)
        engine.connect(echoDelay, to: engine.mainMixerNode, format: format)
    }

    func load(song: Song, bpm: Int?, in engine: AVAudioEngine) {
        stop()
        if let prev = scopedURL {
            prev.stopAccessingSecurityScopedResource()
            scopedURL = nil
        }
        let url = song.fileURL
        if song.isExternalInPlace && url.startAccessingSecurityScopedResource() {
            scopedURL = url
        }
        guard let file = try? AVAudioFile(forReading: url) else { return }
        self.audioFile = file
        self.sampleRate = file.processingFormat.sampleRate
        self.duration = Double(file.length) / max(1.0, sampleRate)
        self.currentTime = 0
        self.seekOffsetFrames = 0
        self.song = song
        self.baseBPM = Double(bpm ?? 92)
        self.rate = 1.0
        self.timePitch.rate = 1.0
        self.hotCues = [nil, nil, nil, nil]

        connect(in: engine, format: file.processingFormat)
    }

    func togglePlay(in engine: AVAudioEngine) {
        if isPlaying {
            playerNode.pause()
            isPlaying = false
        } else {
            play(from: currentTime, in: engine)
        }
    }

    func play(from seconds: TimeInterval, in engine: AVAudioEngine) {
        guard let file = audioFile else { return }
        if !engine.isRunning {
            try? engine.start()
        }
        let clamped = max(0, min(duration - 0.1, seconds))
        let startFrame = AVAudioFramePosition(clamped * sampleRate)
        let remaining = AVAudioFrameCount(max(0, file.length - startFrame))
        guard remaining > 0 else { return }

        playerNode.stop()
        seekOffsetFrames = startFrame
        currentTime = clamped
        playerNode.scheduleSegment(file, startingFrame: startFrame, frameCount: remaining, at: nil, completionHandler: nil)
        playerNode.play()
        isPlaying = true
    }

    func stop() {
        playerNode.stop()
        isPlaying = false
    }

    func updatePlaybackClock() {
        guard isPlaying, let nodeTime = playerNode.lastRenderTime, let playerTime = playerNode.playerTime(forNodeTime: nodeTime) else { return }
        let frames = seekOffsetFrames + playerTime.sampleTime
        let sec = Double(frames) / max(1.0, sampleRate)
        if sec >= duration && duration > 0 {
            isPlaying = false
            currentTime = duration
        } else {
            currentTime = max(0, sec)
        }
    }

    func setRate(_ newRate: Float) {
        rate = max(0.75, min(1.25, newRate))
        timePitch.rate = rate
    }

    var effectiveBPM: Double {
        baseBPM * Double(rate)
    }

    func applyKillEQ() {
        eq3Band.bands[0].gain = killLow ? -24 : 0
        eq3Band.bands[1].gain = killMid ? -24 : 0
        eq3Band.bands[2].gain = killHigh ? -24 : 0
    }

    func applyFilter(_ val: Float) {
        filterValue = val
        if abs(val) < 0.06 {
            filterEQ.bands[0].bypass = true
        } else if val < 0 {
            // Low-pass sweep: 18000 Hz -> 280 Hz
            filterEQ.bands[0].bypass = false
            filterEQ.bands[0].filterType = .lowPass
            let t = 1.0 - abs(val)
            filterEQ.bands[0].frequency = 280 + pow(t, 2.2) * 16000
        } else {
            // High-pass sweep: 60 Hz -> 4200 Hz
            filterEQ.bands[0].bypass = false
            filterEQ.bands[0].filterType = .highPass
            filterEQ.bands[0].frequency = 60 + pow(val, 2.0) * 4200
        }
    }

    func toggleEchoOut() {
        echoOutEnabled.toggle()
        echoDelay.wetDryMix = echoOutEnabled ? 58 : 0
    }

    func triggerHotCue(index: Int, in engine: AVAudioEngine) {
        guard index >= 0 && index < hotCues.count else { return }
        if let saved = hotCues[index] {
            play(from: saved, in: engine)
        } else {
            hotCues[index] = currentTime
        }
    }

    func clearHotCue(index: Int) {
        guard index >= 0 && index < hotCues.count else { return }
        hotCues[index] = nil
    }

    func releaseResources() {
        stop()
        if let prev = scopedURL {
            prev.stopAccessingSecurityScopedResource()
            scopedURL = nil
        }
    }
}

final class DJDeckEngine: ObservableObject {
    static let shared = DJDeckEngine()

    private let engine = AVAudioEngine()
    let deckA = DJDeckChannel(label: "DECK A")
    let deckB = DJDeckChannel(label: "DECK B")

    @Published var crossfader: Float = 0.0   // -1.0 (Full A) ... 0.0 (Center) ... +1.0 (Full B)
    private var clockTimer: Timer? = nil

    private init() {
        deckA.attach(to: engine)
        deckB.attach(to: engine)
        applyCrossfader(0.0)
    }

    func startClock() {
        clockTimer?.invalidate()
        let t = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
            self?.deckA.updatePlaybackClock()
            self?.deckB.updatePlaybackClock()
        }
        t.tolerance = 0.04
        clockTimer = t
    }

    func stopAll() {
        clockTimer?.invalidate()
        clockTimer = nil
        deckA.releaseResources()
        deckB.releaseResources()
        if engine.isRunning { engine.stop() }
    }

    func loadDeckA(song: Song, bpm: Int?) {
        deckA.load(song: song, bpm: bpm, in: engine)
        applyCrossfader(crossfader)
    }

    func loadDeckB(song: Song, bpm: Int?) {
        deckB.load(song: song, bpm: bpm, in: engine)
        applyCrossfader(crossfader)
    }

    func togglePlayA() { deckA.togglePlay(in: engine) }
    func togglePlayB() { deckB.togglePlay(in: engine) }

    func seekA(to sec: TimeInterval) { deckA.play(from: sec, in: engine) }
    func seekB(to sec: TimeInterval) { deckB.play(from: sec, in: engine) }

    func triggerCueA(_ idx: Int) { deckA.triggerHotCue(index: idx, in: engine) }
    func triggerCueB(_ idx: Int) { deckB.triggerHotCue(index: idx, in: engine) }

    func syncBtoA() {
        let targetBPM = deckA.effectiveBPM
        guard deckB.baseBPM > 20 else { return }
        let ratio = Float(targetBPM / deckB.baseBPM)
        deckB.setRate(ratio)
    }

    func syncAtoB() {
        let targetBPM = deckB.effectiveBPM
        guard deckA.baseBPM > 20 else { return }
        let ratio = Float(targetBPM / deckA.baseBPM)
        deckA.setRate(ratio)
    }

    func applyCrossfader(_ value: Float) {
        let clamped = max(-1.0, min(1.0, value))
        crossfader = clamped
        // Equal-power crossfade curve
        let norm = (clamped + 1.0) * 0.5 // 0...1
        deckA.playerNode.volume = cos(norm * .pi * 0.5)
        deckB.playerNode.volume = sin(norm * .pi * 0.5)
    }
}

struct DJMixerSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @ObservedObject private var dj = DJDeckEngine.shared
    @ObservedObject private var deckA = DJDeckEngine.shared.deckA
    @ObservedObject private var deckB = DJDeckEngine.shared.deckB
    @Environment(\.dismiss) private var dismiss

    @State private var pickingForDeck: String? = nil

    private let cueColors: [Color] = [.red, .cyan, .orange, .green]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    deckCard(channel: deckA, accent: .cyan, isDeckA: true)
                    deckCard(channel: deckB, accent: AppColors.studioAccent, isDeckA: false)

                    // Ana Crossfader Bölümü
                    VStack(spacing: 10) {
                        HStack {
                            Text("DECK A")
                                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                .foregroundColor(.cyan)
                            Spacer()
                            Text("CROSSFADER")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.65))
                            Spacer()
                            Text("DECK B")
                                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                .foregroundColor(AppColors.studioAccent)
                        }

                        Slider(
                            value: Binding(
                                get: { Double(dj.crossfader) },
                                set: { dj.applyCrossfader(Float($0)) }
                            ),
                            in: -1...1
                        )
                        .tint(.white)

                        HStack(spacing: 12) {
                            Button("Tam A") { dj.applyCrossfader(-1) }
                            Spacer()
                            Button("Orta (50/50)") { dj.applyCrossfader(0) }
                            Spacer()
                            Button("Tam B") { dj.applyCrossfader(1) }
                        }
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white.opacity(0.8))
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
                }
                .padding(14)
            }
            .background(Color(red: 0.05, green: 0.05, blue: 0.08).ignoresSafeArea())
            .navigationTitle("Canlı 2-Deck DJ Modu")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    FeatureInfoButton(
                        title: "Canlı 2-Deck DJ Modu",
                        detail: "Deck A ve Deck B'ye iki farklı şarkı yükleyip Crossfader ile kesintisiz geçiş yapabilir, BPM eşitleme ve canlı filtre uygulayabilirsin."
                    )
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") {
                        dj.stopAll()
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear {
                ScreenAwakeManager.shared.acquire(reason: "dj_mixer")
                if audioEngine.isPlaying {
                    audioEngine.togglePlayPause()
                }
                dj.startClock()
                if deckA.song == nil, let cur = audioEngine.currentSong ?? audioEngine.songs.first {
                    let bpm = studioManager.notes.first(where: { $0.linkedSongFileName == cur.fileName })?.bpm
                    dj.loadDeckA(song: cur, bpm: bpm)
                }
            }
            .onDisappear {
                ScreenAwakeManager.shared.release(reason: "dj_mixer")
                dj.stopAll()
            }
            .sheet(isPresented: Binding(
                get: { pickingForDeck != nil },
                set: { if !$0 { pickingForDeck = nil } }
            )) {
                NavigationStack {
                    List(audioEngine.songs) { song in
                        Button {
                            let bpm = studioManager.notes.first(where: { $0.linkedSongFileName == song.fileName })?.bpm
                            if pickingForDeck == "A" {
                                dj.loadDeckA(song: song, bpm: bpm)
                            } else {
                                dj.loadDeckB(song: song, bpm: bpm)
                            }
                            pickingForDeck = nil
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(song.title).fontWeight(.semibold)
                                Text(song.artist).font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                    .navigationTitle(pickingForDeck == "A" ? "Deck A Parça Seç" : "Deck B Parça Seç")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("İptal") { pickingForDeck = nil }
                        }
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func deckCard(channel: DJDeckChannel, accent: Color, isDeckA: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(channel.label)
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundColor(.black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(accent, in: Capsule())

                Text(channel.song?.title ?? "Parça Yüklenmedi")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Spacer()

                Button("Yükle") {
                    pickingForDeck = isDeckA ? "A" : "B"
                }
                .font(.caption.weight(.bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(accent.opacity(0.22), in: Capsule())
                .foregroundColor(accent)
            }

            // Oynatma + Tempo & Sync
            HStack(spacing: 10) {
                Button {
                    if isDeckA { dj.togglePlayA() } else { dj.togglePlayB() }
                } label: {
                    Image(systemName: channel.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .bold))
                        .frame(width: 44, height: 38)
                        .background(accent, in: RoundedRectangle(cornerRadius: 10))
                        .foregroundColor(.black)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Slider(
                        value: Binding(
                            get: { channel.currentTime },
                            set: { newVal in
                                if isDeckA { dj.seekA(to: newVal) } else { dj.seekB(to: newVal) }
                            }
                        ),
                        in: 0...max(1, channel.duration)
                    )
                    .tint(accent)
                    HStack {
                        Text(formatTime(channel.currentTime))
                        Spacer()
                        Text(String(format: "%.1f BPM", channel.effectiveBPM))
                            .foregroundColor(accent)
                        Spacer()
                        Text(formatTime(channel.duration))
                    }
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.65))
                }

                Button("SYNC") {
                    if isDeckA { dj.syncAtoB() } else { dj.syncBtoA() }
                }
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                .foregroundColor(.white)
            }

            // 4 Renkli Hot Cue Pedi (Dokun: Ata/Zıpla, Uzun Bas: Sil)
            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { idx in
                    let hasCue = channel.hotCues[idx] != nil
                    Button {
                        if isDeckA { dj.triggerCueA(idx) } else { dj.triggerCueB(idx) }
                    } label: {
                        VStack(spacing: 2) {
                            Text("CUE \(idx + 1)")
                                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            Text(hasCue ? formatTime(channel.hotCues[idx] ?? 0) : "ATA")
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(hasCue ? cueColors[idx].opacity(0.85) : cueColors[idx].opacity(0.18), in: RoundedRectangle(cornerRadius: 9))
                        .foregroundColor(hasCue ? .black : cueColors[idx])
                    }
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                            channel.clearHotCue(index: idx)
                        }
                    )
                }
            }

            // 3-Bant Kill EQ + Echo Out
            HStack(spacing: 8) {
                killButton("KILL BAS", active: channel.killLow) {
                    channel.killLow.toggle()
                    channel.applyKillEQ()
                }
                killButton("KILL MID", active: channel.killMid) {
                    channel.killMid.toggle()
                    channel.applyKillEQ()
                }
                killButton("KILL TİZ", active: channel.killHigh) {
                    channel.killHigh.toggle()
                    channel.applyKillEQ()
                }
                killButton("ECHO OUT", active: channel.echoOutEnabled, activeColor: .purple) {
                    channel.toggleEchoOut()
                }
            }

            // Filter Sweep (LPF <-> HPF)
            HStack(spacing: 8) {
                Text("LPF")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.55))
                Slider(
                    value: Binding(
                        get: { Double(channel.filterValue) },
                        set: { channel.applyFilter(Float($0)) }
                    ),
                    in: -1...1
                )
                .tint(accent)
                Text("HPF")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.55))
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(accent.opacity(0.32), lineWidth: 1)
        )
    }

    private func killButton(_ title: String, active: Bool, activeColor: Color = .red, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(active ? activeColor : Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 8))
                .foregroundColor(active ? .white : .white.opacity(0.75))
        }
    }

    private func formatTime(_ sec: TimeInterval) -> String {
        let s = max(0, Int(sec))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
