import SwiftUI
import AVFoundation
import UIKit

// MARK: - 1. AI Prompt & Metatag Mühendisi + Audio-to-Prompt Analyzer

struct PromptEngineerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var audioEngine: AudioEngine
    @Binding var lyricsText: String

    @State private var selectedPresetIndex: Int = 0
    @State private var stylePrompt: String = "92 BPM, A minor, Turkish Melancholic Cloud Rap, moody lo-fi piano, deep 808 sub bass, crisp snare, intimate dry male vocals, studio-grade clarity"
    @State private var excludePrompt: String = "mumbled vocals, slurred Turkish, robotic autotune, harsh sibilance, muddy low-mid"
    @State private var analysisResult: AudioPromptAnalysisResult? = nil
    @State private var isAnalyzingAudio: Bool = false
    @State private var copiedBadge: String? = nil
    @State private var shareCardImage: UIImage? = nil
    @State private var showCardShareSheet: Bool = false

    private let presets: [(title: String, style: String, exclude: String)] = [
        (
            "Cloud Rap (90-95 BPM)",
            "92 BPM, A minor, Turkish Melancholic Cloud Rap, atmospheric dark pads, deep 808 sub bass, crisp dry snare, intimate baritone vocal, crisp Turkish diction",
            "mumbled vocals, slurred Turkish, overly bright trap hats, robotic autotune, muddy sub"
        ),
        (
            "Boom-Bap (88-92 BPM)",
            "90 BPM, D minor, Underground Turkish Boom-Bap, dusty Rhodes sample, vinyl crackle, punchy acoustic kick, tight snare, raw close-mic vocal delivery",
            "modern EDM synth, heavy reverb on vocals, slurred words, clipping"
        ),
        (
            "Anadolu Deyiş / Ağıt",
            "78 BPM, E minor, Traditional Anatolian Deyiş & Bağlama, warm acoustic saz, deep bendir frame drum, soulful expressive vocal, natural room ambience",
            "electronic drums, autotune, pop synth, fast tempo, distorted bass"
        ),
        (
            "Melankolik Pop",
            "102 BPM, C minor, Modern Turkish Melancholic Pop, cinematic strings, warm upright piano, subtle sub pulse, emotional clear vocal, polished mix",
            "harsh treble, screamed vocals, lo-fi distortion, muddy midrange"
        )
    ]

    private let metatags: [String] = [
        "[Intro]", "[Verse 1]", "[Pre-Chorus]", "[Hook]",
        "[Verse 2]", "[Bridge]", "[Outro]", "[Crisp Turkish Diction]", "[Breath Pause]"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    presetSection
                    audioToPromptSection
                    metatagSection
                    promptOutputSection
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.07, blue: 0.10).ignoresSafeArea())
            .navigationTitle("AI Prompt & Metatag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showCardShareSheet) {
            if let img = shareCardImage {
                ShareSheet(items: [img])
            }
        }
    }

    private var presetSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tür Şablonu Seç")
                .font(.headline)
                .foregroundColor(.white)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(0..<presets.count, id: \.self) { idx in
                        let item = presets[idx]
                        Button {
                            selectedPresetIndex = idx
                            stylePrompt = item.style
                            excludePrompt = item.exclude
                        } label: {
                            Text(item.title)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(selectedPresetIndex == idx ? Color.cyan.opacity(0.32) : Color.white.opacity(0.08))
                                .foregroundColor(selectedPresetIndex == idx ? .cyan : .white)
                                .cornerRadius(10)
                        }
                    }
                }
            }
        }
    }

    private var audioToPromptSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Audio-to-Prompt Analizi")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                if isAnalyzingAudio {
                    ProgressView().tint(.cyan)
                }
            }

            Button {
                guard let song = audioEngine.currentSong else { return }
                isAnalyzingAudio = true
                let url = song.fileURL
                let accessed = song.isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
                StudioAIEngine.shared.analyzeAudioToPrompt(url: url) { res in
                    if accessed { url.stopAccessingSecurityScopedResource() }
                    isAnalyzingAudio = false
                    analysisResult = res
                    stylePrompt = res.suggestedStylePrompt
                    excludePrompt = res.suggestedExcludePrompt
                }
            } label: {
                HStack {
                    Image(systemName: "waveform.badge.magnifyingglass")
                    Text(audioEngine.currentSong != nil ? "Çalan Şarkıdan Stil Promptu Çıkar" : "Önce Bir Şarkı Seç")
                        .font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.cyan.opacity(0.22))
                .foregroundColor(.cyan)
                .cornerRadius(12)
            }
            .disabled(audioEngine.currentSong == nil || isAnalyzingAudio)

            if let res = analysisResult {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(res.bpm) BPM • \(res.key) • \(res.energyProfile)")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.mint)
                    Text("Tür Önerisi: \(res.recommendedGenre)")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.85))
                    HStack(spacing: 10) {
                        Text("Bas: \(Int(res.lowRatio * 100))%")
                        Text("Orta: \(Int(res.midRatio * 100))%")
                        Text("Tiz: \(Int(res.highRatio * 100))%")
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.gray)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06))
                .cornerRadius(10)
            }
        }
    }

    private var metatagSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tek Dokunuşla Sözlere Metatag Ekle")
                .font(.headline)
                .foregroundColor(.white)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 115), spacing: 8)], spacing: 8) {
                ForEach(metatags, id: \.self) { tag in
                    Button {
                        if lyricsText.isEmpty {
                            lyricsText = tag + "\n"
                        } else {
                            lyricsText += "\n" + tag + "\n"
                        }
                        copiedBadge = "\(tag) sözlere eklendi"
                    } label: {
                        Text(tag)
                            .font(.caption.monospaced())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(Color.purple.opacity(0.24))
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }
                }
            }
        }
    }

    private var promptOutputSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Style Prompt (Suno / OpenMusic)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                Spacer()
                Button("Kopyala") {
                    UIPasteboard.general.string = stylePrompt
                    copiedBadge = "Style Prompt kopyalandı"
                }
                .font(.caption.weight(.bold))
                .foregroundColor(.cyan)
            }
            TextEditor(text: $stylePrompt)
                .scrollContentBackground(.hidden)
                .foregroundColor(.white)
                .frame(minHeight: 84)
                .padding(8)
                .background(Color.white.opacity(0.07))
                .cornerRadius(10)
                .font(.caption)

            HStack {
                Text("Exclude Styles (Negatif Prompt)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                Spacer()
                Button("Kopyala") {
                    UIPasteboard.general.string = excludePrompt
                    copiedBadge = "Exclude Prompt kopyalandı"
                }
                .font(.caption.weight(.bold))
                .foregroundColor(.orange)
            }
            TextEditor(text: $excludePrompt)
                .scrollContentBackground(.hidden)
                .foregroundColor(.white)
                .frame(minHeight: 62)
                .padding(8)
                .background(Color.white.opacity(0.07))
                .cornerRadius(10)
                .font(.caption)

            Button {
                let song = audioEngine.currentSong
                let img = PromptCardRenderer.renderCardImage(
                    songTitle: song?.title ?? "ProStüdyo Parçası",
                    artist: song?.artist ?? "MÜPhem / ProStüdyo",
                    bpm: analysisResult?.bpm ?? CloudGeminiAIEngine.shared.defaultStudioBPM,
                    key: analysisResult?.key ?? "A minor",
                    lufsText: String(format: "%.1f LUFS", CloudGeminiAIEngine.shared.targetMasterLUFS),
                    stylePrompt: stylePrompt,
                    excludePrompt: excludePrompt,
                    artwork: audioEngine.currentArtwork
                )
                shareCardImage = img
                showCardShareSheet = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "photo.badge.arrow.down")
                    Text("Tek Tıkla Prompt + Şarkı Kartı Paylaş")
                        .font(.subheadline.weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    LinearGradient(
                        colors: [Color.cyan.opacity(0.85), Color.purple.opacity(0.85)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: RoundedRectangle(cornerRadius: 12)
                )
                .foregroundColor(.white)
            }
            .padding(.top, 4)

            if let badge = copiedBadge {
                Text(badge)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.green)
            }
        }
    }
}

// MARK: - 2. Loudness-Matched A/B/C Version Comparator

struct ABVersionCompareSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var audioEngine: AudioEngine

    @State private var songAId: UUID? = nil
    @State private var songBId: UUID? = nil
    @State private var songCId: UUID? = nil
    @State private var lufsMap: [UUID: Double] = [:]
    @State private var activeSlot: String = "A"
    @State private var isBlindMode: Bool = false
    @State private var isMeasuring: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    slotPickers
                    lufsCalibrationCard
                    switcherButtons
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.07, blue: 0.10).ignoresSafeArea())
            .navigationTitle("A/B/C Versiyon Kıyasla")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") {
                        audioEngine.setABGainCompensation(db: 0)
                        dismiss()
                    }
                }
            }
            .onAppear {
                if songAId == nil { songAId = audioEngine.currentSong?.id ?? audioEngine.songs.first?.id }
                if songBId == nil && audioEngine.songs.count > 1 { songBId = audioEngine.songs[1].id }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var slotPickers: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Kör Test Modu (İsimleri Gizle)", isOn: $isBlindMode)
                .font(.subheadline.weight(.semibold))
                .tint(.cyan)

            slotRow(label: "Versiyon A", selection: $songAId)
            slotRow(label: "Versiyon B", selection: $songBId)
            slotRow(label: "Versiyon C (Opsiyonel)", selection: $songCId)
        }
        .padding(12)
        .background(Color.white.opacity(0.06))
        .cornerRadius(12)
    }

    private func slotRow(label: String, selection: Binding<UUID?>) -> some View {
        HStack {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundColor(.gray)
            Spacer()
            Picker(label, selection: selection) {
                Text("Seçilmedi").tag(UUID?.none)
                ForEach(audioEngine.songs) { s in
                    Text(isBlindMode ? "Gizli Parça • \(s.id.uuidString.prefix(4))" : s.title)
                        .tag(Optional(s.id))
                }
            }
            .pickerStyle(.menu)
        }
    }

    private var lufsCalibrationCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                measureAllSelectedLUFS()
            } label: {
                HStack {
                    if isMeasuring { ProgressView().tint(.black) }
                    Image(systemName: "dial.medium.fill")
                    Text("Ses Yüksekliğini Eşitle (-14 LUFS)")
                        .font(.subheadline.weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Color.mint)
                .foregroundColor(.black)
                .cornerRadius(12)
            }
            .disabled(isMeasuring)

            if !lufsMap.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    if let a = songAId, let val = lufsMap[a] {
                        Text(String(format: "A: %.1f LUFS (Telafi: %+.1f dB)", val, CloudGeminiAIEngine.shared.targetMasterLUFS - val))
                    }
                    if let b = songBId, let val = lufsMap[b] {
                        Text(String(format: "B: %.1f LUFS (Telafi: %+.1f dB)", val, CloudGeminiAIEngine.shared.targetMasterLUFS - val))
                    }
                    if let c = songCId, let val = lufsMap[c] {
                        Text(String(format: "C: %.1f LUFS (Telafi: %+.1f dB)", val, CloudGeminiAIEngine.shared.targetMasterLUFS - val))
                    }
                }
                .font(.caption.monospacedDigit())
                .foregroundColor(.mint)
            }
        }
    }

    private var switcherButtons: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Anlık Saniye Senkronlu Geçiş")
                .font(.caption.weight(.semibold))
                .foregroundColor(.gray)
            HStack(spacing: 10) {
                abButton(slot: "A", songId: songAId, color: .cyan)
                abButton(slot: "B", songId: songBId, color: .orange)
                abButton(slot: "C", songId: songCId, color: .purple)
            }
        }
    }

    private func abButton(slot: String, songId: UUID?, color: Color) -> some View {
        Button {
            guard let id = songId,
                  let target = audioEngine.songs.first(where: { $0.id == id }) else { return }
            let timestamp = audioEngine.currentTime
            let lufs = lufsMap[id] ?? -14.0
            let targetLUFS = CloudGeminiAIEngine.shared.targetMasterLUFS
            let comp = Float(max(-12.0, min(12.0, targetLUFS - lufs)))
            activeSlot = slot
            audioEngine.setABGainCompensation(db: comp)
            audioEngine.playSong(target, startAt: timestamp)
        } label: {
            Text(slot)
                .font(.title2.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(activeSlot == slot ? color.opacity(0.38) : Color.white.opacity(0.08))
                .foregroundColor(activeSlot == slot ? color : .white)
                .cornerRadius(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(activeSlot == slot ? color : Color.clear, lineWidth: 2)
                )
        }
        .disabled(songId == nil)
    }

    private func measureAllSelectedLUFS() {
        let ids = [songAId, songBId, songCId].compactMap { $0 }
        guard !ids.isEmpty else { return }
        isMeasuring = true
        DispatchQueue.global(qos: .userInitiated).async {
            var measured: [UUID: Double] = [:]
            for id in ids {
                if let song = audioEngine.songs.first(where: { $0.id == id }) {
                    let url = song.fileURL
                    let accessed = song.isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
                    measured[id] = StudioAIEngine.shared.measureIntegratedLUFS(url: url)
                    if accessed { url.stopAccessingSecurityScopedResource() }
                }
            }
            DispatchQueue.main.async {
                lufsMap = measured
                isMeasuring = false
            }
        }
    }
}

// MARK: - 3. Turkish Meter, Breath, Rhyme & Diction Studio

enum TurkishFlowStyle: String, CaseIterable, Identifiable {
    case melodic = "Melodik"
    case cloudBoomBap = "Cloud / Boom-Bap"
    case doubleTime = "Hızlı / Double"

    var id: String { rawValue }

    /// 92 BPM referansına göre bar başına ideal hece aralığı
    func targetRange(for bpm: Int) -> ClosedRange<Int> {
        let bpmScale = Double(max(60, min(170, bpm))) / 92.0
        let baseLow: Double
        let baseHigh: Double
        switch self {
        case .melodic:
            baseLow = 7.5; baseHigh = 11.0
        case .cloudBoomBap:
            baseLow = 10.0; baseHigh = 14.0
        case .doubleTime:
            baseLow = 14.0; baseHigh = 19.0
        }
        // Yavaş tempoda bar uzadığı için daha fazla hece sığar; hızlı tempoda daha az
        let tempoFactor = max(0.75, min(1.25, 1.0 / pow(bpmScale, 0.35)))
        let lo = max(5, Int((baseLow * tempoFactor).rounded()))
        let hi = max(lo + 3, Int((baseHigh * tempoFactor).rounded()))
        return lo...hi
    }
}

struct ProDictionLineAnalysis: Identifiable {
    let id = UUID()
    let rawLineIndex: Int
    let displayNumber: Int
    let text: String
    let syllables: Int
    let targetRange: ClosedRange<Int>
    let statusLabel: String
    let isOptimal: Bool
    let isDense: Bool
    let slurRisks: [String]
    let rhymeTag: String?
    let rhymeColorIndex: Int
    let hyphenPreview: String
}

struct ProDictionSummary {
    let score: Int
    let targetRange: ClosedRange<Int>
    let optimalCount: Int
    let denseCount: Int
    let sparseCount: Int
    let rhymeGroupCount: Int
    let lines: [ProDictionLineAnalysis]
}

@MainActor
final class DictionMetronomeEngine: ObservableObject {
    @Published var isPlaying: Bool = false
    @Published var activeBeat: Int = 0
    private var player: AVAudioPlayer?
    private var beatTimer: Timer?

    func toggle(bpm: Int) {
        if isPlaying { stop() } else { start(bpm: bpm) }
    }

    func updateBPM(_ bpm: Int) {
        guard isPlaying else { return }
        start(bpm: bpm)
    }

    func start(bpm: Int) {
        stop()
        let safeBPM = max(60, min(170, bpm))
        let wav = Self.make4BeatLoopWAV(bpm: safeBPM)
        do {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            let p = try AVAudioPlayer(data: wav)
            p.numberOfLoops = -1
            p.volume = 0.85
            p.prepareToPlay()
            p.play()
            self.player = p
            self.isPlaying = true
            self.activeBeat = 1

            let beatDur = 60.0 / Double(safeBPM)
            let t = Timer.scheduledTimer(withTimeInterval: beatDur, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.isPlaying else { return }
                    self.activeBeat = (self.activeBeat % 4) + 1
                }
            }
            t.tolerance = 0.015
            self.beatTimer = t
        } catch {
            stop()
        }
    }

    func stop() {
        beatTimer?.invalidate()
        beatTimer = nil
        player?.stop()
        player = nil
        isPlaying = false
        activeBeat = 0
    }

    private static func make4BeatLoopWAV(bpm: Int) -> Data {
        let sr = 44100.0
        let beatSec = 60.0 / Double(bpm)
        let beatSamples = Int((beatSec * sr).rounded())
        let totalSamples = beatSamples * 4
        var buf = [Double](repeating: 0, count: totalSamples)
        let clickLen = Int(0.032 * sr)

        for beat in 0..<4 {
            let offset = beat * beatSamples
            let freq = beat == 0 ? 1320.0 : 880.0
            let amp = beat == 0 ? 0.72 : 0.48
            for i in 0..<min(clickLen, beatSamples) {
                let t = Double(i) / sr
                let env = exp(-t * 115.0)
                buf[offset + i] = sin(2.0 * Double.pi * freq * t) * env * amp
            }
        }

        let dataBytes = totalSamples * 2
        var wav = Data(capacity: 44 + dataBytes)
        func ascii(_ s: String) { wav.append(contentsOf: s.utf8) }
        func u32(_ v: UInt32) { var le = v.littleEndian; withUnsafeBytes(of: &le) { wav.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { var le = v.littleEndian; withUnsafeBytes(of: &le) { wav.append(contentsOf: $0) } }

        ascii("RIFF"); u32(UInt32(36 + dataBytes)); ascii("WAVE")
        ascii("fmt "); u32(16); u16(1); u16(1); u32(UInt32(sr)); u32(UInt32(sr) * 2); u16(2); u16(16)
        ascii("data"); u32(UInt32(dataBytes))
        for s in buf {
            var v = Int16(max(-0.98, min(0.98, s)) * 32767.0).littleEndian
            withUnsafeBytes(of: &v) { wav.append(contentsOf: $0) }
        }
        return wav
    }
}

struct DictionMeterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var lyricsText: String
    @State var targetBPM: Int = 92

    @State private var flowStyle: TurkishFlowStyle = .cloudBoomBap
    @State private var summary: ProDictionSummary? = nil
    @State private var showHyphenation: Bool = false
    @State private var previousLyricsBackup: String? = nil
    @State private var feedbackToast: String? = nil
    @State private var editingLineIndex: Int? = nil
    @State private var editingDraftText: String = ""
    @StateObject private var metronome = DictionMetronomeEngine()

    private let accentCyan = Color(red: 0.22, green: 0.80, blue: 0.92)
    private let accentMint = Color(red: 0.24, green: 0.86, blue: 0.68)
    private let accentAmber = Color(red: 0.97, green: 0.68, blue: 0.22)
    private let accentCoral = Color(red: 0.96, green: 0.36, blue: 0.45)
    private let rhymePalette: [Color] = [
        Color(red: 0.22, green: 0.80, blue: 0.92),
        Color(red: 0.96, green: 0.36, blue: 0.45),
        Color(red: 0.97, green: 0.68, blue: 0.22),
        Color(red: 0.68, green: 0.46, blue: 0.98),
        Color(red: 0.24, green: 0.86, blue: 0.68)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    infoBannerCard
                    bpmAndMetronomeCard
                    flowStylePickerCard
                    actionButtonsRow

                    if let toast = feedbackToast {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(accentMint)
                            Text(toast)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.white)
                            Spacer()
                            if previousLyricsBackup != nil {
                                Button("Geri Al") {
                                    if let backup = previousLyricsBackup {
                                        lyricsText = backup
                                        previousLyricsBackup = nil
                                        feedbackToast = "Önceki sözlere geri dönüldü."
                                        runProAnalysis()
                                    }
                                }
                                .font(.caption.weight(.bold))
                                .foregroundColor(accentAmber)
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(11)
                        .background(accentMint.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(accentMint.opacity(0.35), lineWidth: 1))
                    }

                    if let rep = summary {
                        summaryDashboard(rep)
                        linesSection(rep)
                    } else {
                        Text("Analiz etmek için söz editörüne en az bir satır söz yaz.")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.6))
                            .frame(maxWidth: .infinity)
                            .padding(24)
                            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding()
            }
            .background(Color(red: 0.05, green: 0.06, blue: 0.09).ignoresSafeArea())
            .navigationTitle("Türkçe Hece & Diksiyon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") {
                        metronome.stop()
                        dismiss()
                    }
                    .foregroundColor(accentCyan)
                }
            }
            .onAppear { runProAnalysis() }
            .onDisappear { metronome.stop() }
        }
        .preferredColorScheme(.dark)
    }

    private var infoBannerCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "text.alignleft")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(accentCyan)
                .frame(width: 34, height: 34)
                .background(accentCyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text("Canlı Akış, Hece, Kafiye & Nefes Atölyesi")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text("Her satırın hece yoğunluğunu, kafiye grubunu ve diksiyon risklerini BPM'e göre ölçer. Düzenlemek istediğin satıra dokunarak anında değiştirebilirsin.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private var bpmAndMetronomeCard: some View {
        VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tempo Kilidi")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.white.opacity(0.55))
                    Text("\(targetBPM) BPM")
                        .font(.headline.monospacedDigit().weight(.heavy))
                        .foregroundColor(.white)
                }
                Spacer()
                HStack(spacing: 8) {
                    Button {
                        if targetBPM > 60 { targetBPM -= 1; runProAnalysis(); metronome.updateBPM(targetBPM) }
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 13, weight: .bold))
                            .frame(width: 34, height: 32)
                            .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)

                    Button {
                        if targetBPM < 170 { targetBPM += 1; runProAnalysis(); metronome.updateBPM(targetBPM) }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                            .frame(width: 34, height: 32)
                            .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)

                    Button {
                        metronome.toggle(bpm: targetBPM)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: metronome.isPlaying ? "stop.fill" : "metronome.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text(metronome.isPlaying ? "Durdur" : "Metronom")
                                .font(.caption.weight(.bold))
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(
                            metronome.isPlaying ? accentCoral.opacity(0.24) : accentCyan.opacity(0.18),
                            in: RoundedRectangle(cornerRadius: 9)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9)
                                .stroke(metronome.isPlaying ? accentCoral : accentCyan.opacity(0.45), lineWidth: 1)
                        )
                        .foregroundColor(metronome.isPlaying ? accentCoral : accentCyan)
                    }
                    .buttonStyle(.plain)
                }
            }

            if metronome.isPlaying {
                HStack(spacing: 8) {
                    ForEach(1...4, id: \.self) { beat in
                        Capsule()
                            .fill(metronome.activeBeat == beat
                                  ? (beat == 1 ? accentCoral : accentCyan)
                                  : Color.white.opacity(0.10))
                            .frame(height: 5)
                    }
                }
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
    }

    private var flowStylePickerCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Okuma / Flow Tarzı")
                .font(.caption.weight(.bold))
                .foregroundColor(.white.opacity(0.7))
            HStack(spacing: 7) {
                ForEach(TurkishFlowStyle.allCases) { style in
                    let active = flowStyle == style
                    Button {
                        flowStyle = style
                        runProAnalysis()
                    } label: {
                        Text(style.rawValue)
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(
                                active ? accentCyan.opacity(0.22) : Color.white.opacity(0.06),
                                in: RoundedRectangle(cornerRadius: 10)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(active ? accentCyan : Color.white.opacity(0.08), lineWidth: 1.1)
                            )
                            .foregroundColor(active ? accentCyan : .white.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))
    }

    private var actionButtonsRow: some View {
        HStack(spacing: 9) {
            Button {
                applySmartBreathCommas()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "wind")
                    Text("Nefes Virgülü Ekle")
                }
                .font(.caption.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(accentMint.opacity(0.18), in: RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(accentMint.opacity(0.42), lineWidth: 1))
                .foregroundColor(accentMint)
            }
            .buttonStyle(.plain)

            Button {
                showHyphenation.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: showHyphenation ? "eye.fill" : "textformat.abc")
                    Text(showHyphenation ? "Heceleme Açık" : "Heceleme Göster")
                }
                .font(.caption.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    showHyphenation ? accentCyan.opacity(0.22) : Color.white.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 11)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11)
                        .stroke(showHyphenation ? accentCyan : Color.white.opacity(0.12), lineWidth: 1)
                )
                .foregroundColor(showHyphenation ? accentCyan : .white.opacity(0.85))
            }
            .buttonStyle(.plain)
        }
    }

    private func summaryDashboard(_ rep: ProDictionSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Akış Skoru: \(rep.score)/100")
                        .font(.title3.weight(.heavy))
                        .foregroundColor(rep.score >= 80 ? accentMint : (rep.score >= 60 ? accentAmber : accentCoral))
                    Text("İdeal Aralık: \(rep.targetRange.lowerBound)–\(rep.targetRange.upperBound) hece/satır (\(targetBPM) BPM · \(flowStyle.rawValue))")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.65))
                }
                Spacer()
            }

            HStack(spacing: 8) {
                statPill(label: "Kusursuz", value: "\(rep.optimalCount)", color: accentMint)
                statPill(label: "Yoğun", value: "\(rep.denseCount)", color: accentAmber)
                statPill(label: "Kısa", value: "\(rep.sparseCount)", color: accentCoral)
                statPill(label: "Kafiye", value: "\(rep.rhymeGroupCount) grup", color: accentCyan)
            }
        }
        .padding(13)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func statPill(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.caption.monospacedDigit().weight(.heavy))
                .foregroundColor(color)
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
    }

    private func linesSection(_ rep: ProDictionSummary) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(rep.lines) { item in
                let barColor: Color = item.isOptimal ? accentMint : (item.isDense ? accentAmber : accentCoral)
                let fillFrac = min(1.0, Double(item.syllables) / Double(max(1, item.targetRange.upperBound + 3)))

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Text("Satır \(item.displayNumber) · \(item.syllables) hece")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundColor(barColor)

                        if let rTag = item.rhymeTag {
                            let rc = rhymePalette[item.rhymeColorIndex % rhymePalette.count]
                            Text("Kafiye \(rTag)")
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundColor(rc)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(rc.opacity(0.16), in: Capsule())
                        }

                        Spacer()

                        Text(item.statusLabel)
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(barColor.opacity(0.9))
                    }

                    // Yoğunluk göstergesi
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.07))
                            Capsule()
                                .fill(barColor.opacity(0.85))
                                .frame(width: max(8, geo.size.width * CGFloat(fillFrac)))
                        }
                    }
                    .frame(height: 4)

                    if editingLineIndex == item.rawLineIndex {
                        HStack(spacing: 8) {
                            TextField("Satırı düzenle...", text: $editingDraftText)
                                .font(.subheadline)
                                .foregroundColor(.white)
                                .padding(9)
                                .background(Color.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 9))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(accentCyan.opacity(0.6), lineWidth: 1))

                            Button("Kaydet") {
                                commitLineEdit(rawIndex: item.rawLineIndex, newText: editingDraftText)
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(accentCyan, in: RoundedRectangle(cornerRadius: 9))
                            .foregroundColor(.black)
                            .buttonStyle(.plain)
                        }
                    } else {
                        Text(showHyphenation ? item.hyphenPreview : item.text)
                            .font(.subheadline)
                            .foregroundColor(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !item.slurRisks.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.bubble.fill")
                                .font(.caption2)
                            Text("Diksiyon / yutma riski: \(item.slurRisks.joined(separator: ", "))")
                                .font(.caption2.weight(.semibold))
                        }
                        .foregroundColor(.yellow)
                    }
                }
                .padding(12)
                .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 13))
                .overlay(
                    RoundedRectangle(cornerRadius: 13)
                        .stroke(editingLineIndex == item.rawLineIndex ? accentCyan.opacity(0.65) : Color.white.opacity(0.07), lineWidth: 1)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    if editingLineIndex == item.rawLineIndex {
                        editingLineIndex = nil
                    } else {
                        editingLineIndex = item.rawLineIndex
                        editingDraftText = item.text
                    }
                }
            }
        }
    }

    // MARK: - Türkçe Hece, Kafiye, Diksiyon & Nefes Analiz Motoru

    private static let turkishVowels: Set<Character> = Set("aeıioöuüâîûAEIİOÖUÜÂÎÛ")

    private func countTurkishSyllables(_ line: String) -> Int {
        line.filter { Self.turkishVowels.contains($0) }.count
    }

    private func hyphenateTurkishWord(_ word: String) -> String {
        let chars = Array(word)
        let vowelIndices = chars.enumerated().compactMap { Self.turkishVowels.contains($0.element) ? $0.offset : nil }
        guard vowelIndices.count >= 2 else { return word }
        var cuts: Set<Int> = []
        for idx in 0..<(vowelIndices.count - 1) {
            let v1 = vowelIndices[idx]
            let v2 = vowelIndices[idx + 1]
            let between = v2 - v1 - 1
            if between == 0 {
                cuts.insert(v2)
            } else if between == 1 {
                cuts.insert(v1 + 1)
            } else {
                cuts.insert(v2 - 1)
            }
        }
        var out = ""
        for (i, ch) in chars.enumerated() {
            if cuts.contains(i) { out.append("-") }
            out.append(ch)
        }
        return out
    }

    private func hyphenateLine(_ line: String) -> String {
        line.split(separator: " ").map { hyphenateTurkishWord(String($0)) }.joined(separator: " · ")
    }

    private func rhymeKey(for line: String) -> String? {
        let cleaned = line
            .lowercased(with: Locale(identifier: "tr_TR"))
            .trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard let lastWord = cleaned.split(separator: " ").last else { return nil }
        let letters = lastWord.filter { $0.isLetter }
        guard letters.count >= 3 else { return nil }
        let suffix = String(letters.suffix(3))
        return suffix
    }

    private func detectSlurRisks(_ line: String) -> [String] {
        let hardClusters = ["str", "ktr", "rşt", "ştr", "nçt", "lşt", "kş", "rçl", "zdr"]
        var risks: [String] = []
        for raw in line.split(separator: " ") {
            let word = String(raw).trimmingCharacters(in: .punctuationCharacters)
            let lower = word.lowercased(with: Locale(identifier: "tr_TR"))
            if countTurkishSyllables(word) >= 5 || hardClusters.contains(where: { lower.contains($0) }) {
                risks.append(word)
            }
        }
        return Array(NSOrderedSet(array: risks)) as? [String] ?? risks
    }

    private func runProAnalysis() {
        let rawLines = lyricsText.components(separatedBy: .newlines)
        let range = flowStyle.targetRange(for: targetBPM)

        struct TempLine {
            let rawIdx: Int
            let text: String
            let syl: Int
            let rKey: String?
        }

        var activeLines: [TempLine] = []
        for (idx, raw) in rawLines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") { continue }
            let syl = countTurkishSyllables(trimmed)
            if syl == 0 { continue }
            activeLines.append(TempLine(rawIdx: idx, text: trimmed, syl: syl, rKey: rhymeKey(for: trimmed)))
        }

        guard !activeLines.isEmpty else {
            summary = nil
            return
        }

        // Kafiye gruplarını bul (en az 2 satırda tekrar eden son ekler)
        var counts: [String: Int] = [:]
        for item in activeLines {
            if let k = item.rKey { counts[k, default: 0] += 1 }
        }
        let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        var keyToLetter: [String: (String, Int)] = [:]
        var nextGroup = 0
        for item in activeLines {
            if let k = item.rKey, (counts[k] ?? 0) >= 2, keyToLetter[k] == nil {
                let tag = nextGroup < letters.count ? letters[nextGroup] : "R\(nextGroup + 1)"
                keyToLetter[k] = (tag, nextGroup)
                nextGroup += 1
            }
        }

        var resultLines: [ProDictionLineAnalysis] = []
        var optCount = 0
        var denseCount = 0
        var sparseCount = 0
        var totalScoreAcc = 0

        for (i, item) in activeLines.enumerated() {
            let isOpt = range.contains(item.syl)
            let isDense = item.syl > range.upperBound
            let status: String
            let lineScore: Int

            if isOpt {
                optCount += 1
                status = "Kusursuz Akış"
                lineScore = 100
            } else if isDense {
                denseCount += 1
                let diff = item.syl - range.upperBound
                status = diff <= 2 ? "Hafif Yoğun (+\(diff))" : "Aşırı Yoğun (+\(diff))"
                lineScore = max(45, 100 - diff * 11)
            } else {
                sparseCount += 1
                let diff = range.lowerBound - item.syl
                status = diff <= 2 ? "Hafif Boşluklu (-\(diff))" : "Kısa / Boşluklu (-\(diff))"
                lineScore = max(55, 100 - diff * 10)
            }

            let risks = detectSlurRisks(item.text)
            totalScoreAcc += max(35, lineScore - risks.count * 4)

            let rInfo = item.rKey.flatMap { keyToLetter[$0] }
            resultLines.append(ProDictionLineAnalysis(
                rawLineIndex: item.rawIdx,
                displayNumber: i + 1,
                text: item.text,
                syllables: item.syl,
                targetRange: range,
                statusLabel: status,
                isOptimal: isOpt,
                isDense: isDense,
                slurRisks: risks,
                rhymeTag: rInfo?.0,
                rhymeColorIndex: rInfo?.1 ?? 0,
                hyphenPreview: hyphenateLine(item.text)
            ))
        }

        let avgScore = Int((Double(totalScoreAcc) / Double(resultLines.count)).rounded())
        summary = ProDictionSummary(
            score: max(0, min(100, avgScore)),
            targetRange: range,
            optimalCount: optCount,
            denseCount: denseCount,
            sparseCount: sparseCount,
            rhymeGroupCount: nextGroup,
            lines: resultLines
        )
    }

    private func applySmartBreathCommas() {
        let rawLines = lyricsText.components(separatedBy: .newlines)
        var updatedLines = rawLines
        var changedCount = 0

        for idx in 0..<rawLines.count {
            let trimmed = rawLines[idx].trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || (trimmed.hasPrefix("[") && trimmed.hasSuffix("]")) { continue }
            if trimmed.contains(",") || trimmed.contains(";") || trimmed.contains("—") { continue }

            let totalSyl = countTurkishSyllables(trimmed)
            guard totalSyl >= 10 else { continue }
            let words = trimmed.split(separator: " ").map(String.init)
            guard words.count >= 4 else { continue }

            // Tam nefes cebini (yaklaşık ortadaki heceyi) bul
            let halfTarget = totalSyl / 2
            var acc = 0
            var splitIdx = words.count / 2 - 1
            var bestDist = Int.max
            for wIdx in 1..<(words.count - 1) {
                acc += countTurkishSyllables(words[wIdx - 1])
                let dist = abs(acc - halfTarget)
                if dist < bestDist {
                    bestDist = dist
                    splitIdx = wIdx - 1
                }
            }

            var newWords = words
            let targetWord = newWords[splitIdx]
            if !targetWord.hasSuffix(",") && !targetWord.hasSuffix(".") {
                newWords[splitIdx] = targetWord + ","
                updatedLines[idx] = newWords.joined(separator: " ")
                changedCount += 1
            }
        }

        if changedCount > 0 {
            previousLyricsBackup = lyricsText
            lyricsText = updatedLines.joined(separator: "
")
            feedbackToast = "\(changedCount) satıra doğal nefes virgülü eklendi."
            runProAnalysis()
        } else {
            feedbackToast = "Tüm uzun satırlarda zaten nefes durağı mevcut."
        }
    }

    private func commitLineEdit(rawIndex: Int, newText: String) {
        var rawLines = lyricsText.components(separatedBy: .newlines)
        guard rawIndex >= 0 && rawIndex < rawLines.count else { return }
        previousLyricsBackup = lyricsText
        rawLines[rawIndex] = newText
        lyricsText = rawLines.joined(separator: "
")
        editingLineIndex = nil
        feedbackToast = "Satır güncellendi ve yeniden analiz edildi."
        runProAnalysis()
    }
}

// MARK: - 4. Live Lyrics Timing Calibrator Bar

struct LyricsTimingCalibratorBar: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @Binding var lyricsText: String
    @State private var tapLineIndex: Int = 0

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                shiftButton("-0.5s", delta: -0.5)
                shiftButton("-0.1s", delta: -0.1)
                shiftButton("+0.1s", delta: 0.1)
                shiftButton("+0.5s", delta: 0.5)
            }

            Button {
                stampCurrentLine()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "stopwatch.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("Saniyeye Kilitle (Şu Anki Konum)")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Color.cyan.opacity(0.22))
                .foregroundColor(.cyan)
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.cyan.opacity(0.45), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(8)
        .background(Color.white.opacity(0.04))
        .cornerRadius(12)
    }

    private func shiftButton(_ title: String, delta: TimeInterval) -> some View {
        Button(title) {
            lyricsText = StudioAIEngine.shiftLRC(lyricsText, by: delta)
        }
        .font(.caption.monospacedDigit().weight(.semibold))
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.09))
        .foregroundColor(.white)
        .cornerRadius(8)
        .buttonStyle(.plain)
    }

    private func stampCurrentLine() {
        var lines = lyricsText.components(separatedBy: .newlines)
        guard !lines.isEmpty else { return }
        if tapLineIndex >= lines.count { tapLineIndex = 0 }
        while tapLineIndex < lines.count && lines[tapLineIndex].trimmingCharacters(in: .whitespaces).isEmpty {
            tapLineIndex += 1
        }
        guard tapLineIndex < lines.count else { tapLineIndex = 0; return }

        let stripped = lines[tapLineIndex].replacingOccurrences(
            of: #"^\[\d{1,2}:\d{2}(?:\.\d{1,2})?\]\s*"#,
            with: "",
            options: .regularExpression
        )
        let stamp = AudioEngine.formatLRCTimeDetailed(audioEngine.currentTime)
        lines[tapLineIndex] = "\(stamp) \(stripped)"
        lyricsText = lines.joined(separator: "\n")
        tapLineIndex += 1
    }
}
