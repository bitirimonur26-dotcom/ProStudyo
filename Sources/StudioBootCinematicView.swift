import Foundation
import SwiftUI
import UIKit
import AVFoundation

// MARK: - ProStüdyo v5.6 Açılış Sinematiği — Seçenek 3: Stüdyo Konsol Işıkları (VU Boot)

/// Tek seferlik, saf SwiftUI vektör/CoreAnimation tabanlı açılış sinematiği.
/// Video dosyası veya sonsuz döngü kullanmaz; 1.85 sn sonunda bellekten tamamen kaldırılır (0 MB RAM, %0 CPU).

// MARK: - ProStüdyo v5.6 Özel Açılış Sesi — 3A + 3D Kırmızı-Siyah Stadyum Füzyonu

/// 48 kHz 16-bit PCM sentezleyici ile üretilen tek seferlik açılış sesi (Projektör + Çift Bando Davulu + 68→36 Hz Yankılı Sub + E-Min9 Karanlık Stadyum Korosu).
/// Sessiz Mod'a saygı duyar (.ambient), arka planda başka müzik çalıyorsa (Spotify vb.) araya girmez ve bitince bellekten tamamen serbest bırakılır.
@MainActor
final class StudioBootSoundEngine {
    static let shared = StudioBootSoundEngine()
    private var player: AVAudioPlayer?
    private var isCancelled: Bool = false
    private init() {}

    func playIfAllowed() {
        let session = AVAudioSession.sharedInstance()
        guard !session.isOtherAudioPlaying, !session.secondaryAudioShouldBeSilencedHint else { return }
        isCancelled = false

        Task.detached(priority: .userInitiated) {
            let wavData = Self.synthesizeFusionWAV()
            await MainActor.run {
                guard !self.isCancelled else { return }
                do {
                    try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
                    let audioPlayer = try AVAudioPlayer(data: wavData)
                    audioPlayer.volume = 0.92
                    audioPlayer.prepareToPlay()
                    self.player = audioPlayer
                    audioPlayer.play()

                    // Ses bitince belleği tamamen temizle (0 MB RAM, %0 CPU)
                    Task { @MainActor [weak audioPlayer] in
                        try? await Task.sleep(nanoseconds: 2_050_000_000)
                        if let audioPlayer, self.player === audioPlayer {
                            self.player?.stop()
                            self.player = nil
                        }
                    }
                } catch {
                    self.player = nil
                }
            }
        }
    }

    func fadeOutAndStop() {
        isCancelled = true
        guard let audioPlayer = player else { return }
        audioPlayer.setVolume(0.0, fadeDuration: 0.22)
        Task { @MainActor [weak audioPlayer] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            if let audioPlayer, self.player === audioPlayer {
                self.player?.stop()
                self.player = nil
            }
        }
    }

    nonisolated private static func synthesizeFusionWAV() -> Data {
        let sampleRate: Double = 48_000.0
        let duration: Double = 1.85
        let numSamples = Int(sampleRate * duration)
        let twoPi = 2.0 * Double.pi

        var samples = [Double](repeating: 0.0, count: numSamples)

        // Deterministik hızlı PRNG (projektör gürültüsü için)
        var rngState: UInt64 = 0x26_E5_C1_5E_50_01
        @inline(__always) func nextNoise() -> Double {
            rngState = rngState &* 6364136223846793005 &+ 1442695040888963407
            let val = Double((rngState >> 33) & 0x7FFFFFFF) / Double(0x7FFFFFFF)
            return val * 2.0 - 1.0
        }

        // 1) Projektör Yanışı (0.00s - 0.52s): 220 Hz -> 2100 Hz bandpass sweep
        var bpLow = 0.0
        var bpBand = 0.0
        let projEnd = Int(0.54 * sampleRate)
        for i in 0..<min(projEnd, numSamples) {
            let t = Double(i) / sampleRate
            let frac = min(1.0, t / 0.40)
            let fc = 220.0 * pow(2100.0 / 220.0, frac)
            let f = min(0.85, 2.0 * sin(Double.pi * fc / sampleRate))
            let q = 0.62
            let x = nextNoise()
            bpLow += f * bpBand
            let bpHigh = x - bpLow - q * bpBand
            bpBand += f * bpHigh

            let env: Double
            if t < 0.32 {
                env = 0.001 + (0.30 - 0.001) * (t / 0.32)
            } else if t < 0.52 {
                let d = (t - 0.32) / 0.20
                env = 0.30 * pow(0.001 / 0.30, d)
            } else {
                env = 0.0
            }
            samples[i] += bpBand * env * 0.95
        }

        // 2) Çift Bando Bas Davulu (BUM-BUM!)
        func addKick(start: Double, f0: Double, f1: Double, gain: Double, dur: Double) {
            let startIdx = Int(start * sampleRate)
            let len = Int(dur * sampleRate)
            var phase = 0.0
            let sweepDur = dur * 0.62
            for j in 0..<len {
                let idx = startIdx + j
                if idx >= numSamples { break }
                let lt = Double(j) / sampleRate
                let freq = lt < sweepDur ? f0 * pow(f1 / f0, lt / sweepDur) : f1
                phase += twoPi * freq / sampleRate
                let env: Double
                if lt < 0.007 {
                    env = 0.001 + (gain - 0.001) * (lt / 0.007)
                } else {
                    env = gain * pow(0.001 / gain, (lt - 0.007) / max(0.001, dur - 0.007))
                }
                samples[idx] += sin(phase) * env
            }
        }
        addKick(start: 0.34, f0: 155.0, f1: 48.0, gain: 0.92, dur: 0.26)
        addKick(start: 0.58, f0: 165.0, f1: 42.0, gain: 1.00, dur: 0.62)

        // 3) 3D Katmanı: Derin Yankılı Stadyum Sub-Bas (0.58s - 1.58s, 68 Hz -> 36 Hz)
        do {
            let start = 0.58
            let dur = 1.00
            let startIdx = Int(start * sampleRate)
            let len = Int(dur * sampleRate)
            var phase = 0.0
            for j in 0..<len {
                let idx = startIdx + j
                if idx >= numSamples { break }
                let lt = Double(j) / sampleRate
                let freq = 68.0 * pow(36.0 / 68.0, min(1.0, lt / 0.98))
                phase += twoPi * freq / sampleRate
                let env = 0.78 * pow(0.001 / 0.78, min(1.0, lt / dur))
                samples[idx] += sin(phase) * env
            }
        }

        // 4) 3A Katmanı: Karanlık Minör Stadyum Koro Dalgası (0.62s - 1.80s, E-Min9)
        let choirFreqs: [Double] = [164.81, 196.00, 246.94, 329.63, 392.00]
        let choirStart = 0.62
        let choirPeak = 0.88
        let choirEnd = 1.80
        let choirStartIdx = Int(choirStart * sampleRate)
        let choirEndIdx = min(numSamples, Int(choirEnd * sampleRate))

        for (voiceIdx, freq) in choirFreqs.enumerated() {
            let isTriangle = voiceIdx >= 3
            let voiceGain = 0.20 / (1.0 + Double(voiceIdx) * 0.14)
            var phase = 0.0
            var lpState = 0.0
            let totalChoirDur = choirEnd - choirStart

            for idx in choirStartIdx..<choirEndIdx {
                let t = Double(idx) / sampleRate
                let lt = t - choirStart
                phase += freq / sampleRate
                if phase >= 1.0 { phase -= 1.0 }

                let raw: Double
                if isTriangle {
                    raw = 4.0 * abs(phase - 0.5) - 1.0
                } else {
                    raw = sin(twoPi * phase)
                }

                // Yumuşak lowpass sweep (920 Hz -> 380 Hz)
                let fc = 920.0 * pow(380.0 / 920.0, min(1.0, lt / totalChoirDur))
                let alpha = min(0.95, (twoPi * fc / sampleRate) / (1.0 + twoPi * fc / sampleRate))
                lpState += alpha * (raw - lpState)

                let env: Double
                if t < choirPeak {
                    env = 0.001 + (voiceGain - 0.001) * ((t - choirStart) / (choirPeak - choirStart))
                } else {
                    env = voiceGain * pow(0.001 / voiceGain, (t - choirPeak) / max(0.001, choirEnd - choirPeak))
                }
                samples[idx] += lpState * env
            }
        }

        // Master headroom + sıcak yumuşak sınırlayıcı (sıfır kırpılma) + 16-bit PCM WAV paketi
        let dataBytes = numSamples * 2
        var wav = Data(capacity: 44 + dataBytes)

        func appendASCII(_ s: String) { wav.append(contentsOf: s.utf8) }
        func appendUInt32LE(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { wav.append(contentsOf: $0) }
        }
        func appendUInt16LE(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { wav.append(contentsOf: $0) }
        }

        appendASCII("RIFF")
        appendUInt32LE(UInt32(36 + dataBytes))
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendUInt32LE(16)
        appendUInt16LE(1) // PCM
        appendUInt16LE(1) // Mono
        appendUInt32LE(UInt32(sampleRate))
        appendUInt32LE(UInt32(sampleRate) * 2)
        appendUInt16LE(2)
        appendUInt16LE(16)
        appendASCII("data")
        appendUInt32LE(UInt32(dataBytes))

        for i in 0..<numSamples {
            let shaped = tanh(samples[i] * 0.58)
            let clamped = max(-0.98, min(0.98, shaped))
            var intSample = Int16(clamped * 32767.0).littleEndian
            withUnsafeBytes(of: &intSample) { wav.append(contentsOf: $0) }
        }

        return wav
    }
}

struct StudioBootCinematicView: View {
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var litSegments: Int = 0
    @State private var archProgress: CGFloat = 0.0
    @State private var earcupsVisible: Bool = false
    @State private var barsScale: [CGFloat] = [0.1, 0.1, 0.1, 0.1, 0.1]
    @State private var titleVisible: Bool = false
    @State private var shimmerOffset: CGFloat = -140
    @State private var glowOpacity: Double = 0.0
    @State private var dismissing: Bool = false

    private let totalSegments = 18
    private let barHeights: [CGFloat] = [10, 22, 15, 26, 12]

    var body: some View {
        ZStack {
            // Derin Stüdyo Konsol Zemin
            Color(red: 0.02, green: 0.028, blue: 0.048)
                .ignoresSafeArea()

            // İnce Konsol Yatay Ölçek Çizgileri
            VStack(spacing: 34) {
                ForEach(0..<22, id: \.self) { _ in
                    Rectangle()
                        .fill(Color.white.opacity(0.028))
                        .frame(height: 1)
                }
            }
            .ignoresSafeArea()

            // Merkez Ortam Işığı (Camgöbeği + Mercan)
            RadialGradient(
                colors: [
                    Color(red: 0.22, green: 0.80, blue: 0.92).opacity(0.22 * glowOpacity),
                    Color(red: 0.96, green: 0.36, blue: 0.45).opacity(0.11 * glowOpacity),
                    Color.clear
                ],
                center: .center,
                startRadius: 12,
                endRadius: 230
            )
            .ignoresSafeArea()

            VStack(spacing: 30) {
                // Çift Stereo VU-Metre LED Yayları + Lazer Kulaklık Amblemi
                ZStack {
                    // Sol & Sağ 18-Segment Stereo VU-Metre
                    ForEach([-1.0, 1.0], id: \.self) { side in
                        ForEach(0..<totalSegments, id: \.self) { i in
                            vuSegment(side: side, index: i)
                        }
                    }

                    // Lazer Çizgili Kulaklık Kemeri
                    Circle()
                        .trim(from: 0.5, to: 0.5 + 0.5 * archProgress)
                        .stroke(
                            LinearGradient(
                                colors: [Color(red: 0.22, green: 0.80, blue: 0.92), .white, Color(red: 0.96, green: 0.36, blue: 0.45)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 3.6, lineCap: .round)
                        )
                        .frame(width: 78, height: 78)
                        .shadow(color: Color(red: 0.22, green: 0.80, blue: 0.92).opacity(0.75), radius: 10)
                        .offset(y: 4)

                    // Mercan Kulaklık Pedleri
                    HStack(spacing: 68) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.96, green: 0.36, blue: 0.45), Color(red: 0.88, green: 0.24, blue: 0.42)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 13, height: 28)
                            .shadow(color: Color(red: 0.96, green: 0.36, blue: 0.45).opacity(0.6), radius: 8)

                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.96, green: 0.36, blue: 0.45), Color(red: 0.88, green: 0.24, blue: 0.42)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 13, height: 28)
                            .shadow(color: Color(red: 0.96, green: 0.36, blue: 0.45).opacity(0.6), radius: 8)
                    }
                    .offset(y: 12)
                    .scaleEffect(earcupsVisible ? 1.0 : 0.65)
                    .opacity(earcupsVisible ? 1.0 : 0.0)

                    // Merkez 5-Bant Canlı Dalga Formu Çubukları
                    HStack(spacing: 5.5) {
                        ForEach(0..<5, id: \.self) { idx in
                            Capsule()
                                .fill(Color(red: 0.22, green: 0.80, blue: 0.92))
                                .frame(width: 3.4, height: barHeights[idx] * barsScale[idx])
                                .shadow(color: Color(red: 0.22, green: 0.80, blue: 0.92).opacity(0.8), radius: 5)
                        }
                    }
                    .offset(y: 12)
                }
                .frame(width: 220, height: 200)

                // Keskin Tipografik PRO STÜDYO Başlığı + Metalik Işık Geçişi
                VStack(spacing: 10) {
                    Text("PRO STÜDYO")
                        .font(.system(size: 27, weight: .heavy, design: .rounded))
                        .tracking(titleVisible ? 3.2 : 7.0)
                        .foregroundColor(.white)
                        .overlay(
                            LinearGradient(
                                colors: [.clear, Color(red: 0.22, green: 0.80, blue: 0.92).opacity(0.85), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: 64)
                            .offset(x: shimmerOffset)
                            .mask(
                                Text("PRO STÜDYO")
                                    .font(.system(size: 27, weight: .heavy, design: .rounded))
                                    .tracking(titleVisible ? 3.2 : 7.0)
                            )
                        )

                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(red: 0.22, green: 0.80, blue: 0.92))
                            .frame(width: 6, height: 6)
                        Text("v5.6 · HI-FI STUDIO ENGINE")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundColor(Color(red: 0.22, green: 0.80, blue: 0.92))
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 5)
                    .background(Color(red: 0.22, green: 0.80, blue: 0.92).opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(Color(red: 0.22, green: 0.80, blue: 0.92).opacity(0.28), lineWidth: 1))
                }
                .opacity(titleVisible ? 1.0 : 0.0)
                .offset(y: titleVisible ? 0 : 14)
            }
        }
        .opacity(dismissing ? 0.0 : 1.0)
        .scaleEffect(dismissing ? 1.04 : 1.0)
        .contentShape(Rectangle())
        .onTapGesture {
            finishNow()
        }
        .onAppear {
            runBootSequence()
        }
    }

    private func vuSegment(side: Double, index: Int) -> some View {
        let frac = Double(index) / Double(totalSegments - 1)
        let angleDeg: Double = side < 0
            ? (140.0 + frac * 80.0)   // Sol yay (-24 dB -> 0 dB)
            : (40.0 - frac * 80.0)    // Sağ yay (-24 dB -> 0 dB)
        let isLit = index < litSegments

        let activeColor: Color
        if frac < 0.62 {
            activeColor = Color(red: 0.22, green: 0.80, blue: 0.92) // Camgöbeği
        } else if frac < 0.84 {
            activeColor = Color(red: 0.97, green: 0.72, blue: 0.20) // Amber
        } else {
            activeColor = Color(red: 0.96, green: 0.36, blue: 0.45) // Peak Mercan
        }

        return Capsule()
            .fill(isLit ? activeColor : Color.white.opacity(0.08))
            .frame(width: 15, height: 4.2)
            .shadow(color: isLit ? activeColor.opacity(0.75) : .clear, radius: isLit ? 5 : 0)
            .offset(x: 92)
            .rotationEffect(.degrees(angleDeg))
    }

    private func runBootSequence() {
        if reduceMotion {
            litSegments = totalSegments
            archProgress = 1.0
            earcupsVisible = true
            barsScale = [1, 1, 1, 1, 1]
            titleVisible = true
            glowOpacity = 1.0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                finishNow()
            }
            return
        }

        // 0. Özel 3A+3D Eskişehirspor Stadyum Açılış Sesi (Sessiz Mod ve arka plan müziğine duyarlı)
        StudioBootSoundEngine.shared.playIfAllowed()

        // 1. Ortam ışığı + Lazer kulaklık kemeri
        withAnimation(.easeOut(duration: 0.55)) {
            glowOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.58).delay(0.10)) {
            archProgress = 1.0
        }

        // 2. Stereo VU-Metre LED taraması (-24 dB -> 0 dB)
        for step in 1...totalSegments {
            let delay = 0.04 + Double(step) * 0.036
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard !dismissing else { return }
                withAnimation(.easeOut(duration: 0.08)) {
                    litSegments = step
                }
                if step == totalSegments {
                    SystemHaptics.lightTap()
                }
            }
        }

        // 3. Kulaklık pedleri ve 5-bant dalga formu ateşlemesi
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
            guard !dismissing else { return }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
                earcupsVisible = true
            }
            for idx in 0..<5 {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.65).delay(Double(idx) * 0.045)) {
                    barsScale[idx] = 1.0
                }
            }
        }

        // 4. PRO STÜDYO tipografik açılış + metalik ışık geçişi
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.62) {
            guard !dismissing else { return }
            withAnimation(.easeOut(duration: 0.44)) {
                titleVisible = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.92) {
            guard !dismissing else { return }
            withAnimation(.easeInOut(duration: 0.55)) {
                shimmerOffset = 150
            }
        }

        // 5. Yumuşak çıkış (1.95 sn sonunda bellekten tamamen kaldırılır)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.65) {
            finishNow(earlySkip: false)
        }
    }

    private func finishNow(earlySkip: Bool = true) {
        guard !dismissing else { return }
        if earlySkip {
            StudioBootSoundEngine.shared.fadeOutAndStop()
        }
        withAnimation(.easeInOut(duration: 0.32)) {
            dismissing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
            onFinished()
        }
    }
}


// MARK: - ProStüdyo v5.6 Ana Ekran — Örnek 1: Stüdyo Konsol Hub (VU Console)

struct StudioConsoleHomeView: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager

    let onOpenLibrary: () -> Void
    let onOpenPlaylists: () -> Void
    let onOpenQueue: () -> Void
    let onOpenStudioMod: () -> Void
    let onOpenDJ: () -> Void
    let onOpenNowPlaying: () -> Void

    private var recentSongs: [Song] {
        Array(audioEngine.sortedSongs.prefix(5))
    }

    private var activeVUCount: Int {
        guard audioEngine.isPlaying else { return 8 }
        let avg = audioEngine.spectrumBands.isEmpty
            ? 0.55
            : Double(audioEngine.spectrumBands.reduce(0, +)) / Double(audioEngine.spectrumBands.count)
        return max(4, min(12, Int(round(avg * 14.0))))
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                // 1. Kaldığın Yerden Devam Et — Konsol Hero Kartı + Mini Stereo VU Şeridi
                continueHeroCard

                // 2. Stüdyo Konsolu 2x2 Ferah Mod Kartları
                HStack {
                    Text("STÜDYO KONSOLU")
                        .font(.system(size: 10.5, weight: .heavy))
                        .tracking(0.9)
                        .foregroundColor(design.textSecondary)
                    Spacer()
                    Text("\(audioEngine.currentOutputPathInfo.badgeText)")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(design.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(design.cyan.opacity(0.12), in: Capsule())
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    consoleTile(
                        title: "Kütüphane",
                        subtitle: "\(audioEngine.songs.count) parça · Sıfır-Kopya",
                        icon: "music.note",
                        tint: design.accent,
                        action: onOpenLibrary
                    )
                    consoleTile(
                        title: "Çalma Listeleri",
                        subtitle: "\(audioEngine.playlists.count) liste · \(audioEngine.upNextQueue.count) sırada",
                        icon: "music.note.list",
                        tint: design.cyan,
                        action: onOpenPlaylists
                    )
                    consoleTile(
                        title: "StüdyoMod",
                        subtitle: "\(studioManager.notes.count) proje · Kayıt & AI",
                        icon: "mic.fill",
                        tint: design.studio,
                        action: onOpenStudioMod
                    )
                    consoleTile(
                        title: "DJ & Hi-Fi EQ",
                        subtitle: "2-Deck · 10-Bant PEQ",
                        icon: "dial.high.fill",
                        tint: Color.purple,
                        action: onOpenDJ
                    )
                }

                // 3. Son Çalanlar / Hızlı Erişim
                if !recentSongs.isEmpty {
                    HStack {
                        Text("SON PARÇALAR")
                            .font(.system(size: 10.5, weight: .heavy))
                            .tracking(0.9)
                            .foregroundColor(design.textSecondary)
                        Spacer()
                        Button {
                            onOpenLibrary()
                        } label: {
                            Text("Tümü ›")
                                .font(design.font(11.5, weight: .bold))
                                .foregroundColor(design.cyan)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 2)

                    VStack(spacing: 8) {
                        ForEach(recentSongs) { song in
                            let isCur = audioEngine.currentSong?.id == song.id
                            HStack(spacing: 10) {
                                SongArtworkThumbnailView(
                                    song: song,
                                    isCurrent: isCur,
                                    isPlaying: isCur && audioEngine.isPlaying,
                                    cornerRadius: 9
                                )
                                .frame(width: 42, height: 42)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(song.title)
                                        .font(design.font(13, weight: isCur ? .bold : .semibold))
                                        .foregroundColor(isCur ? design.studio : design.textPrimary)
                                        .lineLimit(1)
                                    Text(song.artist)
                                        .font(design.font(11))
                                        .foregroundColor(design.textSecondary)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 4)

                                Button {
                                    audioEngine.addToQueue(song)
                                } label: {
                                    Image(systemName: "text.insert")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(design.cyan)
                                        .frame(width: 30, height: 30)
                                        .background(design.cyan.opacity(0.12), in: Circle())
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(design.surface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(isCur ? design.studio.opacity(0.35) : Color.white.opacity(0.06), lineWidth: 1)
                                    )
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                audioEngine.playSong(song)
                                onOpenNowPlaying()
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 4)
            .padding(.bottom, 140)
        }
    }

    private var continueHeroCard: some View {
        let song = audioEngine.currentSong ?? audioEngine.songs.first
        return VStack(spacing: 11) {
            HStack(spacing: 12) {
                if let s = song {
                    SongArtworkThumbnailView(
                        song: s,
                        isCurrent: true,
                        isPlaying: audioEngine.isPlaying,
                        cornerRadius: 12
                    )
                    .frame(width: 54, height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.15), lineWidth: 1))
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(LinearGradient(colors: [design.accent, design.cyan], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 54, height: 54)
                        Image(systemName: "headphones")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.white)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(audioEngine.isPlaying ? "ŞU AN ÇALIYOR" : "KALDIĞIN YERDEN DEVAM ET")
                        .font(.system(size: 9.5, weight: .heavy))
                        .tracking(0.8)
                        .foregroundColor(design.cyan)
                    Text(song?.title ?? "İlk Parçanı Ekle")
                        .font(design.font(15, weight: .bold))
                        .foregroundColor(design.textPrimary)
                        .lineLimit(1)
                    Text(song?.artist ?? "Kütüphaneden veya linkten şarkı aç")
                        .font(design.font(11.5))
                        .foregroundColor(design.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    if let s = song {
                        if audioEngine.currentSong?.id == s.id {
                            audioEngine.togglePlayPause()
                        } else {
                            audioEngine.playSong(s)
                        }
                    } else {
                        onOpenLibrary()
                    }
                } label: {
                    Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(design.accent))
                        .shadow(color: design.accent.opacity(0.45), radius: 8, y: 2)
                }
                .buttonStyle(.plain)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if audioEngine.currentSong != nil {
                    onOpenNowPlaying()
                }
            }

            // VU-Metre LED Şeridi (Açılış Sinematiğiyle 1:1 Görsel Süreklilik)
            HStack(spacing: 4) {
                ForEach(0..<12, id: \.self) { idx in
                    let lit = idx < activeVUCount
                    let segColor: Color = idx < 7 ? design.cyan : (idx < 10 ? design.studio : design.accent)
                    Capsule()
                        .fill(lit ? segColor : Color.white.opacity(0.08))
                        .frame(height: 4.5)
                        .shadow(color: lit ? segColor.opacity(0.55) : .clear, radius: 4)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(design.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(
                            LinearGradient(colors: [design.cyan.opacity(0.42), design.accent.opacity(0.20), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 1.1
                        )
                )
        )
    }

    private func consoleTile(title: String, subtitle: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(tint)
                        .frame(width: 34, height: 34)
                        .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(design.textSecondary.opacity(0.6))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(design.font(13.5, weight: .bold))
                        .foregroundColor(design.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(design.font(10.5))
                        .foregroundColor(design.textSecondary)
                        .lineLimit(1)
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(design.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(tint.opacity(0.32), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(TactilePlainButtonStyle())
    }
}
