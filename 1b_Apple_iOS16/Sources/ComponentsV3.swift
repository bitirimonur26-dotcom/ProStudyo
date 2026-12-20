import SwiftUI
import WebKit
import UIKit

// MARK: - 1. SoundCloud + djay Pro TrackSense Interactive Waveform with Pins & Section Loops

struct InteractiveWaveformView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore

    var peaks: [Float]
    var sections: [SongSection]
    var pins: [WaveformPin]
    var allowDropPin: Bool = true
    var compactMode: Bool = false

    @State private var showPinPrompt: Bool = false
    @State private var pinDraftText: String = ""
    @State private var selectedPin: WaveformPin? = nil

    private var progressRatio: Double {
        guard audioEngine.duration > 0 else { return 0 }
        return max(0, min(1, audioEngine.currentTime / audioEngine.duration))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // TrackSense Section Chips (1-tap A-B loop on section!)
            if !sections.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(sections) { sec in
                            let isLoopingThis = audioEngine.isABLoopEnabled
                                && abs((audioEngine.abLoopStart ?? -1) - sec.startTime) < 0.8
                                && abs((audioEngine.abLoopEnd ?? -1) - sec.endTime) < 0.8
                            Button {
                                if isLoopingThis {
                                    audioEngine.clearABLoop()
                                } else {
                                    audioEngine.applySectionLoop(sec)
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(Color(hex: sec.colorHex))
                                        .frame(width: 7, height: 7)
                                    Text(isLoopingThis ? "🔁 \(sec.label)" : sec.label)
                                        .font(design.font(10.5, weight: .bold))
                                        .foregroundColor(isLoopingThis ? .black : design.textPrimary)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule().fill(isLoopingThis ? Color(hex: sec.colorHex) : design.elevated)
                                )
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                    }
                }
            }

            // Interactive 96-bar Waveform + Section Color Underlay + Clickable Pins
            GeometryReader { geo in
                let bars = peaks.isEmpty ? Array(repeating: Float(0.32), count: 64) : peaks
                let w = max(1, geo.size.width)
                let h = geo.size.height

                ZStack(alignment: .leading) {
                    // Section subtle background bands
                    if audioEngine.duration > 0 {
                        ForEach(sections) { sec in
                            let xStart = CGFloat(sec.startTime / audioEngine.duration) * w
                            let xWidth = max(2, CGFloat((sec.endTime - sec.startTime) / audioEngine.duration) * w)
                            Rectangle()
                                .fill(Color(hex: sec.colorHex).opacity(0.11))
                                .frame(width: xWidth, height: h)
                                .offset(x: xStart)
                        }
                    }

                    // Waveform Bars
                    HStack(alignment: .center, spacing: 1.5) {
                        ForEach(Array(bars.enumerated()), id: \.offset) { idx, amp in
                            let frac = Double(idx) / Double(max(1, bars.count - 1))
                            let isPlayed = frac <= progressRatio
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(isPlayed ? Color(hex: audioEngine.ambientColorHex) : design.textSecondary.opacity(0.32))
                                .frame(maxWidth: .infinity)
                                .frame(height: max(5, CGFloat(amp) * (h - 10)))
                        }
                    }
                    .frame(width: w, height: h)

                    // SoundCloud-style Timestamped Pins
                    if audioEngine.duration > 0 {
                        ForEach(pins) { pin in
                            let xPos = max(6, min(w - 6, CGFloat(pin.time / audioEngine.duration) * w))
                            Button {
                                selectedPin = pin
                                audioEngine.seek(to: pin.time)
                            } label: {
                                VStack(spacing: 1) {
                                    Circle()
                                        .fill(Color(hex: pin.colorHex))
                                        .frame(width: 10, height: 10)
                                        .overlay(Circle().stroke(Color.white, lineWidth: 1.2))
                                    Rectangle()
                                        .fill(Color(hex: pin.colorHex).opacity(0.85))
                                        .frame(width: 1.5, height: h * 0.65)
                                }
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                            .position(x: xPos, y: h * 0.5)
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { val in
                            guard audioEngine.duration > 0 else { return }
                            let ratio = max(0, min(1, val.location.x / w))
                            audioEngine.seek(to: Double(ratio) * audioEngine.duration)
                        }
                )
            }
            .frame(height: compactMode ? 42 : 54)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Instant 1-Tap Pin Dropper (Zero Interruption!) + Scrollable Pin Chips
            if !compactMode || allowDropPin {
                HStack(spacing: 8) {
                    Text("\(pins.count) iğne")
                        .font(design.font(10.5, weight: .bold))
                        .foregroundColor(design.textSecondary)

                    Spacer()

                    if allowDropPin {
                    Button {
                        // Instant 1-tap drop at exact currentTime without pausing or opening keyboard!
                        let dropped = studioManager.addWaveformPin(for: audioEngine.currentSong, at: audioEngine.currentTime)
                        selectedPin = dropped
                    } label: {
                        Label("📌 İğne Bırak (\(AudioEngine.formatTime(audioEngine.currentTime)))", systemImage: "mappin.and.ellipse")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(design.studio))
                    }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                }
            }

            // Tappable Pin Chips (Jump & Edit Later Anytime)
            if !pins.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(pins) { pin in
                            let isSel = selectedPin?.id == pin.id
                            Button {
                                selectedPin = pin
                                audioEngine.seek(to: pin.time)
                            } label: {
                                HStack(spacing: 4) {
                                    Text(AudioEngine.formatTime(pin.time))
                                        .font(design.font(10, weight: .black))
                                        .foregroundColor(isSel ? .black : design.studio)
                                    Text(pin.text)
                                        .font(design.font(10.5, weight: .semibold))
                                        .foregroundColor(isSel ? .black : design.textPrimary)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(isSel ? design.studio : design.elevated))
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                    }
                }
            }

            // Selected Pin Quick Editor (Fill / Edit Note Later Whenever You Want)
            if let activePin = selectedPin, let freshPin = pins.first(where: { $0.id == activePin.id }) {
                HStack(spacing: 6) {
                    Text("📌 \(AudioEngine.formatTime(freshPin.time))")
                        .font(design.font(11, weight: .bold))
                        .foregroundColor(design.studio)
                    if showPinPrompt {
                        TextField("Not, söz veya uyarı yaz...", text: $pinDraftText)
                            .font(design.font(12))
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(design.elevated))
                        Button("Kaydet") {
                            studioManager.updateWaveformPin(for: audioEngine.currentSong, pinId: freshPin.id, newText: pinDraftText)
                            showPinPrompt = false
                            pinDraftText = ""
                        }
                        .font(design.font(11, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(design.cyan))
                        .buttonStyle(TactilePlainButtonStyle())
                    } else {
                        Text(freshPin.text)
                            .font(design.font(11.5, weight: .semibold))
                            .foregroundColor(design.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Button {
                            pinDraftText = freshPin.text.hasPrefix("İğne #") ? "" : freshPin.text
                            showPinPrompt = true
                        } label: {
                            Label("Not Yaz", systemImage: "pencil")
                                .font(design.font(10.5, weight: .bold))
                                .foregroundColor(design.cyan)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(design.cyan.opacity(0.16)))
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button {
                            studioManager.deleteWaveformPin(for: audioEngine.currentSong, pinId: freshPin.id)
                            selectedPin = nil
                            showPinPrompt = false
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.red)
                                .padding(5)
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface.opacity(0.92)))
    }
}

// MARK: - 2. Shared Clean Lyrics Parser + Live Synced Karaoke Lyrics Card

enum KaraokeLyricsParser {
    /// Strictly removes style prompts, section tags ([Intro]/[Verse]/[Nakarat]), pins (📌), warnings (⚠️), tips (💡) so ONLY sung lyrics appear!
    static func isNonLyricLine(_ raw: String) -> Bool {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return true }
        let lower = t.lowercased()
        // Pure bracket tag like [Intro], [Verse 1], [Nakarat], (Beat drops)
        if (t.hasPrefix("[") && t.hasSuffix("]")) || (t.hasPrefix("(") && t.hasSuffix(")")) {
            return true
        }
        // Studio pins, warnings, tips, voice take placeholders, or AI style/prompt metadata
        let forbiddenPrefixes = [
            "📌", "⚠️", "⚠", "💡", "🎙️", "🎙",
            "stil:", "stil promptu:", "style:", "prompt:", "bpm:", "ton:", "key:", "lufs:",
            "exclude:", "negatif:", "[intro]", "[verse", "[nakarat]", "[köprü]", "[outro]", "[chorus]", "[bridge]", "[hook]"
        ]
        for p in forbiddenPrefixes {
            if lower.hasPrefix(p) { return true }
        }
        return false
    }

    static func parseCleanSyncedLines(
        rawText: String,
        fallbackLines: [LyricLine] = [],
        totalDuration: TimeInterval
    ) -> [KaraokeSyncLine] {
        let pattern = #"^\[(\d{1,2}):(\d{2})(?:\.(\d{1,2}))?\]\s*(.*)$"#
        let regex = try? NSRegularExpression(pattern: pattern)

        var temp: [(TimeInterval?, String)] = []
        let trimmedRaw = rawText.trimmingCharacters(in: .whitespacesAndNewlines)

        if !trimmedRaw.isEmpty {
            for line in trimmedRaw.components(separatedBy: .newlines) {
                let cleaned = line.trimmingCharacters(in: .whitespaces)
                guard !cleaned.isEmpty else { continue }
                let ns = cleaned as NSString
                if let m = regex?.firstMatch(in: cleaned, range: NSRange(location: 0, length: ns.length)) {
                    let mm = Double(ns.substring(with: m.range(at: 1))) ?? 0
                    let ss = Double(ns.substring(with: m.range(at: 2))) ?? 0
                    let csStr = m.range(at: 3).location != NSNotFound ? ns.substring(with: m.range(at: 3)) : "0"
                    let cs = Double(csStr) ?? 0
                    let frac = csStr.count == 1 ? (cs / 10.0) : (cs / 100.0)
                    let body = ns.substring(with: m.range(at: 4)).trimmingCharacters(in: .whitespaces)
                    if !isNonLyricLine(body) {
                        temp.append((mm * 60.0 + ss + frac, body))
                    }
                } else if !isNonLyricLine(cleaned) {
                    temp.append((nil, cleaned))
                }
            }
        } else if !fallbackLines.isEmpty {
            for fl in fallbackLines {
                if !isNonLyricLine(fl.text) {
                    temp.append((fl.time, fl.text))
                }
            }
        }

        let hasAnyTimed = temp.contains { $0.0 != nil }
        let safeTotal = max(totalDuration, 30.0)
        var result: [KaraokeSyncLine] = []

        for (i, item) in temp.enumerated() {
            let start: TimeInterval
            let end: TimeInterval
            if let t = item.0 {
                start = t
                if let nextTimed = temp[(i + 1)...].first(where: { $0.0 != nil })?.0 {
                    end = max(start + 0.5, nextTimed)
                } else {
                    end = max(start + 3.5, safeTotal)
                }
            } else if !hasAnyTimed {
                let step = safeTotal / Double(max(1, temp.count))
                start = Double(i) * step
                end = start + step
            } else {
                let prevEnd = result.last?.endTime ?? 0
                start = prevEnd
                end = prevEnd + 2.5
            }
            result.append(KaraokeSyncLine(id: i, startTime: start, endTime: end, text: item.1, isTimed: item.0 != nil))
        }
        return result
    }
}

struct LiveKaraokeLyricsCard: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore

    private var syncedLines: [KaraokeSyncLine] {
        var raw = ""
        if let song = audioEngine.currentSong,
           let note = studioManager.notes.first(where: { $0.linkedSongFileName == song.fileName }),
           !note.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            raw = note.content
        }
        return KaraokeLyricsParser.parseCleanSyncedLines(
            rawText: raw,
            fallbackLines: audioEngine.lyrics,
            totalDuration: audioEngine.duration
        )
    }

    /// Strict synchronization: NEVER advances to next line before current line finishes!
    private var activeIndex: Int? {
        guard !syncedLines.isEmpty else { return nil }
        let t = audioEngine.currentTime
        return syncedLines.lastIndex { t >= $0.startTime }
    }

    private func progressFor(_ line: KaraokeSyncLine) -> CGFloat {
        let t = audioEngine.currentTime
        if t <= line.startTime { return 0 }
        if t >= line.endTime { return 1 }
        return CGFloat(max(0, min(1, (t - line.startTime) / max(0.3, line.endTime - line.startTime))))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Canlı Sözler", systemImage: "drop.fill")
                    .font(design.font(12, weight: .bold))
                    .foregroundColor(design.cyan)
                Spacer()
                Text("Vokal -%\(Int(audioEngine.vocalReductionAmount * 100))")
                    .font(design.font(10.5, weight: .bold))
                    .foregroundColor(design.studio)
            }

            HStack(spacing: 8) {
                Image(systemName: "mic.fill").font(.system(size: 11)).foregroundColor(design.textSecondary)
                Slider(
                    value: Binding(
                        get: { Double(audioEngine.vocalReductionAmount) },
                        set: { audioEngine.setVocalReduction(Float($0)) }
                    ),
                    in: 0...1
                )
                .tint(design.cyan)
                Image(systemName: "mic.slash.fill").font(.system(size: 11)).foregroundColor(design.cyan)
            }

            if syncedLines.isEmpty {
                Spacer()
                Text("Bu şarkıda zamanlı söz yok. StüdyoMod'da 'Söz Tam' ile saniyesine göre çıkarabilirsin.")
                    .font(design.font(12))
                    .foregroundColor(design.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            ForEach(syncedLines) { line in
                                let isActive = (line.id == activeIndex)
                                let isPast = (activeIndex != nil && line.id < activeIndex!)
                                let prog = isActive ? progressFor(line) : (isPast ? 1.0 : 0.0)
                                Button {
                                    audioEngine.seek(to: line.startTime)
                                } label: {
                                    WaterDropKaraokeLineView(
                                        text: line.text,
                                        timestamp: nil,
                                        progress: prog,
                                        isActive: isActive,
                                        isPast: isPast,
                                        fontSize: 16,
                                        aquaColor: design.cyan,
                                        accentColor: design.studio
                                    )
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                                .id(line.id)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .onChange(of: activeIndex) { newIdx in
                        if let i = newIdx {
                            withAnimation(.easeOut(duration: 0.28)) {
                                proxy.scrollTo(i, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.black.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
    }
}

// MARK: - 3. Distinct Bulut AI (Gemini BYOK) Sheet

struct CloudGeminiAISheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var design: DesignStore
    @ObservedObject private var cloudAI = CloudGeminiAIEngine.shared

    let songTitle: String
    let bpm: Int?
    let musicalKey: String
    let currentLyrics: String
    let onInsertResult: (String) -> Void

    @State private var selectedTask: CloudAITask = .rhymeVerse
    @State private var customPrompt: String = ""
    @State private var generatedText: String = ""
    @State private var showKeyEditor: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Distinct Cloud AI Header Badge (Purple-Gold Gradient)
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(LinearGradient(colors: [Color(hex: "#7C3AED"), Color(hex: "#EC4899"), Color(hex: "#FAAE3D")], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 46, height: 46)
                            Image(systemName: "sparkles")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(cloudAI.aiModeTier == .pro ? "Pro AI · Google Gemini" : "Basic AI · Çevrimdışı Motor")
                                .font(design.font(15, weight: .bold))
                                .foregroundColor(design.textPrimary)
                            Text(cloudAI.aiModeTier == .pro
                                 ? (cloudAI.isConfigured ? "Pro Aktif · \(cloudAI.modelName)" : "Pro için Gemini API Anahtarı Gerekli")
                                 : "Anahtarsız, tamamen cihaz içi & ücretsiz")
                                .font(design.font(11.5, weight: .semibold))
                                .foregroundColor(cloudAI.isProActive ? .green : (cloudAI.aiModeTier == .basic ? design.cyan : design.studio))
                        }
                        Spacer()
                        Button {
                            showKeyEditor.toggle()
                        } label: {
                            Image(systemName: "key.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(Color(hex: "#7C3AED")))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))

                    Picker("AI Seviyesi", selection: $cloudAI.aiModeTier) {
                        ForEach(AIModeTier.allCases) { tier in
                            Text(tier.rawValue).tag(tier)
                        }
                    }
                    .pickerStyle(.segmented)

                    if showKeyEditor || (cloudAI.aiModeTier == .pro && !cloudAI.isConfigured) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("GOOGLE AI STUDIO API ANAHTARI (ÜCRETSİZ)")
                                .font(design.font(10.5, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            SecureField("AQ. veya AIza... anahtarını yapıştır", text: $cloudAI.apiKey)
                                .font(design.font(13))
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.elevated))

                            Text("GEMINI MODELİ")
                                .font(design.font(10.5, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(CloudGeminiAIEngine.recommendedModels, id: \.self) { model in
                                        let active = cloudAI.modelName == model
                                        Button {
                                            cloudAI.modelName = model
                                        } label: {
                                            Text(model == "gemini-4-neon" ? "gemini-4-neon (Yüksek)" : model)
                                                .font(design.font(11, weight: .bold))
                                                .foregroundColor(active ? .white : design.textPrimary)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(
                                                    Capsule().fill(active ? Color(hex: "#7C3AED") : design.elevated)
                                                )
                                        }
                                        .buttonStyle(TactilePlainButtonStyle())
                                    }
                                }
                            }

                            Text("Anahtar sadece telefonunda saklanır. Pro AI varsayılanı gemini-4-neon (Yüksek düşünme) olarak ayarlıdır; gerekirse otomatik yedek modele geçer.")
                                .font(design.font(11))
                                .foregroundColor(design.textSecondary)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                    }

                    // Task Chips
                    VStack(alignment: .leading, spacing: 8) {
                        Text("NE ÜRETELİM?")
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(CloudAITask.allCases) { task in
                                Button {
                                    selectedTask = task
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: task.icon).font(.system(size: 13))
                                        Text(task.rawValue)
                                            .font(design.font(11.5, weight: .bold))
                                            .lineLimit(1)
                                    }
                                    .foregroundColor(selectedTask == task ? .white : design.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .padding(.horizontal, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(selectedTask == task ? Color(hex: "#7C3AED") : design.surface)
                                    )
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    if selectedTask == .custom {
                        TextField("Örn: Bu 4'lüğü daha karanlık ve 92 BPM'e uygun hale getir...", text: $customPrompt, axis: .vertical)
                            .lineLimit(2...4)
                            .font(design.font(13))
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                    }

                    // Run Cloud AI Button
                    Button {
                        cloudAI.generateStudioAssistance(
                            task: selectedTask,
                            songTitle: songTitle,
                            bpm: bpm,
                            musicalKey: musicalKey,
                            currentLyrics: currentLyrics,
                            customInstruction: customPrompt
                        ) { res in
                            if case .success(let text) = res {
                                generatedText = text
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if cloudAI.isLoading {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "sparkles")
                            }
                            Text(cloudAI.isLoading ? "AI Üretiyor..." : (cloudAI.aiModeTier == .pro ? "Pro AI ile Üret (Gemini)" : "Basic AI ile Üret (Çevrimdışı)"))
                                .font(design.font(14, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            LinearGradient(colors: [Color(hex: "#7C3AED"), Color(hex: "#EC4899")], startPoint: .leading, endPoint: .trailing)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                    .disabled(cloudAI.isLoading)

                    if let err = cloudAI.lastError {
                        Text("⚠️ \(err)")
                            .font(design.font(12, weight: .semibold))
                            .foregroundColor(design.accent)
                            .padding(11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.accent.opacity(0.14)))
                    }

                    if !generatedText.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(cloudAI.aiModeTier == .pro ? "✨ PRO AI ÖNERİSİ" : "⚡ BASIC AI ÖNERİSİ")
                                .font(design.font(11, weight: .bold))
                                .foregroundColor(Color(hex: "#A855F7"))
                            Text(generatedText)
                                .font(design.font(13.5))
                                .foregroundColor(design.textPrimary)
                                .textSelection(.enabled)
                            HStack(spacing: 10) {
                                Button {
                                    onInsertResult(generatedText)
                                    dismiss()
                                } label: {
                                    Text("+ Sözlere Ekle")
                                        .font(design.font(12.5, weight: .bold))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.studio))
                                }
                                .buttonStyle(TactilePlainButtonStyle())

                                Button {
                                    UIPasteboard.general.string = generatedText
                                } label: {
                                    Text("Kopyala")
                                        .font(design.font(12.5, weight: .bold))
                                        .foregroundColor(design.textPrimary)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 10)
                                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.elevated))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                    }
                }
                .padding(16)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("Bulut AI (Gemini)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 4. Songwriter's Pad-Style Modular Lyric Blocks (Reorderable Cards)

struct ModularLyricBlocksView: View {
    @Binding var blocks: [LyricBlock]
    let onSyncContent: () -> Void
    @EnvironmentObject var design: DesignStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.element.id) { idx, block in
                let sylCount = block.text.components(separatedBy: .newlines)
                    .map { StudioManager.turkishSyllableCount(for: $0) }
                    .reduce(0, +)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Menu {
                            ForEach(LyricSectionType.allCases) { sec in
                                Button(sec.rawValue) {
                                    blocks[idx].sectionType = sec
                                    onSyncContent()
                                }
                            }
                        } label: {
                            Text(block.sectionType.rawValue)
                                .font(design.font(11, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color(hex: block.sectionType.colorHex)))
                        }

                        Text("\(sylCount) hece")
                            .font(design.font(10.5, weight: .semibold))
                            .foregroundColor(design.textSecondary)

                        Spacer()

                        if idx > 0 {
                            Button {
                                blocks.swapAt(idx, idx - 1)
                                onSyncContent()
                            } label: {
                                Image(systemName: "arrow.up.circle.fill").foregroundColor(design.textSecondary)
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                        if idx < blocks.count - 1 {
                            Button {
                                blocks.swapAt(idx, idx + 1)
                                onSyncContent()
                            } label: {
                                Image(systemName: "arrow.down.circle.fill").foregroundColor(design.textSecondary)
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                        Button {
                            let copy = LyricBlock(sectionType: block.sectionType, text: block.text)
                            blocks.insert(copy, at: idx + 1)
                            onSyncContent()
                        } label: {
                            Image(systemName: "plus.square.on.square").foregroundColor(design.studio)
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        if blocks.count > 1 {
                            Button {
                                blocks.remove(at: idx)
                                onSyncContent()
                            } label: {
                                Image(systemName: "trash").foregroundColor(design.accent)
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                    }

                    TextEditor(text: Binding(
                        get: { idx < blocks.count ? blocks[idx].text : "" },
                        set: { newVal in
                            if idx < blocks.count {
                                blocks[idx].text = newVal
                                onSyncContent()
                            }
                        }
                    ))
                    .font(design.font(13.5))
                    .foregroundColor(design.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 74)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(design.elevated.opacity(0.65)))
                }
                .padding(11)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color(hex: block.sectionType.colorHex).opacity(0.35), lineWidth: 1)
                )
            }

            // Quick Add Block Bar
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(LyricSectionType.allCases) { sec in
                        Button {
                            blocks.append(LyricBlock(sectionType: sec, text: ""))
                            onSyncContent()
                        } label: {
                            Text("+ \(sec.rawValue)")
                                .font(design.font(11, weight: .bold))
                                .foregroundColor(Color(hex: sec.colorHex))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color(hex: sec.colorHex).opacity(0.14)))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                }
            }
        }
    }
}

// MARK: - 5. BandLab + Moises Vocal FX, Pitch Shift, Tempo & Metronome Studio Bar

struct VocalFXStudioBar: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    let noteBPM: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                HStack(spacing: 4) {
                    Text("🎛️ Ses, Perde & Vokal FX")
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(design.textPrimary)
                    FeatureInfoButton(
                        title: "Ses, Perde & Vokal FX",
                        detail: "Vokal efektleri (1-Tık Temizleyici, AI Nefes/Gürültü, De-Esser, Double-Track, 1/8 Delay) kaydettiğin vokal kanallarını temizler. Perde ve Hız kaydırıcıları ise çalan şarkının tonunu/temposunu değiştirir; saf ses için 0 yarım ton ve 1.00x'te bırak."
                    )
                }
                Spacer()
                // Smart Metronome Toggle
                Button {
                    audioEngine.toggleMetronome(bpm: noteBPM ?? audioEngine.metronomeBPM)
                } label: {
                    Label(audioEngine.metronomeEnabled ? "Metronom Açık" : "Metronom", systemImage: "metronome.fill")
                        .font(design.font(11, weight: .bold))
                        .foregroundColor(audioEngine.metronomeEnabled ? .black : design.studio)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(audioEngine.metronomeEnabled ? design.studio : design.elevated))
                }
                .buttonStyle(TactilePlainButtonStyle())
            }

            // 1-Tap Voice Cleaner & 4-Beat Count-In Toggles
            HStack(spacing: 8) {
                Button {
                    studioManager.voiceCleanerEnabled.toggle()
                    studioManager.applyVocalFXSettings()
                } label: {
                    Label("1-Tık Temizleyici", systemImage: studioManager.voiceCleanerEnabled ? "checkmark.seal.fill" : "waveform")
                        .font(design.font(11, weight: .bold))
                        .foregroundColor(studioManager.voiceCleanerEnabled ? .black : design.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(studioManager.voiceCleanerEnabled ? design.cyan : design.elevated))
                }
                .buttonStyle(TactilePlainButtonStyle())

                Button {
                    studioManager.countInEnabled.toggle()
                } label: {
                    Label("4 Vuruş Sayım", systemImage: studioManager.countInEnabled ? "timer" : "timer.circle")
                        .font(design.font(11, weight: .bold))
                        .foregroundColor(studioManager.countInEnabled ? .black : design.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(studioManager.countInEnabled ? design.studio : design.elevated))
                }
                .buttonStyle(TactilePlainButtonStyle())
            }

            // Vocal FX Presets
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(VocalFXPreset.allCases) { preset in
                        let sel = studioManager.activeVocalFX == preset
                        Button {
                            studioManager.activeVocalFX = preset
                            studioManager.applyVocalFXSettings()
                        } label: {
                            Text(preset.rawValue)
                                .font(design.font(11, weight: .bold))
                                .foregroundColor(sel ? .white : design.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(sel ? design.accent : design.elevated))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                }
            }

            // Pitch Shift (Semitones) & Tempo Controls
            VStack(spacing: 6) {
                HStack {
                    Text("Perde / Ton: \(Int(audioEngine.pitchSemitones) > 0 ? "+\(Int(audioEngine.pitchSemitones))" : "\(Int(audioEngine.pitchSemitones))") yarım ton")
                        .font(design.font(11.5, weight: .semibold))
                        .foregroundColor(design.textSecondary)
                    Spacer()
                    if audioEngine.pitchSemitones != 0 {
                        Button("Sıfırla") { audioEngine.setPitchSemitones(0) }
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(design.studio)
                            .buttonStyle(TactilePlainButtonStyle())
                    }
                }
                Slider(
                    value: Binding(
                        get: { Double(audioEngine.pitchSemitones) },
                        set: { audioEngine.setPitchSemitones(Float($0)) }
                    ),
                    in: -12...12,
                    step: 1
                )
                .tint(design.cyan)

                HStack {
                    Text(String(format: "Hız (Tempo): %.2fx", audioEngine.playbackRate))
                        .font(design.font(11.5, weight: .semibold))
                        .foregroundColor(design.textSecondary)
                    Spacer()
                    Text("FX Yoğunluk: %\(Int(studioManager.fxBlend * 100))")
                        .font(design.font(11, weight: .semibold))
                        .foregroundColor(design.accent)
                }
                HStack(spacing: 10) {
                    Slider(
                        value: Binding(
                            get: { Double(audioEngine.playbackRate) },
                            set: { audioEngine.setPlaybackRate(Float($0)) }
                        ),
                        in: 0.5...1.5,
                        step: 0.05
                    )
                    .tint(design.studio)

                    Slider(
                        value: Binding(
                            get: { Double(studioManager.fxBlend) },
                            set: {
                                studioManager.fxBlend = Float($0)
                                studioManager.applyVocalFXSettings()
                            }
                        ),
                        in: 0...1
                    )
                    .tint(design.accent)
                }

                // 4 Pro AI Vocal DSP Controls (De-Esser · AI Nefes/Gürültü · Auto-Tune · AI Double-Track)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    Button {
                        studioManager.deEsserEnabled.toggle()
                        studioManager.applyVocalFXSettings()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "waveform.badge.minus")
                            Text("De-Esser (S/Ş)")
                        }
                        .font(design.font(10.5, weight: .bold))
                        .foregroundColor(studioManager.deEsserEnabled ? .black : design.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(studioManager.deEsserEnabled ? design.cyan : design.elevated))
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    Button {
                        studioManager.breathNoiseGateEnabled.toggle()
                        studioManager.applyVocalFXSettings()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                            Text("AI Nefes/Gürültü")
                        }
                        .font(design.font(10.5, weight: .bold))
                        .foregroundColor(studioManager.breathNoiseGateEnabled ? .black : design.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(studioManager.breathNoiseGateEnabled ? design.studio : design.elevated))
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    Button {
                        studioManager.autoTuneEnabled.toggle()
                        studioManager.applyVocalFXSettings()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "tuningfork")
                            Text("Auto-Tune Kilit")
                        }
                        .font(design.font(10.5, weight: .bold))
                        .foregroundColor(studioManager.autoTuneEnabled ? .white : design.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(studioManager.autoTuneEnabled ? design.accent : design.elevated))
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    Button {
                        studioManager.doubleTrackEnabled.toggle()
                        studioManager.applyVocalFXSettings()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "person.2.wave.2.fill")
                            Text("AI Double-Track")
                        }
                        .font(design.font(10.5, weight: .bold))
                        .foregroundColor(studioManager.doubleTrackEnabled ? .white : design.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(studioManager.doubleTrackEnabled ? Color(hex: "#8B5CF6") : design.elevated))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                .padding(.top, 2)

                if studioManager.autoTuneEnabled {
                    HStack(spacing: 8) {
                        Text("Auto-Tune İnce: \(Int(studioManager.autoTuneCents)) cent")
                            .font(design.font(10.5, weight: .semibold))
                            .foregroundColor(design.accent)
                        Slider(
                            value: Binding(
                                get: { Double(studioManager.autoTuneCents) },
                                set: {
                                    studioManager.autoTuneCents = Float($0)
                                    studioManager.applyVocalFXSettings()
                                }
                            ),
                            in: -100...100,
                            step: 5
                        )
                        .tint(design.accent)
                    }
                }

                // AI-Assisted Pro Vocal Tools (Auto-Match Chain · Real BPM-Sync 1/8 Delay · Full Reset)
                HStack(spacing: 6) {
                    Button {
                        let bpmVal = max(60, noteBPM ?? 92)
                        let recommended: VocalFXPreset = bpmVal >= 115 ? .brightStudio : (bpmVal <= 95 ? .darkRap : .wideAtmosphere)
                        studioManager.activeVocalFX = recommended
                        studioManager.voiceCleanerEnabled = true
                        studioManager.breathNoiseGateEnabled = true
                        studioManager.deEsserEnabled = true
                        studioManager.activeSyncBPM = bpmVal
                        studioManager.bpmDelaySyncEnabled = true
                        studioManager.fxBlend = bpmVal <= 95 ? 0.42 : 0.34
                        studioManager.applyVocalFXSettings()
                        studioManager.showStatus("AI Auto-FX: \(recommended.rawValue) + Gate + De-Esser + 1/8 Delay (\(bpmVal) BPM)")
                    } label: {
                        Label("AI Auto-FX", systemImage: "wand.and.stars")
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(design.cyan))
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    let bpmSafe = max(60, noteBPM ?? 92)
                    let eighthMs = Int(round((60000.0 / Double(bpmSafe)) / 2.0))
                    Button {
                        studioManager.activeSyncBPM = bpmSafe
                        studioManager.bpmDelaySyncEnabled.toggle()
                        studioManager.applyVocalFXSettings()
                        studioManager.showStatus(studioManager.bpmDelaySyncEnabled ? "1/8 BPM Delay aktif (\(eighthMs) ms)" : "1/8 BPM Delay kapatıldı")
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: studioManager.bpmDelaySyncEnabled ? "timer.circle.fill" : "timer")
                                .font(.system(size: 10.5, weight: .bold))
                            Text("1/8 Delay: \(eighthMs) ms")
                        }
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(studioManager.bpmDelaySyncEnabled ? .black : design.studio)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(studioManager.bpmDelaySyncEnabled ? design.studio : design.elevated))
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    Spacer()

                    Button {
                        studioManager.resetAllVocalFX()
                        audioEngine.setPitchSemitones(0)
                        audioEngine.setPlaybackRate(1.0)
                        studioManager.showStatus("Tüm vokal FX, perde ve tempo sıfırlandı")
                    } label: {
                        Text("Sıfırla")
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(design.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(design.elevated))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                .padding(.top, 4)
            }
        }
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))
    }
}

// MARK: - 6. Moises Time Travel Snapshots Sheet

struct TimeTravelSnapshotsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    @Binding var note: StudioNote

    var body: some View {
        NavigationStack {
            List {
                if note.snapshots.isEmpty {
                    Text("Henüz kaydedilmiş sürüm yok. StüdyoMod'da 'Sürüm Yedekle' tuşuyla zaman noktası bırakabilirsin.")
                        .font(design.font(13))
                        .foregroundColor(design.textSecondary)
                } else {
                    ForEach(note.snapshots) { snap in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(snap.label)
                                    .font(design.font(14, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                Spacer()
                                Button("Geri Yükle") {
                                    studioManager.restoreSnapshot(snap, for: note.id)
                                    if let fresh = studioManager.notes.first(where: { $0.id == note.id }) {
                                        note = fresh
                                    }
                                    dismiss()
                                }
                                .font(design.font(12, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(design.studio))
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                            Text(snap.content.isEmpty ? "(Boş)" : snap.content)
                                .font(design.font(12))
                                .foregroundColor(design.textSecondary)
                                .lineLimit(3)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Zaman Yolculuğu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}


// MARK: - 7. Live Flowing Waveform Overlay on Album Art / HD Logo (NowPlayingSheet)

struct LiveCoverWaveformOverlay: View {
    @EnvironmentObject var audioEngine: AudioEngine
    let barCount: Int = 38

    private var activePeaks: [CGFloat] {
        let src = audioEngine.currentWaveform
        let totalDenom = Double(barCount + 1)
        var peaks: [CGFloat] = []
        peaks.reserveCapacity(barCount)

        if src.isEmpty || audioEngine.duration <= 0 {
            let speed: Double = audioEngine.isPlaying ? 5.6 : 0.0
            let timeOffset: Double = audioEngine.currentTime * speed
            for i in 0..<barCount {
                let phase: Double = Double(i) * 0.44 + timeOffset
                let edgeAngle: Double = (Double(i + 1) / totalDenom) * Double.pi
                let edgeTaper: Double = sin(edgeAngle)
                let waveVal: Double = 0.22 + 0.72 * abs(sin(phase))
                let shaped: Double = waveVal * (0.45 + 0.55 * edgeTaper)
                peaks.append(CGFloat(max(0.16, min(1.0, shaped))))
            }
            return peaks
        }

        let ratio: Double = max(0.0, min(1.0, audioEngine.currentTime / audioEngine.duration))
        let centerIdx: Int = Int(ratio * Double(src.count - 1))
        let half: Int = barCount / 2
        let isPlaying: Bool = audioEngine.isPlaying
        let curTime: Double = audioEngine.currentTime

        for i in 0..<barCount {
            let idx: Int = max(0, min(src.count - 1, centerIdx - half + i))
            let base: Double = max(0.16, Double(src[idx]))
            let edgeAngle: Double = (Double(i + 1) / totalDenom) * Double.pi
            let edgeTaper: Double = sin(edgeAngle)
            let pulse: Double = isPlaying ? (0.78 + 0.34 * abs(sin(curTime * 6.8 + Double(i) * 0.52))) : 0.52
            let shaped: Double = base * pulse * (0.48 + 0.52 * edgeTaper)
            peaks.append(CGFloat(max(0.16, min(1.0, shaped))))
        }
        return peaks
    }

    var body: some View {
        HStack(alignment: .center, spacing: 3.5) {
            ForEach(Array(activePeaks.enumerated()), id: \.offset) { idx, amp in
                let isCenter = abs(idx - barCount / 2) <= 2
                Capsule(style: .continuous)
                    .fill(isCenter ? Color.white : Color(hex: "#4ED8F2").opacity(0.92))
                    .frame(maxWidth: .infinity)
                    .frame(height: max(6, amp * 38))
                    .shadow(
                        color: (isCenter ? Color.white : Color(hex: "#4ED8F2")).opacity(0.45),
                        radius: isCenter ? 6 : 4,
                        y: 0
                    )
            }
        }
        .frame(height: 40)
        .animation(.easeOut(duration: 0.12), value: audioEngine.currentTime)
    }
}

// MARK: - 8. Quick EQ Mini-Sheet (Opened Directly from NowPlayingSheet)

struct EQQuickSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label("5-Bant Ekolayzır (EQ)", systemImage: "slider.horizontal.3")
                            .font(design.font(14, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { audioEngine.eqEnabled },
                            set: { audioEngine.toggleEQ($0) }
                        ))
                        .labelsHidden()
                        .tint(design.accent)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("AI Cila & Mastering (-14 LUFS)", systemImage: "sparkles")
                                .font(design.font(13.5, weight: .bold))
                                .foregroundColor(design.cyan)
                            Text("Sert tizleri yumuşatır, vokal netliği ve loudness dengesi ekler")
                                .font(design.font(11))
                                .foregroundColor(design.textSecondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { audioEngine.isAIMasterEnabled },
                            set: { audioEngine.setAIMasterEnabled($0) }
                        ))
                        .labelsHidden()
                        .tint(design.cyan)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(AudioEngine.eqPresetList) { preset in
                                let sel = audioEngine.selectedPresetName == preset.name
                                Button {
                                    audioEngine.applyEQPreset(preset)
                                } label: {
                                    Text(preset.name)
                                        .font(design.font(11.5, weight: .bold))
                                        .foregroundColor(sel ? .white : design.textPrimary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 7)
                                        .background(Capsule().fill(sel ? design.accent : design.surface))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    VStack(spacing: 10) {
                        ForEach(0..<5, id: \.self) { idx in
                            HStack {
                                Text("\(Int(AudioEngine.eqFrequencies[idx])) Hz")
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(design.textSecondary)
                                    .frame(width: 54, alignment: .leading)
                                Slider(
                                    value: Binding(
                                        get: { Double(audioEngine.eqGains[idx]) },
                                        set: { audioEngine.setEQBand(index: idx, gain: Float($0)) }
                                    ),
                                    in: -12...12,
                                    step: 1
                                )
                                .tint(design.accent)
                                .disabled(!audioEngine.eqEnabled)
                                Text("\(Int(audioEngine.eqGains[idx])) dB")
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(design.studio)
                                    .frame(width: 44, alignment: .trailing)
                            }
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                }
                .padding(16)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("EQ Ayarları")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 9. 20-Second Speech-to-Lyrics Slice Picker Sheet

struct SpeechSlicePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var design: DesignStore

    let totalDuration: TimeInterval
    let currentTime: TimeInterval
    let onSelectSlice: (TimeInterval) -> Void

    private var slices: [(Int, TimeInterval, TimeInterval)] {
        let dur = max(20.0, totalDuration)
        let count = max(1, Int(ceil(dur / 20.0)))
        return (0..<count).map { i in
            let s = Double(i) * 20.0
            let e = min(dur, s + 20.0)
            return (i + 1, s, e)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        let start = max(0, min(currentTime, max(0, totalDuration - 5)))
                        dismiss()
                        onSelectSlice(start)
                    } label: {
                        HStack {
                            Label("Şu Anki Konumdan +20 sn (\(AudioEngine.formatTime(currentTime)))", systemImage: "waveform.badge.mic")
                                .font(design.font(13.5, weight: .bold))
                                .foregroundColor(design.studio)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(design.studio)
                        }
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }

                Section("20 Saniyelik Aralık Seç") {
                    ForEach(slices, id: \.0) { item in
                        Button {
                            dismiss()
                            onSelectSlice(item.1)
                        } label: {
                            HStack {
                                Text("Bölüm \(item.0)")
                                    .font(design.font(13, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                Spacer()
                                Text("\(AudioEngine.formatTime(item.1)) – \(AudioEngine.formatTime(item.2))")
                                    .font(design.font(12.5, weight: .semibold))
                                    .foregroundColor(design.cyan)
                            }
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                }
            }
            .navigationTitle("Söz Dinle · 20 sn Seç")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 10. Multi-Select Song Picker for Playlists (Tümünü Seç + Çoklu Seçim)

struct MultiSelectPlaylistSongsSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    let playlist: Playlist
    @State private var selectedIds: Set<UUID> = []
    @State private var searchText: String = ""

    private var candidateSongs: [Song] {
        let base = audioEngine.sortedSongs.filter { !playlist.songFileNames.contains($0.fileName) }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return base }
        return base.filter { $0.title.lowercased().contains(q) || $0.artist.lowercased().contains(q) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    TextField("Şarkı ara...", text: $searchText)
                        .font(design.font(13))
                        .padding(9)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.surface))

                    Button {
                        if selectedIds.count == candidateSongs.count {
                            selectedIds.removeAll()
                        } else {
                            selectedIds = Set(candidateSongs.map { $0.id })
                        }
                    } label: {
                        Text(selectedIds.count == candidateSongs.count && !candidateSongs.isEmpty ? "Temizle" : "Tümünü Seç")
                            .font(design.font(11.5, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.studio))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                List {
                    ForEach(candidateSongs) { song in
                        let isSel = selectedIds.contains(song.id)
                        Button {
                            if isSel { selectedIds.remove(song.id) }
                            else { selectedIds.insert(song.id) }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: isSel ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20))
                                    .foregroundColor(isSel ? design.studio : design.textSecondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(song.title)
                                        .font(design.font(13.5, weight: .bold))
                                        .foregroundColor(design.textPrimary)
                                        .lineLimit(1)
                                    Text(song.artist)
                                        .font(design.font(11.5))
                                        .foregroundColor(design.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                }
                .listStyle(.plain)

                Button {
                    let chosen = candidateSongs.filter { selectedIds.contains($0.id) }
                    audioEngine.addSongs(chosen, to: playlist.id)
                    dismiss()
                } label: {
                    Text("Seçilenleri Ekle (\(selectedIds.count))")
                        .font(design.font(14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(selectedIds.isEmpty ? design.elevated : design.accent)
                        )
                }
                .buttonStyle(TactilePlainButtonStyle())
                .disabled(selectedIds.isEmpty)
                .padding(14)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("\(playlist.name) · Şarkı Ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}


// MARK: - 11. Unified Karaoke & Prova View (Synchronized Water-Drop Liquid Sweep + Mid-Side Vocal Reduction)

struct KaraokeSyncLine: Identifiable {
    let id: Int
    let startTime: TimeInterval
    let endTime: TimeInterval
    let text: String
    let isTimed: Bool
}

struct KaraokeProvaView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    let title: String
    let lyricsText: String

    @State private var fontSize: CGFloat = 23

    private var parsedLines: [KaraokeSyncLine] {
        KaraokeLyricsParser.parseCleanSyncedLines(
            rawText: lyricsText,
            fallbackLines: audioEngine.lyrics,
            totalDuration: audioEngine.duration
        )
    }

    private var activeIndex: Int {
        let t = audioEngine.currentTime
        if let idx = parsedLines.lastIndex(where: { t >= $0.startTime }) {
            return idx
        }
        return 0
    }

    private func lineProgress(for line: KaraokeSyncLine) -> CGFloat {
        let t = audioEngine.currentTime
        if t <= line.startTime { return 0 }
        if t >= line.endTime { return 1 }
        let span = max(0.35, line.endTime - line.startTime)
        return CGFloat(max(0, min(1, (t - line.startTime) / span)))
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#080A10"), Color(hex: audioEngine.ambientColorHex).opacity(0.22), Color(hex: "#07080D")],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                HStack {
                    Button { dismiss() } label: {
                        Label("Kapat", systemImage: "xmark")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(design.studio)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.10)))
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    Spacer()

                    VStack(spacing: 1) {
                        Text("🎤 Karaoke · Prova")
                            .font(design.font(13.5, weight: .bold))
                            .foregroundColor(.white)
                        Text(title.isEmpty ? (audioEngine.currentSong?.title ?? "Canlı Akış") : title)
                            .font(design.font(10.5))
                            .foregroundColor(.white.opacity(0.65))
                            .lineLimit(1)
                    }

                    Spacer()

                    Text(AudioEngine.formatTimeWithCentiseconds(audioEngine.currentTime))
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundColor(design.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 10)

                // Synced Water-Drop Karaoke Lyrics Feed
                if parsedLines.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 36))
                            .foregroundColor(design.cyan)
                        Text("Henüz söz eklenmemiş")
                            .font(design.font(16, weight: .bold))
                            .foregroundColor(.white)
                        Text("StüdyoMod'da 'Söz Tam' ile sözleri çıkar veya yaz; burada su damlası efektiyle canlı akar.")
                            .font(design.font(12.5))
                            .foregroundColor(.white.opacity(0.65))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    Spacer()
                } else {
                    ScrollViewReader { proxy in
                        ScrollView(showsIndicators: false) {
                            LazyVStack(alignment: .leading, spacing: 18) {
                                ForEach(parsedLines) { line in
                                    let isActive = line.id == activeIndex
                                    let isPast = line.id < activeIndex
                                    let prog = isActive ? lineProgress(for: line) : (isPast ? 1.0 : 0.0)

                                    Button {
                                        audioEngine.seek(to: line.startTime)
                                    } label: {
                                        WaterDropKaraokeLineView(
                                            text: line.text,
                                            timestamp: line.isTimed ? AudioEngine.formatTime(line.startTime) : nil,
                                            progress: prog,
                                            isActive: isActive,
                                            isPast: isPast,
                                            fontSize: fontSize,
                                            aquaColor: design.cyan,
                                            accentColor: design.studio
                                        )
                                    }
                                    .buttonStyle(TactilePlainButtonStyle())
                                    .id(line.id)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 28)
                        }
                        .onChange(of: activeIndex) { newIdx in
                            withAnimation(.easeInOut(duration: 0.35)) {
                                proxy.scrollTo(newIdx, anchor: .center)
                            }
                        }
                    }
                }

                // Bottom Control Deck: Mid-Side Vocal Reduction + (-5sn · Play/Stop · +5sn) + Font Size
                VStack(spacing: 10) {
                    // Vocal Reduction Bar (Non-muffled Mid-Side)
                    HStack(spacing: 8) {
                        Image(systemName: "mic.slash.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(design.cyan)
                        Text("Vokal Kısma")
                            .font(design.font(11.5, weight: .bold))
                            .foregroundColor(.white)
                        if audioEngine.isPreparingKaraokeTrack {
                            ProgressView().scaleEffect(0.7).tint(design.cyan)
                        }
                        Slider(
                            value: Binding(
                                get: { Double(audioEngine.vocalReductionAmount) },
                                set: { audioEngine.setVocalReduction(Float($0)) }
                            ),
                            in: 0...1
                        )
                        .tint(design.cyan)
                        Text("%\(Int(round(audioEngine.vocalReductionAmount * 100)))")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(design.cyan)
                            .frame(width: 38, alignment: .trailing)
                    }

                    // Transport: -5sn · Play/Stop · +5sn
                    HStack(spacing: 14) {
                        Button { audioEngine.skip(by: -5) } label: {
                            Label("-5 sn", systemImage: "gobackward.5")
                                .font(design.font(13, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(Color.white.opacity(0.14)))
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button { audioEngine.togglePlayPause() } label: {
                            Label(audioEngine.isPlaying ? "Durdur" : "Çal", systemImage: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                                .font(design.font(14, weight: .bold))
                                .foregroundColor(.white)
                                .frame(minWidth: 112)
                                .padding(.vertical, 11)
                                .background(
                                    Capsule().fill(LinearGradient(colors: [design.accent, design.studio], startPoint: .leading, endPoint: .trailing))
                                )
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button { audioEngine.skip(by: 5) } label: {
                            Label("+5 sn", systemImage: "goforward.5")
                                .font(design.font(13, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(Color.white.opacity(0.14)))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }

                    // Font size
                    HStack(spacing: 8) {
                        Text("Yazı")
                            .font(design.font(10.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                        Slider(value: $fontSize, in: 17...34)
                            .tint(design.studio)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Color.black.opacity(0.55).overlay(Rectangle().frame(height: 0.5).foregroundColor(.white.opacity(0.12)), alignment: .top))
            }
        }
        .onAppear { ScreenAwakeManager.shared.acquire(reason: "components_v3_stage") }
        .onDisappear { ScreenAwakeManager.shared.release(reason: "components_v3_stage") }
    }
}

private struct WaterDropKaraokeLineView: View {
    let text: String
    let timestamp: String?
    let progress: CGFloat
    let isActive: Bool
    let isPast: Bool
    let fontSize: CGFloat
    let aquaColor: Color
    let accentColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let ts = timestamp, isActive {
                HStack(spacing: 4) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(aquaColor)
                    Text(ts)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(aquaColor)
                }
            }

            ZStack(alignment: .leading) {
                // Base muted text
                Text(text)
                    .font(.system(size: isActive ? fontSize + 2 : fontSize - 2, weight: isActive ? .heavy : .semibold))
                    .foregroundColor(isPast ? Color.white.opacity(0.52) : Color.white.opacity(0.28))
                    .multilineTextAlignment(.leading)

                // Synchronized Liquid Water-Drop Sweep Overlay
                if isActive {
                    Text(text)
                        .font(.system(size: fontSize + 2, weight: .heavy))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [aquaColor, Color.white, accentColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .multilineTextAlignment(.leading)
                        .mask(
                            GeometryReader { g in
                                let sweepW = max(16, g.size.width * progress)
                                HStack(spacing: 0) {
                                    Rectangle().frame(width: sweepW)
                                    LinearGradient(colors: [.white, .clear], startPoint: .leading, endPoint: .trailing)
                                        .frame(width: 26)
                                    Spacer(minLength: 0)
                                }
                            }
                        )
                        .shadow(color: aquaColor.opacity(0.55), radius: 8, y: 0)
                }
            }

            // Flowing Water-Drop Progress Ribbon right under the active sung line
            if isActive {
                GeometryReader { g in
                    let x = max(8, min(g.size.width - 8, g.size.width * progress))
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.12))
                            .frame(height: 4)
                        Capsule()
                            .fill(LinearGradient(colors: [aquaColor, accentColor], startPoint: .leading, endPoint: .trailing))
                            .frame(width: x, height: 4)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 10, height: 10)
                            .shadow(color: aquaColor, radius: 6)
                            .offset(x: x - 5)
                    }
                }
                .frame(height: 10)
                .padding(.top, 2)
            }
        }
        .padding(.vertical, isActive ? 10 : 3)
        .padding(.horizontal, isActive ? 12 : 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(isActive ? aquaColor.opacity(0.10) : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(isActive ? aquaColor.opacity(0.32) : Color.clear, lineWidth: 1)
                )
        )
        .animation(.linear(duration: 0.14), value: progress)
    }
}

// MARK: - 12. Open Existing Project Picker Sheet (Proje Aç)

struct OpenProjectPickerSheet: View {
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    let onSelect: (StudioNote) -> Void

    var body: some View {
        NavigationStack {
            List {
                if studioManager.notes.isEmpty {
                    Text("Henüz kayıtlı stüdyo projesi yok.")
                        .foregroundColor(design.textSecondary)
                } else {
                    ForEach(studioManager.notes) { item in
                        Button {
                            onSelect(item)
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                Text(item.icon)
                                    .font(.system(size: 20))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title.isEmpty ? "İsimsiz Proje" : item.title)
                                        .font(design.font(14, weight: .bold))
                                        .foregroundColor(design.textPrimary)
                                    Text("\(item.bpm.map { "\($0) BPM" } ?? "—") · \(item.takes.count) ses · \(item.waveformPins.count) iğne")
                                        .font(design.font(11))
                                        .foregroundColor(design.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(design.textSecondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Proje Aç")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 13. Song Emotional Identity AI Sheet (Duygusal Kimlik Analizi)

struct EmotionalIdentitySheet: View {
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    let songTitle: String
    let report: EmotionalIdentityReport

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("🎭 DUYGUSAL KİMLİK ANALİZİ")
                            .font(design.font(11, weight: .black))
                            .foregroundColor(design.cyan)
                        Text(report.archetype)
                            .font(design.font(20, weight: .heavy))
                            .foregroundColor(design.textPrimary)
                        Text("\(songTitle) · \(report.musicalSignature)")
                            .font(design.font(12, weight: .semibold))
                            .foregroundColor(design.textSecondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                    HStack(spacing: 6) {
                        ForEach(report.moodTags, id: \.self) { tag in
                            Text("#\(tag)")
                                .font(design.font(11.5, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(design.studio))
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Psikolojik & Sanatsal Okuma")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(design.studio)
                        Text(report.narrative)
                            .font(design.font(14.5))
                            .foregroundColor(design.textPrimary)
                            .lineSpacing(5)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                }
                .padding(16)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("Duygusal Kimlik AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}



// MARK: - Yeniden Kullanılabilir Özellik Bilgi İkonu (Bilinçli Kullanım Rehberi)

struct FeatureInfoButton: View {
    let title: String
    let detail: String
    var tint: Color = Color(red: 0.22, green: 0.80, blue: 0.92)
    @State private var showInfo: Bool = false

    var body: some View {
        Button {
            showInfo = true
        } label: {
            Image(systemName: "info.circle")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(tint.opacity(0.88))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .alert(title, isPresented: $showInfo) {
            Button("Anladım", role: .cancel) {}
        } message: {
            Text(detail)
        }
    }
}

// MARK: - 14. Public Direct Audio URL Importer & Resmi YouTube Uygulama İçi Oynatıcı

struct YouTubeOfficialEmbedView: UIViewRepresentable {
    let videoID: String

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.isOpaque = false
        wv.backgroundColor = .clear
        wv.scrollView.isScrollEnabled = false
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        let target = "https://www.youtube-nocookie.com/embed/\(videoID)?playsinline=1&rel=0&modestbranding=1"
        if uiView.url?.absoluteString != target, let url = URL(string: target) {
            var req = URLRequest(url: url)
            req.setValue("https://www.youtube-nocookie.com", forHTTPHeaderField: "Referer")
            uiView.load(req)
        }
    }
}

struct DirectAudioURLImportSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    @State private var urlText: String = ""
    @State private var customTitle: String = ""
    @State private var isDownloading: Bool = false
    @State private var feedback: String? = nil

    // Resmi YouTube Uygulama İçi Oynatıcı Durumu
    @State private var activeYouTubeID: String? = nil
    @State private var activeYouTubeTitle: String = ""
    @State private var activeYouTubeAuthor: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Doğrudan ses linkleri (.mp3, .m4a, .wav, .flac), yapay zeka müzik siteleri (musiccreator.ai, openmusic.ai, suno vb.) ve resmi YouTube / YouTube Music bağlantıları desteklenir.")
                        .font(design.font(12.5))
                        .foregroundColor(design.textSecondary)

                    TextField("YouTube, musiccreator.ai veya doğrudan ses linki yapıştır", text: $urlText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .font(design.font(13.5))
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))

                    TextField("Şarkı Adı (isteğe bağlı)", text: $customTitle)
                        .font(design.font(13.5))
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))

                    if let msg = feedback {
                        Text(msg)
                            .font(design.font(12, weight: .semibold))
                            .foregroundColor(design.studio)
                    }

                    Button {
                        fetchDirectAudio()
                    } label: {
                        HStack(spacing: 8) {
                            if isDownloading { ProgressView().tint(.white) }
                            else { Image(systemName: "play.circle.fill") }
                            Text(isDownloading ? "Hazırlanıyor..." : "Linki Aç & Dinle")
                                .font(design.font(14, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.accent))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                    .disabled(isDownloading || urlText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    // Resmi YouTube Gömülü Oynatıcı Kartı (Telif & App Store 5.2.3 Uyumlu)
                    if let ytID = activeYouTubeID {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "play.rectangle.fill")
                                    .foregroundColor(.red)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(activeYouTubeTitle.isEmpty ? "YouTube Oynatıcı" : activeYouTubeTitle)
                                        .font(design.font(13.5, weight: .bold))
                                        .foregroundColor(design.textPrimary)
                                        .lineLimit(2)
                                    if !activeYouTubeAuthor.isEmpty {
                                        Text(activeYouTubeAuthor)
                                            .font(design.font(11.5, weight: .medium))
                                            .foregroundColor(design.textSecondary)
                                    }
                                }
                                Spacer()
                            }

                            YouTubeOfficialEmbedView(videoID: ytID)
                                .frame(height: 215)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(design.border, lineWidth: 1))

                            HStack(spacing: 8) {
                                Button {
                                    let title = customTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                        ? (activeYouTubeTitle.isEmpty ? "YouTube Referans" : activeYouTubeTitle)
                                        : customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                                    var note = studioManager.createNote(title: title, linkedSong: nil)
                                    note.stylePrompt = "YouTube Referans: https://youtu.be/\(ytID)"
                                    studioManager.updateNote(note)
                                    feedback = "Stüdyo Notu oluşturuldu: \(title)"
                                    SystemHaptics.lightTap()
                                } label: {
                                    Label("Stüdyo Notu Oluştur", systemImage: "square.and.pencil")
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(design.cyan, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                if let ytURL = URL(string: "https://youtu.be/\(ytID)") {
                                    Link(destination: ytURL) {
                                        Label("YouTube'da Aç", systemImage: "arrow.up.right.square")
                                            .font(design.font(12, weight: .bold))
                                            .foregroundColor(design.textPrimary)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 10)
                                            .background(design.elevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    }
                                }
                            }
                        }
                        .padding(13)
                        .background(design.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))
                    }
                }
                .padding(16)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("Linkten Şarkı Ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }

    private func fetchDirectAudio() {
        let trimmed = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), (scheme == "https" || scheme == "http") else {
            feedback = "Geçerli bir http/https ses, YouTube veya şarkı paylaşım bağlantısı girin."
            return
        }

        // 1) YouTube / YouTube Music / Shorts bağlantısı mı? -> Resmi gömülü oynatıcı + oEmbed başlık
        if let ytID = SmartAudioLinkResolver.extractYouTubeVideoID(from: trimmed) {
            audioEngine.pause()
            activeYouTubeID = ytID
            isDownloading = true
            feedback = "YouTube resmi oynatıcısı hazırlanıyor..."
            Task { @MainActor in
                if let info = await SmartAudioLinkResolver.fetchYouTubeOEmbedInfo(videoID: ytID) {
                    activeYouTubeTitle = info.title
                    activeYouTubeAuthor = info.author
                    if customTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        customTitle = info.title
                    }
                    feedback = "YouTube oynatıcısı hazır (telif uyumlu uygulama içi akış)."
                } else {
                    activeYouTubeTitle = "YouTube Parçası"
                    activeYouTubeAuthor = "YouTube"
                    feedback = "YouTube oynatıcısı yüklendi."
                }
                isDownloading = false
            }
            return
        }

        // 2) Doğrudan ses / AI müzik sitesi bağlantısı (musiccreator.ai, openmusic.ai, suno vb.)
        activeYouTubeID = nil
        isDownloading = true
        feedback = "Link çözümleniyor (tüm ses formatları & web oynatıcılar)..."

        let preferred = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { @MainActor in
            do {
                let resolved = try await SmartAudioLinkResolver.shared.resolveAndPrepare(urlString: trimmed)
                let finalResolved = preferred.isEmpty ? resolved : ResolvedLinkAudio(
                    localTempURL: resolved.localTempURL,
                    title: preferred,
                    artist: resolved.artist,
                    artwork: resolved.artwork,
                    extractedLyrics: resolved.extractedLyrics,
                    sourceURLString: resolved.sourceURLString
                )
                isDownloading = false
                audioEngine.playTransientLinkAudio(resolved: finalResolved)
                audioEngine.showStatus("🔗 Geçici önbellekten çalınıyor: \(finalResolved.title)")
                dismiss()
            } catch {
                isDownloading = false
                feedback = error.localizedDescription
            }
        }
    }
}
