import SwiftUI
import UIKit

// MARK: - Shared Icon / Color / Pattern Customizer Sheet (for Listeler & Stüdyo Not)

struct AppearanceCustomizerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var design: DesignStore

    let heading: String
    @State var titleText: String
    @State var selectedIcon: String
    @State var selectedColorHex: String
    @State var selectedPattern: CardPatternStyle
    let onSave: (String, String, String, String) -> Void

    private let icons = ["🎧","🎙️","⭐","🔥","🌙","✍️","🎹","🎸","💿","🏕️","🌊","⚡"]
    private let colors = ["#F55C73","#FAAE3D","#38CCEB","#22C55E","#A855F7","#3B82F6","#EC4899","#F97316"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        CustomBadgeArtView(
                            emoji: selectedIcon,
                            colorHex: selectedColorHex,
                            pattern: selectedPattern,
                            size: 56,
                            cornerRadius: 18
                        )
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Canlı Önizleme")
                                .font(design.font(11, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            Text(titleText.isEmpty ? "Başlıksız" : titleText)
                                .font(design.font(16, weight: .bold))
                                .foregroundColor(design.textPrimary)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))

                    TextField("Başlık...", text: $titleText)
                        .font(design.font(14, weight: .semibold))
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                        .foregroundColor(design.textPrimary)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("İKON SEÇ")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                            ForEach(icons, id: \.self) { ic in
                                Button {
                                    selectedIcon = ic
                                } label: {
                                    Text(ic)
                                        .font(.system(size: 22))
                                        .frame(maxWidth: .infinity, minHeight: 42)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(selectedIcon == ic ? design.studio.opacity(0.24) : design.surface)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .stroke(selectedIcon == ic ? design.studio : design.border, lineWidth: 1.5)
                                        )
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("RENK SEÇ")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        HStack(spacing: 10) {
                            ForEach(colors, id: \.self) { hex in
                                Button {
                                    selectedColorHex = hex
                                } label: {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 32, height: 32)
                                        .overlay(
                                            Circle()
                                                .stroke(Color.white, lineWidth: selectedColorHex == hex ? 3 : 0)
                                        )
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("DESEN SEÇ")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        HStack(spacing: 8) {
                            ForEach(CardPatternStyle.allCases) { pat in
                                Button {
                                    selectedPattern = pat
                                } label: {
                                    Text(pat.rawValue)
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(selectedPattern == pat ? .black : design.textPrimary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .fill(selectedPattern == pat ? design.studio : design.surface)
                                        )
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    Button {
                        onSave(titleText, selectedIcon, selectedColorHex, selectedPattern.rawValue)
                        dismiss()
                    } label: {
                        Text("✓ Kaydet")
                            .font(design.font(15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(colors: [design.accent, design.studio], startPoint: .leading, endPoint: .trailing)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                .padding(16)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle(heading)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                        .buttonStyle(TactilePlainButtonStyle())
                }
            }
        }
    }
}

// MARK: - Read-Only Studio Note Preview Sheet (Ön İzleme -> Düzenle ile StüdyoMod)

struct StudioNotePreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var audioEngine: AudioEngine

    let note: StudioNote
    let onOpenStudioMod: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        CustomBadgeArtView(
                            emoji: note.icon,
                            colorHex: note.colorHex,
                            pattern: CardPatternStyle(rawValue: note.patternRaw) ?? .gradient,
                            size: 50,
                            cornerRadius: 16
                        )
                        VStack(alignment: .leading, spacing: 3) {
                            Text(note.title)
                                .font(design.font(16, weight: .bold))
                                .foregroundColor(design.textPrimary)
                            HStack(spacing: 8) {
                                if let bpm = note.bpm {
                                    Text("\(bpm) BPM")
                                        .font(design.font(11, weight: .bold))
                                        .foregroundColor(design.studio)
                                }
                                if !note.musicalKey.isEmpty {
                                    Text("Ton: \(note.musicalKey)")
                                        .font(design.font(11, weight: .bold))
                                        .foregroundColor(design.cyan)
                                }
                                Text("Salt Okunur Özet")
                                    .font(design.font(11))
                                    .foregroundColor(design.textSecondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))

                    // Lyrics Preview
                    VStack(alignment: .leading, spacing: 8) {
                        Text("📝 SÖZLER & ZAMAN DAMGALARI")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        Text(note.content.isEmpty ? "Henüz söz eklenmemiş." : note.content)
                            .font(design.font(13.5))
                            .foregroundColor(design.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                    }

                    // Voice Takes Preview
                    VStack(alignment: .leading, spacing: 8) {
                        Text("🎙️ SES TASLAKLARI (\(note.takes.count))")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        if note.takes.isEmpty {
                            Text("Kayıtlı ses taslağı yok.")
                                .font(design.font(12.5))
                                .foregroundColor(design.textSecondary)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                        } else {
                            ForEach(note.takes) { take in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(take.title)
                                            .font(design.font(13, weight: .bold))
                                            .foregroundColor(design.textPrimary)
                                        Text(AudioEngine.formatTime(take.duration))
                                            .font(design.font(11))
                                            .foregroundColor(design.textSecondary)
                                    }
                                    Spacer()
                                    Button {
                                        studioManager.togglePlayTake(take, audioEngine: audioEngine)
                                    } label: {
                                        Image(systemName: studioManager.playingTakeId == take.id ? "stop.circle.fill" : "play.circle.fill")
                                            .font(.system(size: 26))
                                            .foregroundColor(design.studio)
                                    }
                                    .buttonStyle(TactilePlainButtonStyle())
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                            }
                        }
                    }

                    // Warnings Preview
                    VStack(alignment: .leading, spacing: 8) {
                        Text("⚠️ UYARILAR & HATIRLATMALAR (\(note.warnings.count))")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        if note.warnings.isEmpty {
                            Text("Kayıtlı uyarı yok.")
                                .font(design.font(12.5))
                                .foregroundColor(design.textSecondary)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                        } else {
                            ForEach(note.warnings, id: \.self) { warn in
                                HStack(spacing: 8) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundColor(design.accent)
                                    Text(warn)
                                        .font(design.font(12.5))
                                        .foregroundColor(design.textPrimary)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.accent.opacity(0.14)))
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("Not Ön İzleme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                        .buttonStyle(TactilePlainButtonStyle())
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            onOpenStudioMod()
                        }
                    } label: {
                        Text("✏️ Düzenle")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(design.studio))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
            }
        }
    }
}

// MARK: - Quick Capture Sheet (Anlık Stüdyo Notu — Şarkı Durmadan)

struct QuickCaptureSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    @State private var capturedTime: TimeInterval = 0
    @State private var mode: Int = 0
    @State private var selectedTag: String? = "[Verse]"
    @State private var noteText: String = ""
    @FocusState private var isFocused: Bool

    private let tags = ["[Intro]", "[Verse]", "[Nakarat]", "[Köprü]", "[Uyarı]"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(audioEngine.currentSong?.title ?? "Genel Karalama")
                            .font(design.font(14, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .lineLimit(1)
                        Text("⏱ Kilitli Süre: \(AudioEngine.formatTime(capturedTime))")
                            .font(design.font(11.5, weight: .bold))
                            .foregroundColor(design.studio)
                    }
                    Spacer()
                    Button { audioEngine.skip(by: -5) } label: {
                        Text("-5s")
                            .font(design.font(12, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.studio, baseSurface: design.elevated, radius: 10)
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    Button { audioEngine.togglePlayPause() } label: {
                        Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.accent, baseSurface: design.accent, radius: 17, isActive: true)
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))

                Picker("Tür", selection: $mode) {
                    Text("Metin Notu").tag(0)
                    Text("Ses Kaydı").tag(1)
                }
                .pickerStyle(.segmented)

                if mode == 0 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(tags, id: \.self) { tag in
                                Button {
                                    selectedTag = (selectedTag == tag) ? nil : tag
                                } label: {
                                    Text(tag)
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(selectedTag == tag ? .black : design.textPrimary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 7)
                                        .background(Capsule().fill(selectedTag == tag ? design.studio : design.elevated))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    TextEditor(text: $noteText)
                        .focused($isFocused)
                        .font(design.font(15))
                        .scrollContentBackground(.hidden)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                        .frame(minHeight: 150)

                    HStack {
                        Text("Türkçe Hece: \(StudioManager.turkishSyllableCount(for: noteText))")
                            .font(design.font(12, weight: .semibold))
                            .foregroundColor(design.textSecondary)
                        Spacer()
                        Button {
                            if selectedTag == "[Uyarı]", let song = audioEngine.currentSong {
                                let n = studioManager.findOrCreateNote(for: song)
                                studioManager.addWarning("[\(AudioEngine.formatTime(capturedTime))] \(noteText)", to: n.id)
                            } else {
                                studioManager.appendQuickText(for: audioEngine.currentSong, at: capturedTime, tag: selectedTag, text: noteText)
                            }
                            dismiss()
                        } label: {
                            Text("✓ Kaydet (\(AudioEngine.formatTime(capturedTime)))")
                                .font(design.font(13.5, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(design.studio))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                        .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } else {
                    VStack(spacing: 18) {
                        Spacer()
                        Text("Beat çalarken tek dokunuşla mırıldan ve \(AudioEngine.formatTime(capturedTime)) anına kaydet.")
                            .font(design.font(13))
                            .foregroundColor(design.textSecondary)
                            .multilineTextAlignment(.center)
                        Button {
                            if studioManager.isRecording {
                                studioManager.stopRecording(audioEngine: audioEngine)
                                dismiss()
                            } else {
                                let liveTapTime = audioEngine.currentTime
                                capturedTime = liveTapTime
                                let target = audioEngine.currentSong.map { studioManager.findOrCreateNote(for: $0) }
                                    ?? studioManager.notes.first
                                    ?? studioManager.createNote(title: "Hızlı Ses Notu")
                                studioManager.startRecording(for: target.id, songTimestamp: liveTapTime, audioEngine: audioEngine)
                            }
                        } label: {
                            ZStack {
                                Circle().fill(design.accent.opacity(0.24)).frame(width: 96, height: 96)
                                Circle().fill(design.accent).frame(width: 74, height: 74)
                                Image(systemName: studioManager.isRecording ? "stop.fill" : "mic.fill")
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                        Text(studioManager.isRecording ? "Kaydediliyor... \(AudioEngine.formatTime(studioManager.recordingDuration))" : "Kayda Başlamak İçin Dokun")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(design.studio)
                        Spacer()
                    }
                }
            }
            .padding(16)
            .background(design.bg.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Anlık Stüdyo Notu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") {
                        if studioManager.isRecording { studioManager.stopRecording(audioEngine: audioEngine) }
                        dismiss()
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Klavyeyi Kapat ✓") { isFocused = false }
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(design.studio)
                }
            }
            .onAppear {
                capturedTime = audioEngine.currentTime
                if mode == 1 {
                    audioEngine.prewarmRecordingSessionIfPermitted()
                } else {
                    isFocused = true
                }
            }
            .onChange(of: mode) { newMode in
                if newMode == 1 {
                    audioEngine.prewarmRecordingSessionIfPermitted()
                } else {
                    audioEngine.restorePlaybackAudioSessionIfIdle()
                }
            }
            .onDisappear {
                audioEngine.restorePlaybackAudioSessionIfIdle()
            }
        }
    }
}

// MARK: - 3. STÜDYOMOD (Full Production + On-Device AI + Karaoke Vocal Reducer + Dual Export)

struct StudioNoteEditorView: View {
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    @State var note: StudioNote
    @State private var aiResult: SongAIAnalysisResult? = nil
    @State private var isAnalyzingAI: Bool = false
    @State private var isTranscribingAI: Bool = false
    @State private var sttProgressText: String? = nil

    @State private var showStylePromptTab: Bool = false
    @State private var showSpeechSlicePicker: Bool = false
    @State private var showSyllableMode: Bool = false
    @State private var useBlockEditor: Bool = false
    @State private var showFlowHints: Bool = false
    @State private var showWarningInput: Bool = false
    @State private var showCloudAISheet: Bool = false
    @State private var showTimeTravelSheet: Bool = false
    @State private var showTeleprompter: Bool = false
    @State private var showBeatPicker: Bool = false
    @State private var showLyricsImportPicker: Bool = false
    @ObservedObject private var cloudAI = CloudGeminiAIEngine.shared
    @State private var showOpenProjectSheet: Bool = false
    @State private var emotionalReport: EmotionalIdentityReport? = nil
    @State private var showPromptEngineerSheet: Bool = false
    @State private var showABCompareSheet: Bool = false
    @State private var showDictionSheet: Bool = false
    @State private var showReelsExportSheet: Bool = false
    @State private var showStemMixerSheet: Bool = false
    @State private var showVocalFXMasterSheet: Bool = false
    @State private var showDJFromStudio: Bool = false
    @State private var studioWorkspaceMode: Int = 0   // 0 = Klasik 10 Kutu, 1 = Pro DAW v5.0 (4 Sekme)

    @State private var newWarningText: String = ""
    @State private var undoStack: [String] = []
    @State private var isSavingBundle: Bool = false
    @State private var isExportingFinal: Bool = false
    @State private var lastExportedURL: URL? = nil
    @State private var shareItem: ExportURLItem? = nil
    @State private var shareBatchItem: ExportBatchItem? = nil
    @State private var showShareFormatDialog: Bool = false // Stable state: ZERO sheet bouncing!
    @FocusState private var isEditorFocused: Bool

    private var linkedSong: Song? {
        guard let fn = note.linkedSongFileName else { return audioEngine.currentSong }
        return audioEngine.songs.first(where: { $0.fileName == fn }) ?? audioEngine.currentSong
    }

    private var flowReport: LyricFlowReport {
        StudioAIEngine.shared.analyzeTurkishLyrics(note.content, bpm: note.bpm)
    }

    private var livePins: [WaveformPin] {
        studioManager.notes.first(where: { $0.id == note.id })?.waveformPins ?? note.waveformPins
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                // =========================================================
                // 1. KUTU: ŞARKI BİLGİSİ (Ad + Teknik Özellik + Stil Promptu)
                // =========================================================
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        TextField("Şarkı / Proje Adı", text: $note.title)
                            .font(design.font(15, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .onChange(of: note.title) { _ in studioManager.updateNote(note) }

                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { showStylePromptTab.toggle() }
                        } label: {
                            Text(showStylePromptTab ? "Stil ▴" : "Stil Promptu ▾")
                                .font(design.font(10.5, weight: .bold))
                                .foregroundColor(note.stylePrompt.isEmpty ? design.textSecondary : .black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(note.stylePrompt.isEmpty ? design.elevated : design.studio))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }

                    HStack(spacing: 6) {
                        compactTechPill(note.bpm.map { "\($0) BPM" } ?? "— BPM", tint: design.studio)
                        compactTechPill(note.musicalKey.isEmpty ? "Ton: —" : note.musicalKey, tint: design.cyan)
                        compactTechPill("\(flowReport.avgSyllables) Hc · \(flowReport.rhymeScheme)", tint: design.accent)
                        if let ai = aiResult {
                            compactTechPill(ai.lufsEstimate, tint: design.textSecondary)
                        }
                        Spacer()
                        Button { showBeatPicker = true } label: {
                            Image(systemName: "music.note.list")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(design.textSecondary)
                                .padding(5)
                                .background(Circle().fill(design.elevated))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }

                    if showStylePromptTab {
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("Stil promptu ekle (ör. 92 BPM dark melancholic boom-bap, dry vocal)...", text: $note.stylePrompt, axis: .vertical)
                                .lineLimit(2...4)
                                .font(design.font(11.5))
                                .foregroundColor(design.textPrimary)
                                .padding(8)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(design.elevated))
                                .onChange(of: note.stylePrompt) { _ in studioManager.updateNote(note) }

                            HStack {
                                Button {
                                    note.stylePrompt = StudioAIEngine.shared.generateStylePrompt(
                                        songTitle: note.title,
                                        bpm: note.bpm ?? aiResult?.bpm,
                                        musicalKey: note.musicalKey.isEmpty ? (aiResult?.estimatedKey ?? "") : note.musicalKey,
                                        lufs: aiResult?.lufsEstimate,
                                        lyrics: note.content
                                    )
                                    studioManager.updateNote(note)
                                    studioManager.showStatus("✨ AI Stil Promptu oluşturuldu ✓")
                                } label: {
                                    Label("AI Stil Promptu Üret", systemImage: "wand.and.stars")
                                        .font(design.font(10.5, weight: .bold))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(design.cyan))
                                }
                                .buttonStyle(TactilePlainButtonStyle())

                                Spacer()

                                if !note.stylePrompt.isEmpty {
                                    Button("Kopyala") {
                                        UIPasteboard.general.string = note.stylePrompt
                                        studioManager.showStatus("Stil promptu kopyalandı ✓")
                                    }
                                    .font(design.font(10.5, weight: .bold))
                                    .foregroundColor(design.studio)
                                    .buttonStyle(TactilePlainButtonStyle())
                                }
                            }
                        }
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                // =========================================================
                // 2. KUTU: AI KUTUSU (4 Tuş Tek Satırda — Kaydırmasız!)
                // =========================================================
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Button { runAudioAIAnalysis() } label: {
                            HStack(spacing: 3) {
                                if isAnalyzingAI { ProgressView().scaleEffect(0.6) }
                                else { Image(systemName: "cpu").font(.system(size: 10, weight: .bold)) }
                                Text("Yerel AI").lineLimit(1).minimumScaleFactor(0.75)
                            }
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(design.cyan))
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button { showCloudAISheet = true } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "sparkles").font(.system(size: 10, weight: .bold))
                                Text(cloudAI.isProActive ? "Pro AI" : "Basic AI").lineLimit(1).minimumScaleFactor(0.75)
                            }
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(LinearGradient(colors: [Color(hex: "#7C3AED"), Color(hex: "#EC4899")], startPoint: .leading, endPoint: .trailing))
                            )
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button { showSpeechSlicePicker = true } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "waveform.badge.mic").font(.system(size: 10, weight: .bold))
                                Text("Söz 20sn").lineLimit(1).minimumScaleFactor(0.75)
                            }
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(design.studio))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                        .disabled(isTranscribingAI)

                        Button { runFullSongTranscription() } label: {
                            HStack(spacing: 3) {
                                if isTranscribingAI { ProgressView().scaleEffect(0.6).tint(.white) }
                                else { Image(systemName: "text.badge.checkmark").font(.system(size: 10, weight: .bold)) }
                                Text("Söz Tam").lineLimit(1).minimumScaleFactor(0.75)
                            }
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(design.accent))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                        .disabled(isTranscribingAI)

                        Button {
                            emotionalReport = StudioAIEngine.shared.analyzeEmotionalIdentity(
                                songTitle: note.title.isEmpty ? (linkedSong?.title ?? "Şarkı") : note.title,
                                bpm: note.bpm ?? aiResult?.bpm,
                                musicalKey: note.musicalKey.isEmpty ? (aiResult?.estimatedKey ?? "") : note.musicalKey,
                                lufs: aiResult?.lufsEstimate,
                                lyrics: note.content
                            )
                        } label: {
                            HStack(spacing: 2) {
                                Image(systemName: "brain.head.profile").font(.system(size: 10, weight: .bold))
                                Text("Kimlik").lineLimit(1).minimumScaleFactor(0.72)
                            }
                            .font(design.font(10, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(hex: "#0EA5E9")))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }

                    if let prog = sttProgressText {
                        Text("🎙️ \(prog)")
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(design.studio)
                    }
                    if audioEngine.countInBeat > 0 {
                        Text("🥁 GERİ SAYIM: \(audioEngine.countInBeat) / 4")
                            .font(design.font(13, weight: .black))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(design.studio))
                    }
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(design.surface))

                // =========================================================
                // 3. KUTU: ŞARKI AKIŞI + CANLI DK:SN.SL + BÖLÜM HIZLI GEÇİŞ
                // =========================================================
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("⏱ \(AudioEngine.formatTimeWithCentiseconds(audioEngine.currentTime))")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundColor(design.studio)
                        Text("/ \(AudioEngine.formatTimeWithCentiseconds(audioEngine.duration))")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(design.textSecondary)
                        Spacer()
                        if audioEngine.isABLoopEnabled {
                            Button("A–B Kapat") { audioEngine.clearABLoop() }
                                .font(design.font(10, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(design.cyan))
                                .buttonStyle(TactilePlainButtonStyle())
                        }
                    }
                    InteractiveWaveformView(
                        peaks: aiResult?.waveformPeaks ?? audioEngine.currentWaveform,
                        sections: aiResult?.sections ?? audioEngine.currentSections,
                        pins: livePins,
                        allowDropPin: false,
                        compactMode: true
                    )
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                // =========================================================
                // 4. KUTU: TÜM MÜDAHALE & KONTROL ARAÇLARI
                // =========================================================
                VStack(spacing: 6) {
                    // Satır 1 (Ön Planda): Şarkı Bölümleri ([Intro]..[Outro]) + Prova (Karaoke)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(["[Intro]", "[Verse]", "[Nakarat]", "[Köprü]", "[Outro]"], id: \.self) { secTag in
                                Button {
                                    pushUndoSnapshot()
                                    let stamp = AudioEngine.formatLRCTimeDetailed(audioEngine.currentTime)
                                    note.content += (note.content.isEmpty ? "" : "\n") + "\(stamp) \(secTag)\n"
                                    studioManager.updateNote(note)
                                } label: {
                                    Text(secTag)
                                        .font(design.font(10.5, weight: .bold))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(design.studio.opacity(0.92)))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                            ctrlPill("Prova", icon: "mic.badge.plus", bg: design.cyan, fg: .black) {
                                showTeleprompter = true
                            }
                        }
                    }

                    // Satır 2: -5sn · Çal/Dur · +5sn · İğne · Ses Kayıt · Uyarı · İpucu · 123 Hece · Blok · Geçmiş · Geri Al · Akış
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ctrlPill("-5sn", icon: "gobackward.5", bg: design.elevated, fg: design.textPrimary) {
                                audioEngine.skip(by: -5)
                            }
                            ctrlPill(audioEngine.isPlaying ? "Dur" : "Çal", icon: audioEngine.isPlaying ? "pause.fill" : "play.fill", bg: design.accent, fg: .white) {
                                if let s = linkedSong {
                                    if audioEngine.currentSong?.id == s.id { audioEngine.togglePlayPause() }
                                    else { audioEngine.playSong(s) }
                                } else {
                                    audioEngine.togglePlayPause()
                                }
                            }
                            ctrlPill("+5sn", icon: "goforward.5", bg: design.elevated, fg: design.textPrimary) {
                                audioEngine.skip(by: 5)
                            }
                            ctrlPill("İğne", icon: "mappin.and.ellipse", bg: design.studio, fg: .black) {
                                let exactTime = audioEngine.currentTime
                                pushUndoSnapshot()
                                _ = studioManager.addWaveformPin(for: linkedSong, at: exactTime, alsoInsertInLyrics: true)
                                if let fresh = studioManager.notes.first(where: { $0.id == note.id }) { note = fresh }
                            }
                            ctrlPill(studioManager.isRecording ? "Durdur \(AudioEngine.formatTime(studioManager.recordingDuration))" : "Ses Kayıt", icon: "mic.fill", bg: studioManager.isRecording ? .red : design.elevated, fg: studioManager.isRecording ? .white : design.accent) {
                                if studioManager.isRecording {
                                    studioManager.stopRecording(audioEngine: audioEngine)
                                    if let fresh = studioManager.notes.first(where: { $0.id == note.id }) { note = fresh }
                                } else {
                                    studioManager.startRecording(for: note.id, songTimestamp: audioEngine.currentTime, bpm: note.bpm, audioEngine: audioEngine)
                                }
                            }
                            ctrlPill("Uyarı", icon: "exclamationmark.triangle.fill", bg: showWarningInput ? design.accent : design.elevated, fg: showWarningInput ? .white : design.studio) {
                                showWarningInput.toggle()
                            }
                            ctrlPill("İpucu", icon: "lightbulb.fill", bg: showFlowHints ? design.cyan : design.elevated, fg: showFlowHints ? .black : design.textPrimary) {
                                showFlowHints.toggle()
                            }
                            ctrlPill("123 Hece", icon: "textformat.123", bg: showSyllableMode ? design.studio : design.elevated, fg: showSyllableMode ? .black : design.textPrimary) {
                                showSyllableMode.toggle()
                            }
                            ctrlPill("Blok", icon: "square.grid.2x2", bg: useBlockEditor ? design.cyan : design.elevated, fg: useBlockEditor ? .black : design.textPrimary) {
                                if !useBlockEditor { note.lyricBlocks = StudioManager.parseBlocks(from: note.content) }
                                else { note.content = StudioManager.compileContent(from: note.lyricBlocks); studioManager.updateNote(note) }
                                useBlockEditor.toggle()
                            }
                            ctrlPill("Geçmiş (\(note.snapshots.count))", icon: "clock.arrow.circlepath", bg: design.elevated, fg: design.textPrimary) {
                                studioManager.saveSnapshot(for: note.id)
                                if let fresh = studioManager.notes.first(where: { $0.id == note.id }) { note = fresh }
                                showTimeTravelSheet = true
                            }
                            ctrlPill("Geri Al", icon: "arrow.uturn.backward", bg: design.elevated, fg: undoStack.isEmpty ? design.textSecondary : design.studio) {
                                if let prev = undoStack.popLast() {
                                    note.content = prev
                                    studioManager.updateNote(note)
                                }
                            }
                            ctrlPill("Akış \(AudioEngine.formatTime(audioEngine.currentTime))", icon: "tag.fill", bg: design.elevated, fg: design.cyan) {
                                pushUndoSnapshot()
                                let stamp = AudioEngine.formatLRCTimeDetailed(audioEngine.currentTime)
                                note.content = StudioAIEngine.mergeTimestampedLyrics(existing: note.content, incoming: "\(stamp) ")
                                studioManager.updateNote(note)
                            }
                        }
                    }

                    if showWarningInput {
                        HStack(spacing: 6) {
                            TextField("Uyarı ekle (ör. 01:15.20 bası kıs)...", text: $newWarningText)
                                .font(design.font(12))
                                .padding(7)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(design.elevated))
                            Button("Ekle") {
                                let w = newWarningText.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !w.isEmpty else { return }
                                note.warnings.append("\(AudioEngine.formatLRCTimeDetailed(audioEngine.currentTime)) \(w)")
                                studioManager.updateNote(note)
                                newWarningText = ""
                                showWarningInput = false
                            }
                            .font(design.font(11.5, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(design.studio))
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                    }

                    if showFlowHints {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(flowReport.flowHints, id: \.self) { h in
                                Text("💡 \(h)").font(design.font(11)).foregroundColor(design.textSecondary)
                            }
                            if !flowReport.rhymeSuggestions.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 5) {
                                        Text("Kafiye:").font(design.font(10.5, weight: .bold)).foregroundColor(design.studio)
                                        ForEach(flowReport.rhymeSuggestions, id: \.self) { word in
                                            Button(word) {
                                                pushUndoSnapshot()
                                                note.content += (note.content.hasSuffix(" ") || note.content.isEmpty ? "" : " ") + word
                                                studioManager.updateNote(note)
                                            }
                                            .font(design.font(10.5, weight: .semibold))
                                            .foregroundColor(design.textPrimary)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(design.elevated))
                                            .buttonStyle(TactilePlainButtonStyle())
                                        }
                                    }
                                }
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(design.elevated.opacity(0.6)))
                    }
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(design.surface))

                // =========================================================
                // STÜDYOMOD v5.0 ÇALIŞMA MODU SEÇİCİ (Pro DAW 4 Sekme | Klasik 10 Kutu)
                // =========================================================
                Picker("StüdyoMod Görünümü", selection: $studioWorkspaceMode) {
                    Text("Klasik 10 Kutu").tag(0)
                    Text("Pro DAW v5.0 (4 Sekme)").tag(1)
                }
                .pickerStyle(.segmented)

                if studioWorkspaceMode == 1 {
                    StudioModV5CommandHub(
                        lyricsText: $note.content,
                        songTitle: linkedSong?.title ?? note.title,
                        bpm: note.bpm ?? cloudAI.defaultStudioBPM,
                        musicalKey: note.musicalKey,
                        onOpenPromptSheet: { showPromptEngineerSheet = true },
                        onOpenReelsSheet: { showReelsExportSheet = true },
                        onOpenVocalFXMaster: { showVocalFXMasterSheet = true },
                        onOpenABCompare: { showABCompareSheet = true }
                    )
                }

                // =========================================================
                // 5. KUTU: SÖZ & YAPIM EDİTÖRÜ (Açılışta iPhone 16'da Direkt Görünür!)
                // =========================================================
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text("📝 Söz & Yapım Editörü")
                            .font(design.font(12, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        Spacer()
                        Button("📥 İçe Aktar") { showLyricsImportPicker = true }
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(design.cyan)
                            .buttonStyle(TactilePlainButtonStyle())
                        Button("📤 Dışa Aktar") {
                            if let txtURL = studioManager.exportNoteAsTXTFile(note) {
                                shareItem = ExportURLItem(url: txtURL)
                                studioManager.showStatus("Sözler dışa aktarıldı ✓")
                            }
                        }
                        .font(design.font(10.5, weight: .bold))
                        .foregroundColor(design.studio)
                        .buttonStyle(TactilePlainButtonStyle())
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ctrlPill("AI Prompt", icon: "wand.and.stars", bg: design.cyan.opacity(0.18), fg: design.cyan) {
                                showPromptEngineerSheet = true
                            }
                            ctrlPill("A/B Kıyasla", icon: "waveform.path.ecg", bg: design.accent.opacity(0.18), fg: design.accent) {
                                showABCompareSheet = true
                            }
                            ctrlPill("Hece & Diksiyon", icon: "textformat.abc", bg: design.studio.opacity(0.18), fg: design.studio) {
                                showDictionSheet = true
                            }
                            ctrlPill("Reels 9:16", icon: "film.stack", bg: Color.pink.opacity(0.20), fg: .pink) {
                                showReelsExportSheet = true
                            }
                            ctrlPill("Ses Ayır", icon: "slider.vertical.3", bg: Color.purple.opacity(0.22), fg: .purple) {
                                showStemMixerSheet = true
                            }
                            ctrlPill("Vokal FX & Master", icon: "mic.and.signal.meter", bg: Color.green.opacity(0.20), fg: .green) {
                                showVocalFXMasterSheet = true
                            }
                            ctrlPill("DJ Modu", icon: "dial.high.fill", bg: Color.orange.opacity(0.22), fg: .orange) {
                                showDJFromStudio = true
                            }
                        }
                    }

                    LyricsTimingCalibratorBar(lyricsText: $note.content)

                    if showSyllableMode {
                        TurkishSyllableRhymeView(text: note.content)
                    } else if useBlockEditor {
                        ModularLyricBlocksView(blocks: $note.lyricBlocks) {
                            note.content = StudioManager.compileContent(from: note.lyricBlocks)
                            studioManager.updateNote(note)
                        }
                    } else {
                        TextEditor(text: $note.content)
                            .focused($isEditorFocused)
                            .font(design.font(14))
                            .scrollContentBackground(.hidden)
                            .padding(10)
                            .frame(minHeight: 210)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.elevated.opacity(0.55)))
                            .onChange(of: note.content) { _ in studioManager.updateNote(note) }
                    }

                    if !note.warnings.isEmpty {
                        VStack(alignment: .leading, spacing: 3) {
                            ForEach(note.warnings, id: \.self) { w in
                                Text("⚠️ \(w)")
                                    .font(design.font(11))
                                    .foregroundColor(design.accent)
                            }
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                Group {
                // =========================================================
                // 6. KUTU: VOKAL KISMA (KARAOKE MODU)
                // =========================================================
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("🎤 Vokal Kısma (Net Mid-Side)")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        if audioEngine.isPreparingKaraokeTrack {
                            ProgressView().scaleEffect(0.75).tint(design.cyan)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { audioEngine.vocalReductionAmount > 0.01 },
                            set: { audioEngine.setVocalReduction($0 ? 0.80 : 0.0) }
                        ))
                        .labelsHidden()
                        .tint(design.cyan)
                    }
                    HStack(spacing: 8) {
                        Slider(
                            value: Binding(
                                get: { Double(audioEngine.vocalReductionAmount) },
                                set: { audioEngine.setVocalReduction(Float($0)) }
                            ),
                            in: 0...1
                        )
                        .tint(design.cyan)
                        Text("%\(Int(round(audioEngine.vocalReductionAmount * 100)))")
                            .font(design.font(12, weight: .bold))
                            .foregroundColor(design.cyan)
                            .frame(width: 40, alignment: .trailing)
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(design.cyan.opacity(0.10))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.cyan.opacity(0.30), lineWidth: 1))
                )

                // =========================================================
                // 7. KUTU: SES, PERDE & VOKAL FX + SESLİ TASLAKLAR (COMPING)
                // =========================================================
                VocalFXStudioBar(noteBPM: note.bpm)

                if !note.takes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("🎙️ Sesli Taslaklar & Comping (\(note.takes.count))")
                            .font(design.font(12.5, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        ForEach(note.takes) { take in
                            HStack(spacing: 10) {
                                Button {
                                    studioManager.toggleTakeCompSelection(take.id, in: note.id)
                                    if let fresh = studioManager.notes.first(where: { $0.id == note.id }) { note = fresh }
                                } label: {
                                    Image(systemName: take.isSelectedForComp ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 20))
                                        .foregroundColor(take.isSelectedForComp ? .green : design.textSecondary)
                                }
                                .buttonStyle(TactilePlainButtonStyle())

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(take.title)
                                        .font(design.font(12.5, weight: .bold))
                                        .foregroundColor(design.textPrimary)
                                    Text("\(take.laneName) · \(AudioEngine.formatTime(take.duration)) · \(take.vocalPresetRaw)")
                                        .font(design.font(10.5))
                                        .foregroundColor(design.textSecondary)
                                }
                                Spacer()
                                Button {
                                    studioManager.togglePlayTake(take, audioEngine: audioEngine)
                                } label: {
                                    Image(systemName: studioManager.playingTakeId == take.id ? "stop.circle.fill" : "play.circle.fill")
                                        .font(.system(size: 24))
                                        .foregroundColor(design.studio)
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                            .padding(9)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.elevated))
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                }

                // =========================================================
                // 8. KUTU: KAYDET (Düzenleme Klasörüne — Sessiz, Sıfır Sekme Hatası)
                // =========================================================
                Button { saveToDuzenlemeSilently() } label: {
                    HStack(spacing: 8) {
                        if isSavingBundle { ProgressView().tint(.black) }
                        else { Image(systemName: "square.and.arrow.down.fill") }
                        Text("8. Kaydet (ProStudyoMod/Düzenleme)")
                            .font(design.font(13.5, weight: .bold))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.studio))
                }
                .buttonStyle(TactilePlainButtonStyle())
                .disabled(isSavingBundle)

                // =========================================================
                // 9. KUTU: DIŞARI AKTAR (Tamamlandı -> ProStudyoMod/Şarkılar)
                // =========================================================
                Button { exportFinalToSarkilarSilently() } label: {
                    HStack(spacing: 8) {
                        if isExportingFinal { ProgressView().tint(.white) }
                        else { Image(systemName: "checkmark.seal.fill") }
                        Text("9. Dışarı Aktar (ProStudyoMod/Şarkılar · Kayıpsız)")
                            .font(design.font(13.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(
                        LinearGradient(colors: [design.accent, Color(hex: "#22C55E")], startPoint: .leading, endPoint: .trailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(TactilePlainButtonStyle())
                .disabled(isExportingFinal)

                // =========================================================
                // 10. KUTU: PAYLAŞ (Kararlı ShareSheet — Zıplama Yok!)
                // =========================================================
                Button { showShareFormatDialog = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                        Text("10. Paylaş (Ses / Söz / .lrc)")
                            .font(design.font(13.5, weight: .bold))
                    }
                    .foregroundColor(design.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))
                }
                .buttonStyle(TactilePlainButtonStyle())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .padding(.bottom, 28)
        }
        .background(design.bg.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("StüdyoMod v4.0")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button {
                        let fresh = studioManager.createNote(title: "Yeni Proje", linkedSong: nil)
                        note = fresh
                        undoStack.removeAll()
                        aiResult = nil
                        studioManager.showStatus("Yeni boş proje açıldı ✓")
                    } label: {
                        Label("Yeni Proje", systemImage: "doc.badge.plus")
                    }

                    Button {
                        showOpenProjectSheet = true
                    } label: {
                        Label("Proje Aç", systemImage: "folder")
                    }

                    Divider()

                    Button(role: .destructive) {
                        studioManager.saveSnapshot(for: note.id, customLabel: "Sıfırlama Öncesi")
                        pushUndoSnapshot()
                        note.content = ""
                        note.warnings = []
                        note.stylePrompt = ""
                        note.lyricBlocks = []
                        studioManager.updateNote(note)
                        studioManager.showStatus("Değişiklikler sıfırlandı (Geçmişte yedeklendi)")
                    } label: {
                        Label("Değişiklikleri Sıfırla", systemImage: "arrow.counterclockwise")
                    }

                    Button(role: .destructive) {
                        note.waveformPins = []
                        studioManager.updateNote(note)
                        studioManager.showStatus("Tüm iğneler sıfırlandı")
                    } label: {
                        Label("İğneleri Sıfırla", systemImage: "mappin.slash")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.below.rectangle")
                        Text("Proje ▾")
                    }
                    .font(design.font(12, weight: .bold))
                    .foregroundColor(design.studio)
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Klavyeyi Kapat ✓") { isEditorFocused = false }
                    .font(design.font(13, weight: .bold))
                    .foregroundColor(design.studio)
            }
        }
        .fullScreenCover(isPresented: $showTeleprompter) {
            KaraokeProvaView(title: note.title, lyricsText: note.content)
        }
        .sheet(isPresented: $showOpenProjectSheet) {
            OpenProjectPickerSheet { chosen in
                note = chosen
                undoStack.removeAll()
                studioManager.showStatus("Açıldı: \(chosen.title)")
            }
        }
        .sheet(item: $emotionalReport) { rep in
            EmotionalIdentitySheet(songTitle: note.title.isEmpty ? "Şarkı" : note.title, report: rep)
        }
        .sheet(isPresented: $showBeatPicker) {
            BeatPickerSheet(note: $note)
        }
        .sheet(isPresented: $showSpeechSlicePicker) {
            SpeechSlicePickerSheet(
                totalDuration: max(audioEngine.duration, linkedSong?.duration ?? 60),
                currentTime: audioEngine.currentTime
            ) { startSec in
                runSliceTranscription(start: startSec)
            }
        }
        .sheet(isPresented: $showCloudAISheet) {
            CloudGeminiAISheet(
                songTitle: note.title,
                bpm: note.bpm,
                musicalKey: note.musicalKey,
                currentLyrics: note.content
            ) { aiText in
                pushUndoSnapshot()
                studioManager.saveSnapshot(for: note.id, customLabel: "Bulut AI Öncesi")
                note.content = note.content.isEmpty ? aiText : (note.content + "\n\n" + aiText)
                note.lyricBlocks = StudioManager.parseBlocks(from: note.content)
                studioManager.updateNote(note)
            }
        }
        .sheet(isPresented: $showTimeTravelSheet) {
            TimeTravelSnapshotsSheet(note: $note)
        }
        .sheet(isPresented: $showLyricsImportPicker) {
            ExternalLyricsPickerSheet { imported in
                pushUndoSnapshot()
                note.content = StudioAIEngine.mergeTimestampedLyrics(existing: note.content, incoming: imported)
                studioManager.updateNote(note)
            }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: [item.url])
        }
        .sheet(item: $shareBatchItem) { batch in
            ShareSheet(items: batch.urls)
        }
        .confirmationDialog("Dışa Aktarma & Paylaşım Formatı", isPresented: $showShareFormatDialog, titleVisibility: .visible) {
            Button("Sadece Sözler (.txt)") {
                if let txtURL = buildCleanLyricsTXTFile() {
                    shareItem = ExportURLItem(url: txtURL)
                } else {
                    studioManager.showStatus("Paylaşılacak söz bulunamadı.")
                }
            }
            Button("Senkronlu Sözler (.lrc)") {
                if let lrcURL = buildSyncedLRCFile() {
                    shareItem = ExportURLItem(url: lrcURL)
                } else {
                    studioManager.showStatus("LRC oluşturulacak söz bulunamadı.")
                }
            }
            Button("Sadece Ses Dosyası (.wav / .m4a)") {
                if let audioURL = resolveShareableAudioURL() {
                    shareItem = ExportURLItem(url: audioURL)
                } else {
                    studioManager.showStatus("Bağlı veya dışa aktarılmış ses dosyası yok.")
                }
            }
            Button("Tam Paket (Ses + .txt + .lrc)") {
                var urls: [URL] = []
                if let audioURL = resolveShareableAudioURL() { urls.append(audioURL) }
                if let txtURL = buildCleanLyricsTXTFile() { urls.append(txtURL) }
                if let lrcURL = buildSyncedLRCFile() { urls.append(lrcURL) }
                if !urls.isEmpty {
                    shareBatchItem = ExportBatchItem(urls: urls)
                } else {
                    studioManager.showStatus("Paylaşılacak içerik bulunamadı.")
                }
            }
            Button("İptal", role: .cancel) {}
        } message: {
            Text("İhtiyacına uygun dosya formatını seç: sözler .txt, zaman damgalı sözler .lrc, ses ise orijinal ses uzantısıyla paylaşılır.")
        }
        .sheet(isPresented: $showPromptEngineerSheet) {
            PromptEngineerSheet(lyricsText: $note.content)
        }
        .sheet(isPresented: $showABCompareSheet) {
            ABVersionCompareSheet()
        }
        .sheet(isPresented: $showDictionSheet) {
            DictionMeterSheet(lyricsText: $note.content, targetBPM: note.bpm ?? cloudAI.defaultStudioBPM)
        }
        .sheet(isPresented: $showReelsExportSheet) {
            ReelsExportSheet(lyricsText: note.content)
        }
        .sheet(isPresented: $showStemMixerSheet) {
            StemMixerSheet()
        }
        .sheet(isPresented: $showVocalFXMasterSheet) {
            VocalFXMasterSheet()
        }
        .sheet(isPresented: $showDJFromStudio) {
            DJMixerSheet()
        }
        .onChange(of: studioManager.notes) { updatedList in
            if let fresh = updatedList.first(where: { $0.id == note.id }) {
                if fresh.content != note.content { note.content = fresh.content }
                if fresh.takes != note.takes { note.takes = fresh.takes }
                if fresh.waveformPins != note.waveformPins { note.waveformPins = fresh.waveformPins }
            }
        }
        .onDisappear {
            studioManager.updateNote(note)
        }
    }

    private func compactTechPill(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(design.font(10.5, weight: .bold))
            .foregroundColor(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(design.elevated))
    }

    private func ctrlPill(_ title: String, icon: String, bg: Color, fg: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 11, weight: .bold))
                Text(title).font(design.font(10.5, weight: .bold))
            }
            .foregroundColor(fg)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(Capsule().fill(bg))
        }
        .buttonStyle(TactilePlainButtonStyle())
    }

    private func pushUndoSnapshot() {
        undoStack.append(note.content)
        if undoStack.count > 20 { undoStack.removeFirst() }
    }

    private func runAudioAIAnalysis() {
        guard let song = linkedSong else {
            studioManager.showStatus("Analiz için önce bir şarkı veya beat bağla")
            return
        }
        let url = song.fileURL
        let accessed = song.isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
        isAnalyzingAI = true
        StudioAIEngine.shared.analyzeAudio(url: url) { result in
            if accessed { url.stopAccessingSecurityScopedResource() }
            isAnalyzingAI = false
            aiResult = result
            note.bpm = result.bpm
            if note.musicalKey.isEmpty { note.musicalKey = result.estimatedKey }
            for w in result.warnings where !note.warnings.contains(w) { note.warnings.append(w) }
            studioManager.updateNote(note)
            studioManager.showStatus("Yerel AI: \(result.bpm) BPM · \(result.estimatedKey)")
        }
    }

    private func runSliceTranscription(start: TimeInterval) {
        guard let song = linkedSong else {
            studioManager.showStatus("Söz dinlemek için önce bir şarkı bağla")
            return
        }
        let url = song.fileURL
        let accessed = song.isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
        isTranscribingAI = true
        sttProgressText = "Dinleniyor: \(AudioEngine.formatTime(start))–\(AudioEngine.formatTime(start + 20))..."
        StudioAIEngine.shared.transcribeTurkishSlice(url: url, startTime: start, sliceDuration: 20.0) { res in
            if accessed { url.stopAccessingSecurityScopedResource() }
            isTranscribingAI = false
            sttProgressText = nil
            switch res {
            case .success(let text):
                pushUndoSnapshot()
                note.content = StudioAIEngine.mergeTimestampedLyrics(existing: note.content, incoming: text)
                studioManager.updateNote(note)
                studioManager.showStatus("20sn sözler saniyesine göre yerleştirildi ✓")
            case .failure(let err):
                studioManager.showStatus(err.localizedDescription)
            }
        }
    }

    private func runFullSongTranscription() {
        guard let song = linkedSong else {
            studioManager.showStatus("Söz dinlemek için önce bir şarkı bağla")
            return
        }
        let url = song.fileURL
        let accessed = song.isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
        let totalDur = max(audioEngine.duration, song.duration, 20.0)
        isTranscribingAI = true
        StudioAIEngine.shared.extractAccurateTimestampedLyrics(
            url: url,
            totalDuration: totalDur,
            preferCloudGemini: CloudGeminiAIEngine.shared.isProActive,
            onStatus: { statusMsg in
                sttProgressText = statusMsg
            },
            completion: { res in
                if accessed { url.stopAccessingSecurityScopedResource() }
                isTranscribingAI = false
                sttProgressText = nil
                switch res {
                case .success(let text):
                    pushUndoSnapshot()
                    note.content = StudioAIEngine.mergeTimestampedLyrics(existing: note.content, incoming: text)
                    studioManager.updateNote(note)
                    studioManager.showStatus("Dakika:Saniye tam senkronlu sözler çıkarıldı ✓")
                case .failure(let err):
                    studioManager.showStatus(err.localizedDescription)
                }
            }
        )
    }

    private func saveToDuzenlemeSilently() {
        isSavingBundle = true
        studioManager.updateNote(note)
        let scoped = linkedSong?.fileURL
        let accessed = (linkedSong?.isExternalInPlace == true) ? (scoped?.startAccessingSecurityScopedResource() ?? false) : false
        ProStudyoFolderManager.shared.saveEditedSongBundle(
            songTitle: note.title,
            sourceAudioURL: scoped,
            lyricsText: note.content,
            warnings: note.warnings,
            voiceTakes: note.takes.filter { $0.isSelectedForComp }.map { (url: $0.fileURL, startOffset: $0.timestampInSong ?? 0) }
        ) { result in
            if accessed { scoped?.stopAccessingSecurityScopedResource() }
            isSavingBundle = false
            switch result {
            case .success(let url):
                lastExportedURL = url
                studioManager.showStatus("💾 Düzenleme klasörüne kaydedildi ✓")
            case .failure(let err):
                studioManager.showStatus("Kayıt hatası: \(err.localizedDescription)")
            }
        }
    }

    private func exportFinalToSarkilarSilently() {
        isExportingFinal = true
        studioManager.updateNote(note)
        let scoped = linkedSong?.fileURL
        let accessed = (linkedSong?.isExternalInPlace == true) ? (scoped?.startAccessingSecurityScopedResource() ?? false) : false
        ProStudyoFolderManager.shared.exportFinalSongToSarkilar(
            songTitle: note.title,
            sourceAudioURL: scoped,
            lyricsText: note.content,
            warnings: note.warnings,
            voiceTakes: note.takes.filter { $0.isSelectedForComp }.map { (url: $0.fileURL, startOffset: $0.timestampInSong ?? 0) }
        ) { result in
            if accessed { scoped?.stopAccessingSecurityScopedResource() }
            isExportingFinal = false
            switch result {
            case .success(let url):
                lastExportedURL = url
                audioEngine.refreshLibrary()
                studioManager.showStatus("🏁 ProStudyoMod/Şarkılar'a aktarıldı ✓")
            case .failure(let err):
                studioManager.showStatus("Dışa aktarma hatası: \(err.localizedDescription)")
            }
        }
    }

    private func openStableShareSheet() {
        showShareFormatDialog = true
    }

    private func sanitizedFileBaseName() -> String {
        let raw = note.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleaned = raw
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "_")
        return cleaned.isEmpty ? "ProStudyo_Soz" : String(cleaned.prefix(40))
    }

    private func buildCleanLyricsTXTFile() -> URL? {
        let trimmed = note.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyoExports", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(sanitizedFileBaseName())_Sozler.txt")
        var body = "\(note.title)\n"
        if let bpm = note.bpm { body += "BPM: \(bpm) | Ton: \(note.musicalKey)\n" }
        body += "\n\(trimmed)\n"
        do {
            try body.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return studioManager.exportNoteAsTXTFile(note)
        }
    }

    private func buildSyncedLRCFile() -> URL? {
        let trimmed = note.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyoExports", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(sanitizedFileBaseName()).lrc")

        let hasTimestamps = trimmed.range(of: #"\[\d{2}:\d{2}\.\d{2}\]"#, options: .regularExpression) != nil
        var lrc = "[ti:\(note.title)]\n[ar:ProStüdyo]\n"
        if hasTimestamps {
            lrc += trimmed + "\n"
        } else {
            let lines = trimmed.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            for (idx, line) in lines.enumerated() {
                let sec = idx * 3
                lrc += String(format: "[%02d:%02d.00] %@\n", sec / 60, sec % 60, line)
            }
        }
        do {
            try lrc.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    private func resolveShareableAudioURL() -> URL? {
        if let exported = lastExportedURL, FileManager.default.fileExists(atPath: exported.path) {
            return exported
        }
        if let linkedName = note.linkedSongFileName,
           let song = audioEngine.songs.first(where: { $0.fileName == linkedName }),
           FileManager.default.fileExists(atPath: song.fileURL.path) {
            return song.fileURL
        }
        if let cur = audioEngine.currentSong, FileManager.default.fileExists(atPath: cur.fileURL.path) {
            return cur.fileURL
        }
        return nil
    }
}

struct ExportURLItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ExportBatchItem: Identifiable {
    let id = UUID()
    let urls: [URL]
}

struct TurkishSyllableRhymeView: View {
    let text: String
    @EnvironmentObject var design: DesignStore

    private var lines: [String] {
        text.components(separatedBy: .newlines)
    }

    private var repeatedEndings: Set<String> {
        var counts: [String: Int] = [:]
        for line in lines {
            if let end = StudioManager.rhymeEnding(for: line) {
                counts[end, default: 0] += 1
            }
        }
        return Set(counts.filter { $0.value >= 2 }.keys)
    }

    var body: some View {
        let repeats = repeatedEndings
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                let syl = StudioManager.turkishSyllableCount(for: line)
                let end = StudioManager.rhymeEnding(for: line)
                let isRhyming = end.map { repeats.contains($0) } ?? false
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(syl > 0 ? "\(syl)" : "·")
                        .font(design.font(11.5, weight: .bold))
                        .foregroundColor(design.studio)
                        .frame(width: 24, alignment: .trailing)
                    Text(line.isEmpty ? " " : line)
                        .font(design.font(13.5, weight: isRhyming ? .semibold : .regular))
                        .foregroundColor(isRhyming ? design.cyan : design.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
    }
}

// MARK: - Beat Picker Sheet (ProStudyoMod/Beat + Library)

struct BeatPickerSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss
    @Binding var note: StudioNote

    var body: some View {
        NavigationStack {
            List {
                ForEach(audioEngine.songs) { song in
                    Button {
                        note.linkedSongFileName = song.fileName
                        note.linkedSongTitle = song.title
                        studioManager.updateNote(note)
                        audioEngine.playSong(song)
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(song.title)
                                    .font(design.font(14, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                Text("\(song.artist) · \(song.folderCategory)")
                                    .font(design.font(11.5))
                                    .foregroundColor(design.textSecondary)
                            }
                            Spacer()
                            if note.linkedSongFileName == song.fileName {
                                Image(systemName: "checkmark.circle.fill").foregroundColor(design.studio)
                            }
                        }
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
            }
            .navigationTitle("Beat / Parça Bağla")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}

// MARK: - External Lyrics Picker (ProStudyoMod/Sözler/)

struct ExternalLyricsPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var design: DesignStore
    let onSelectText: (String) -> Void

    private var files: [URL] {
        ProStudyoFolderManager.shared.availableExternalLyrics()
    }

    var body: some View {
        NavigationStack {
            List {
                if files.isEmpty {
                    Text("ProStudyoMod/Sözler/ klasöründe henüz .txt veya .lrc dosyası yok.")
                        .font(design.font(13))
                        .foregroundColor(design.textSecondary)
                } else {
                    ForEach(files, id: \.path) { url in
                        Button {
                            if let content = try? String(contentsOf: url, encoding: .utf8) {
                                onSelectText(content)
                            }
                            dismiss()
                        } label: {
                            Label(url.lastPathComponent, systemImage: "doc.text")
                                .font(design.font(14, weight: .semibold))
                                .foregroundColor(design.textPrimary)
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                }
            }
            .navigationTitle("Sözler Klasörü")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Teleprompter / Prova View

struct TeleprompterView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss
    let note: StudioNote
    @State private var fontSize: CGFloat = 22

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("✕ Çık") { dismiss() }
                    .font(design.font(14, weight: .bold))
                    .foregroundColor(design.studio)
                    .buttonStyle(TactilePlainButtonStyle())
                Spacer()
                Text("Prova / Teleprompter")
                    .font(design.font(14, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text("Ekran Açık")
                    .font(design.font(11, weight: .bold))
                    .foregroundColor(.green)
            }
            .padding()

            ScrollView {
                Text(note.content.isEmpty ? "Henüz söz yok." : note.content)
                    .font(design.font(fontSize, weight: .bold))
                    .foregroundColor(.white)
                    .lineSpacing(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }

            VStack(spacing: 10) {
                HStack(spacing: 16) {
                    Button("-10 sn") { audioEngine.skip(by: -10) }
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white.opacity(0.14)))
                        .buttonStyle(TactilePlainButtonStyle())

                    Button(audioEngine.isPlaying ? "❚❚ Duraklat" : "▶ Beat Çal") { audioEngine.togglePlayPause() }
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(design.accent))
                        .buttonStyle(TactilePlainButtonStyle())
                }
                HStack {
                    Text("Yazı").font(design.font(11)).foregroundColor(.gray)
                    Slider(value: $fontSize, in: 16...34).tint(design.studio)
                }
                .padding(.horizontal)
            }
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.06))
        }
        .background(Color.black.ignoresSafeArea())
        .onAppear { ScreenAwakeManager.shared.acquire(reason: "studio_stage") }
        .onDisappear { ScreenAwakeManager.shared.release(reason: "studio_stage") }
    }
}

// MARK: - ShareSheet Helper

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
