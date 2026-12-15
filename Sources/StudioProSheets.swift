import SwiftUI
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

// MARK: - 3. Turkish Meter, Breath & Diction Analyzer

struct DictionMeterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var lyricsText: String
    @State var targetBPM: Int = 92
    @State private var report: TurkishDictionReport? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    bpmControl
                    actionButtons
                    if let rep = report {
                        summaryBanner(rep)
                        linesList(rep)
                    }
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.07, blue: 0.10).ignoresSafeArea())
            .navigationTitle("Türkçe Hece & Diksiyon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onAppear { runAnalysis() }
        }
        .preferredColorScheme(.dark)
    }

    private var bpmControl: some View {
        HStack {
            Text("Tempo Kilidi: \(targetBPM) BPM")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white)
            Spacer()
            Stepper("", value: $targetBPM, in: 60...170)
                .labelsHidden()
                .onChange(of: targetBPM) { _ in runAnalysis() }
        }
        .padding(12)
        .background(Color.white.opacity(0.06))
        .cornerRadius(12)
    }

    private var actionButtons: some View {
        HStack(spacing: 10) {
            Button("Analiz Et") { runAnalysis() }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.cyan.opacity(0.25))
                .foregroundColor(.cyan)
                .cornerRadius(10)

            Button("Nefes Virgülü Ekle") {
                if let rep = report {
                    lyricsText = rep.autoBreathText
                    runAnalysis()
                }
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Color.mint.opacity(0.25))
            .foregroundColor(.mint)
            .cornerRadius(10)
        }
    }

    private func summaryBanner(_ rep: TurkishDictionReport) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Akış Skoru: \(rep.overallScore)/100")
                    .font(.headline)
                    .foregroundColor(rep.overallScore >= 80 ? .mint : .orange)
                Text("Bar Başı Hedef: ~\(rep.targetSyllablesPerBar) hece (\(rep.bpm) BPM)")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            Spacer()
        }
        .padding(12)
        .background(Color.white.opacity(0.06))
        .cornerRadius(12)
    }

    private func linesList(_ rep: TurkishDictionReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rep.lines) { item in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Satır \(item.lineNumber) • \(item.syllables)/\(item.targetSyllables) hece")
                            .font(.caption.weight(.bold))
                            .foregroundColor(item.status == "Kusursuz Akış" ? .mint : .orange)
                        Spacer()
                        Text(item.status)
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }
                    Text(item.text)
                        .font(.caption)
                        .foregroundColor(.white)
                    if !item.slurRiskWords.isEmpty {
                        Text("Yutma riski: \(item.slurRiskWords.joined(separator: ", "))")
                            .font(.caption2)
                            .foregroundColor(.yellow)
                    }
                }
                .padding(10)
                .background(Color.white.opacity(0.05))
                .cornerRadius(10)
            }
        }
    }

    private func runAnalysis() {
        report = StudioAIEngine.shared.analyzeTurkishDiction(text: lyricsText, bpm: targetBPM)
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
