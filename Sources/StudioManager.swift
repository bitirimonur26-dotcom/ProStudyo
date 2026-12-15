import UIKit
import Foundation
import AVFoundation
import SwiftUI

// MARK: - Studio Models (v3.0)

enum LyricSectionType: String, CaseIterable, Identifiable, Codable {
    case intro = "Intro"
    case verse = "Verse"
    case preChorus = "Pre-Chorus"
    case chorus = "Nakarat"
    case bridge = "Köprü"
    case outro = "Outro"

    var id: String { rawValue }

    var colorHex: String {
        switch self {
        case .intro: return "#38CCEB"
        case .verse: return "#FAAE3D"
        case .preChorus: return "#3B82F6"
        case .chorus: return "#F55C73"
        case .bridge: return "#A855F7"
        case .outro: return "#22C55E"
        }
    }
}

struct LyricBlock: Identifiable, Codable, Equatable {
    let id: UUID
    var sectionType: LyricSectionType
    var text: String

    init(id: UUID = UUID(), sectionType: LyricSectionType = .verse, text: String = "") {
        self.id = id
        self.sectionType = sectionType
        self.text = text
    }
}

struct WaveformPin: Identifiable, Codable, Equatable {
    let id: UUID
    var time: TimeInterval
    var text: String
    var colorHex: String

    init(id: UUID = UUID(), time: TimeInterval, text: String, colorHex: String = "#FAAE3D") {
        self.id = id
        self.time = time
        self.text = text
        self.colorHex = colorHex
    }
}

enum VocalFXPreset: String, CaseIterable, Identifiable, Codable {
    case dry = "Kuru (Temiz)"
    case voiceCleaner = "1-Tık Temizleyici"
    case darkRap = "Karanlık Rap"
    case brightStudio = "Stüdyo Parlak"
    case adlibRadio = "Adlib / Telefon"
    case wideAtmosphere = "Geniş Atmosfer"

    var id: String { rawValue }
}

struct VoiceTake: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    let fileName: String
    var duration: TimeInterval
    var timestampInSong: TimeInterval?
    var createdAt: Date
    var isSelectedForComp: Bool
    var laneName: String
    var vocalPresetRaw: String

    var fileURL: URL {
        StudioManager.takesDirectory.appendingPathComponent(fileName)
    }

    init(
        id: UUID = UUID(),
        title: String,
        fileName: String,
        duration: TimeInterval = 0,
        timestampInSong: TimeInterval? = nil,
        createdAt: Date = Date(),
        isSelectedForComp: Bool = true,
        laneName: String = "Ana Vokal",
        vocalPresetRaw: String = VocalFXPreset.voiceCleaner.rawValue
    ) {
        self.id = id
        self.title = title
        self.fileName = fileName
        self.duration = duration
        self.timestampInSong = timestampInSong
        self.createdAt = createdAt
        self.isSelectedForComp = isSelectedForComp
        self.laneName = laneName
        self.vocalPresetRaw = vocalPresetRaw
    }

    enum CodingKeys: String, CodingKey {
        case id, title, fileName, duration, timestampInSong, createdAt, isSelectedForComp, laneName, vocalPresetRaw
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decode(String.self, forKey: .title)
        fileName = try c.decode(String.self, forKey: .fileName)
        duration = try c.decodeIfPresent(TimeInterval.self, forKey: .duration) ?? 0
        timestampInSong = try c.decodeIfPresent(TimeInterval.self, forKey: .timestampInSong)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        isSelectedForComp = try c.decodeIfPresent(Bool.self, forKey: .isSelectedForComp) ?? true
        laneName = try c.decodeIfPresent(String.self, forKey: .laneName) ?? "Ana Vokal"
        vocalPresetRaw = try c.decodeIfPresent(String.self, forKey: .vocalPresetRaw) ?? VocalFXPreset.voiceCleaner.rawValue
    }
}

struct NoteSnapshot: Identifiable, Codable, Equatable {
    let id: UUID
    var label: String
    var content: String
    var createdAt: Date

    init(id: UUID = UUID(), label: String, content: String, createdAt: Date = Date()) {
        self.id = id
        self.label = label
        self.content = content
        self.createdAt = createdAt
    }
}

struct StudioNote: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var content: String
    var lyricBlocks: [LyricBlock]
    var waveformPins: [WaveformPin]
    var bpm: Int?
    var musicalKey: String
    var linkedSongFileName: String?
    var linkedSongTitle: String?
    var takes: [VoiceTake]
    var snapshots: [NoteSnapshot]
    var updatedAt: Date
    var icon: String
    var colorHex: String
    var patternRaw: String
    var warnings: [String]
    var stylePrompt: String

    init(
        id: UUID = UUID(),
        title: String = "Yeni Karalama",
        content: String = "",
        lyricBlocks: [LyricBlock] = [],
        waveformPins: [WaveformPin] = [],
        bpm: Int? = nil,
        musicalKey: String = "",
        linkedSongFileName: String? = nil,
        linkedSongTitle: String? = nil,
        takes: [VoiceTake] = [],
        snapshots: [NoteSnapshot] = [],
        updatedAt: Date = Date(),
        icon: String = "✍️",
        colorHex: String = "#FAAE3D",
        patternRaw: String = "Gradyan",
        warnings: [String] = [],
        stylePrompt: String = ""
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.lyricBlocks = lyricBlocks
        self.waveformPins = waveformPins
        self.bpm = bpm
        self.musicalKey = musicalKey
        self.linkedSongFileName = linkedSongFileName
        self.linkedSongTitle = linkedSongTitle
        self.takes = takes
        self.snapshots = snapshots
        self.updatedAt = updatedAt
        self.icon = icon
        self.colorHex = colorHex
        self.patternRaw = patternRaw
        self.warnings = warnings
        self.stylePrompt = stylePrompt
    }

    enum CodingKeys: String, CodingKey {
        case id, title, content, lyricBlocks, waveformPins, bpm, musicalKey, linkedSongFileName, linkedSongTitle, takes, snapshots, updatedAt, icon, colorHex, patternRaw, warnings, stylePrompt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Yeni Karalama"
        content = try c.decodeIfPresent(String.self, forKey: .content) ?? ""
        lyricBlocks = try c.decodeIfPresent([LyricBlock].self, forKey: .lyricBlocks) ?? []
        waveformPins = try c.decodeIfPresent([WaveformPin].self, forKey: .waveformPins) ?? []
        bpm = try c.decodeIfPresent(Int.self, forKey: .bpm)
        musicalKey = try c.decodeIfPresent(String.self, forKey: .musicalKey) ?? ""
        linkedSongFileName = try c.decodeIfPresent(String.self, forKey: .linkedSongFileName)
        linkedSongTitle = try c.decodeIfPresent(String.self, forKey: .linkedSongTitle)
        takes = try c.decodeIfPresent([VoiceTake].self, forKey: .takes) ?? []
        snapshots = try c.decodeIfPresent([NoteSnapshot].self, forKey: .snapshots) ?? []
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "✍️"
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#FAAE3D"
        patternRaw = try c.decodeIfPresent(String.self, forKey: .patternRaw) ?? "Gradyan"
        warnings = try c.decodeIfPresent([String].self, forKey: .warnings) ?? []
        stylePrompt = try c.decodeIfPresent(String.self, forKey: .stylePrompt) ?? ""
    }
}

// MARK: - StudioManager (v3.0)

final class StudioManager: NSObject, ObservableObject, AVAudioRecorderDelegate {
    static let studioDirectory: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("StudioData", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static let takesDirectory: URL = {
        let dir = studioDirectory.appendingPathComponent("Takes", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static let notesFileURL: URL = {
        studioDirectory.appendingPathComponent("studio_notes.json")
    }()

    @Published var notes: [StudioNote] = []
    @Published var isRecording: Bool = false
    @Published var recordingDuration: TimeInterval = 0
    @Published var playingTakeId: UUID? = nil
    @Published var studioStatus: String? = nil

    // Vocal FX Chain (BandLab-inspired 1-Tap Voice Cleaner + Presets + Wet/Dry Blend)
    @Published var activeVocalFX: VocalFXPreset = .voiceCleaner
    @Published var voiceCleanerEnabled: Bool = true
    @Published var deEsserEnabled: Bool = true
    @Published var autoTuneEnabled: Bool = false
    @Published var autoTuneCents: Float = 0.0
    @Published var doubleTrackEnabled: Bool = false
    @Published var fxBlend: Float = 0.65 // 0.0...1.0
    @Published var countInEnabled: Bool = false

    private var audioRecorder: AVAudioRecorder?
    private var recordingTimer: Timer?
    private var activeRecordingFileName: String?
    private var activeRecordingNoteId: UUID?
    private var activeRecordingTimestamp: TimeInterval?

    // Real-time Vocal FX Take Playback Graph
    private let fxEngine = AVAudioEngine()
    private let takePlayerNode = AVAudioPlayerNode()
    private let vocalEQ = AVAudioUnitEQ(numberOfBands: 4)
    private let vocalReverb = AVAudioUnitReverb()
    private let vocalDelay = AVAudioUnitDelay()
    private let vocalPitchNode = AVAudioUnitTimePitch()
    private var isFXGraphSetup = false

    // Tap Tempo
    private var tapDates: [Date] = []

    override init() {
        super.init()
        loadNotes()
    }

    // MARK: Persistence

    func loadNotes() {
        guard let data = try? Data(contentsOf: Self.notesFileURL),
              let decoded = try? JSONDecoder().decode([StudioNote].self, from: data) else {
            notes = []
            return
        }
        notes = decoded.sorted { $0.updatedAt > $1.updatedAt }
    }

    func saveNotes() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(notes) {
            try? data.write(to: Self.notesFileURL, options: .atomic)
        }
    }

    // MARK: CRUD

    @discardableResult
    func createNote(title: String = "Yeni Karalama", linkedSong: Song? = nil) -> StudioNote {
        let note = StudioNote(
            title: linkedSong?.title ?? title,
            content: "",
            lyricBlocks: [LyricBlock(sectionType: .verse, text: "")],
            linkedSongFileName: linkedSong?.fileName,
            linkedSongTitle: linkedSong?.title
        )
        notes.insert(note, at: 0)
        saveNotes()
        return note
    }

    func findOrCreateNote(for song: Song) -> StudioNote {
        if let existing = notes.first(where: { $0.linkedSongFileName == song.fileName }) {
            return existing
        }
        return createNote(title: song.title, linkedSong: song)
    }

    func updateNote(_ note: StudioNote) {
        var updated = note
        updated.updatedAt = Date()
        if let idx = notes.firstIndex(where: { $0.id == note.id }) {
            notes[idx] = updated
        } else {
            notes.insert(updated, at: 0)
        }
        saveNotes()
    }

    func updateNoteAppearance(noteId: UUID, title: String, icon: String, colorHex: String, patternRaw: String) {
        guard let idx = notes.firstIndex(where: { $0.id == noteId }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { notes[idx].title = trimmed }
        notes[idx].icon = icon
        notes[idx].colorHex = colorHex
        notes[idx].patternRaw = patternRaw
        notes[idx].updatedAt = Date()
        saveNotes()
        showStatus("Not görünümü güncellendi")
    }

    func addWarning(_ text: String, to noteId: UUID) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let idx = notes.firstIndex(where: { $0.id == noteId }) else { return }
        notes[idx].warnings.append(clean)
        notes[idx].updatedAt = Date()
        saveNotes()
    }

    @discardableResult
    func addWaveformPin(for song: Song?, at time: TimeInterval, text: String = "", colorHex: String = "#FAAE3D", alsoInsertInLyrics: Bool = true) -> WaveformPin {
        var note: StudioNote
        if let song = song {
            note = findOrCreateNote(for: song)
        } else {
            note = notes.first ?? createNote(title: "Dalga İğneleri")
        }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = clean.isEmpty ? "İğne #\(note.waveformPins.count + 1)" : clean
        let pin = WaveformPin(time: max(0, time), text: label, colorHex: colorHex)
        note.waveformPins.append(pin)
        note.waveformPins.sort { $0.time < $1.time }
        if alsoInsertInLyrics {
            let stamp = AudioEngine.formatLRCTimeDetailed(time)
            let line = "\(stamp) 📌 \(label)"
            note.content = StudioAIEngine.mergeTimestampedLyrics(existing: note.content, incoming: line)
        }
        updateNote(note)
        showStatus("📌 \(AudioEngine.formatTimeWithCentiseconds(time)) kilitlendi")
        return pin
    }

    func updateWaveformPin(for song: Song?, pinId: UUID, newText: String) {
        let clean = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let idx: Int?
        if let song = song {
            idx = notes.firstIndex(where: { $0.linkedSongFileName == song.fileName })
        } else {
            idx = notes.indices.first
        }
        guard let nIdx = idx,
              let pIdx = notes[nIdx].waveformPins.firstIndex(where: { $0.id == pinId }) else { return }
        notes[nIdx].waveformPins[pIdx].text = clean
        notes[nIdx].updatedAt = Date()
        saveNotes()
        showStatus("İğne notu güncellendi ✓")
    }

    func deleteWaveformPin(for song: Song?, pinId: UUID) {
        let idx: Int?
        if let song = song {
            idx = notes.firstIndex(where: { $0.linkedSongFileName == song.fileName })
        } else {
            idx = notes.indices.first
        }
        guard let nIdx = idx else { return }
        notes[nIdx].waveformPins.removeAll { $0.id == pinId }
        notes[nIdx].updatedAt = Date()
        saveNotes()
        showStatus("İğne silindi")
    }

    func pins(for song: Song?) -> [WaveformPin] {
        guard let song = song,
              let note = notes.first(where: { $0.linkedSongFileName == song.fileName }) else { return [] }
        return note.waveformPins
    }

    func deleteNote(_ note: StudioNote) {
        for take in note.takes {
            try? FileManager.default.removeItem(at: take.fileURL)
        }
        notes.removeAll { $0.id == note.id }
        saveNotes()
    }

    // MARK: Bi-Directional Lyric Blocks <-> Plain Text Sync

    static func parseBlocks(from content: String) -> [LyricBlock] {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return [LyricBlock(sectionType: .verse, text: "")]
        }
        var blocks: [LyricBlock] = []
        var currentType: LyricSectionType = .verse
        var buffer: [String] = []

        for line in trimmed.components(separatedBy: .newlines) {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("[") && t.hasSuffix("]") {
                let inner = String(t.dropFirst().dropLast()).lowercased(with: Locale(identifier: "tr_TR"))
                if let matched = LyricSectionType.allCases.first(where: { inner.contains($0.rawValue.lowercased(with: Locale(identifier: "tr_TR"))) }) {
                    if !buffer.isEmpty {
                        blocks.append(LyricBlock(sectionType: currentType, text: buffer.joined(separator: "\n")))
                        buffer.removeAll()
                    }
                    currentType = matched
                    continue
                }
            }
            buffer.append(line)
        }
        if !buffer.isEmpty || blocks.isEmpty {
            blocks.append(LyricBlock(sectionType: currentType, text: buffer.joined(separator: "\n")))
        }
        return blocks
    }

    static func compileContent(from blocks: [LyricBlock]) -> String {
        blocks.map { block in
            let body = block.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return "[\(block.sectionType.rawValue)]\n\(body)"
        }.joined(separator: "\n\n")
    }

    // MARK: Quick Capture from Player

    func appendQuickText(for song: Song?, at time: TimeInterval, tag: String?, text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }

        var note: StudioNote
        if let song = song {
            note = findOrCreateNote(for: song)
        } else {
            note = notes.first ?? createNote(title: "Hızlı Fikirler")
        }

        let stamp = AudioEngine.formatLRCTime(time)
        let prefix = (tag != nil && !(tag ?? "").isEmpty) ? "\(tag!) " : ""
        let line = "\(stamp) \(prefix)\(clean)"

        if note.content.isEmpty {
            note.content = line
        } else {
            note.content += "\n" + line
        }
        // Also drop a SoundCloud-style pin on the waveform automatically
        note.waveformPins.append(WaveformPin(time: time, text: "\(prefix)\(clean)", colorHex: "#FAAE3D"))
        note.waveformPins.sort { $0.time < $1.time }
        updateNote(note)
        showStatus("Not & Dalga İğnesi \(stamp) olarak kaydedildi")
    }

    // MARK: Time Travel Snapshots (Sürüm Geçmişi)

    func saveSnapshot(for noteId: UUID, customLabel: String? = nil) {
        guard let idx = notes.firstIndex(where: { $0.id == noteId }) else { return }
        let count = notes[idx].snapshots.count + 1
        let snap = NoteSnapshot(
            label: customLabel ?? "Sürüm #\(count)",
            content: notes[idx].content
        )
        notes[idx].snapshots.insert(snap, at: 0)
        if notes[idx].snapshots.count > 25 {
            notes[idx].snapshots = Array(notes[idx].snapshots.prefix(25))
        }
        notes[idx].updatedAt = Date()
        saveNotes()
        showStatus("\(snap.label) zaman yolculuğuna kaydedildi")
    }

    func restoreSnapshot(_ snapshot: NoteSnapshot, for noteId: UUID) {
        guard let idx = notes.firstIndex(where: { $0.id == noteId }) else { return }
        notes[idx].content = snapshot.content
        notes[idx].lyricBlocks = Self.parseBlocks(from: snapshot.content)
        notes[idx].updatedAt = Date()
        saveNotes()
        showStatus("\(snapshot.label) geri yüklendi")
    }

    // MARK: Multi-Take Comping Toggle

    func toggleTakeCompSelection(_ takeId: UUID, in noteId: UUID) {
        guard let nIdx = notes.firstIndex(where: { $0.id == noteId }),
              let tIdx = notes[nIdx].takes.firstIndex(where: { $0.id == takeId }) else { return }
        notes[nIdx].takes[tIdx].isSelectedForComp.toggle()
        notes[nIdx].updatedAt = Date()
        saveNotes()
    }

    // MARK: Voice Take Recording (Optional 4-Beat Count-In + Beat Overdub)

    func startRecording(for noteId: UUID, songTimestamp: TimeInterval?, bpm: Int? = nil, audioEngine: AudioEngine) {
        guard !isRecording else { return }
        stopTakePlayback()

        // Lock exact millisecond immediately on tap so zero seconds are lost!
        let lockedTimestamp = songTimestamp ?? audioEngine.currentTime
        let session = AVAudioSession.sharedInstance()

        let launch = {
            if self.countInEnabled {
                let targetBPM = bpm ?? audioEngine.metronomeBPM
                audioEngine.startCountIn(bpm: targetBPM) { [weak self] in
                    self?.beginRecordingSession(noteId: noteId, songTimestamp: lockedTimestamp, audioEngine: audioEngine)
                }
            } else {
                self.beginRecordingSession(noteId: noteId, songTimestamp: lockedTimestamp, audioEngine: audioEngine)
            }
        }

        if session.recordPermission == .granted {
            launch()
        } else {
            session.requestRecordPermission { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    guard granted else {
                        self.showStatus("Ayarlar'dan Mikrofon izni verin")
                        return
                    }
                    launch()
                }
            }
        }
    }

    private func beginRecordingSession(noteId: UUID, songTimestamp: TimeInterval?, audioEngine: AudioEngine) {
        let wasPlaying = audioEngine.isPlaying
        let resumePos = audioEngine.currentTime

        audioEngine.configureAudioSession(forRecording: true)
        if wasPlaying {
            audioEngine.seek(to: resumePos)
        }

        let fileName = "Take_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(4)).m4a"
        let fileURL = Self.takesDirectory.appendingPathComponent(fileName)

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            AVEncoderBitRateKey: 160000
        ]

        do {
            let recorder = try AVAudioRecorder(url: fileURL, settings: settings)
            recorder.delegate = self
            recorder.prepareToRecord()
            recorder.record()
            DispatchQueue.main.async {
                ScreenAwakeManager.shared.acquire(reason: "voice_recording")
            }

            self.audioRecorder = recorder
            self.activeRecordingFileName = fileName
            self.activeRecordingNoteId = noteId
            self.activeRecordingTimestamp = songTimestamp
            self.isRecording = true
            self.recordingDuration = 0

            self.recordingTimer?.invalidate()
            self.recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                guard let self = self, let rec = self.audioRecorder, rec.isRecording else { return }
                self.recordingDuration = rec.currentTime
            }
        } catch {
            showStatus("Kayıt başlatılamadı: \(error.localizedDescription)")
            audioEngine.configureAudioSession(forRecording: false)
        }
    }

    func stopRecording(audioEngine: AudioEngine) {
        guard isRecording, let recorder = audioRecorder else { return }
        let finalDuration = recorder.currentTime
        recorder.stop()
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        DispatchQueue.main.async {
            ScreenAwakeManager.shared.release(reason: "voice_recording")
        }

        if let noteId = activeRecordingNoteId,
           let fileName = activeRecordingFileName,
           let idx = notes.firstIndex(where: { $0.id == noteId }) {
            let takeNum = notes[idx].takes.count + 1
            let stampLabel = activeRecordingTimestamp != nil ? " (\(AudioEngine.formatTime(activeRecordingTimestamp!)))" : ""
            let take = VoiceTake(
                title: "Take \(takeNum)\(stampLabel)",
                fileName: fileName,
                duration: max(0.5, finalDuration),
                timestampInSong: activeRecordingTimestamp,
                isSelectedForComp: true,
                laneName: takeNum % 2 == 0 ? "Adlib / Katman" : "Ana Vokal",
                vocalPresetRaw: activeVocalFX.rawValue
            )
            notes[idx].takes.insert(take, at: 0)
            notes[idx].updatedAt = Date()
            saveNotes()
            showStatus("\(take.title) kaydedildi · Metne çevriliyor...")

            // Automatically transcribe recorded voice take (chunked if >45s so unlimited recording length works!)
            let lockedTime = take.timestampInSong ?? 0
            let takeTitle = take.title
            if finalDuration > 45.0 {
                StudioAIEngine.shared.transcribeTurkishFullSong(
                    url: take.fileURL,
                    totalDuration: finalDuration,
                    chunkDuration: 15.0,
                    onProgress: { _, _, _ in },
                    completion: { [weak self] res in
                        guard let self = self, let nIdx = self.notes.firstIndex(where: { $0.id == noteId }) else { return }
                        if case .success(let text) = res, !text.isEmpty {
                            self.notes[nIdx].content = StudioAIEngine.mergeTimestampedLyrics(existing: self.notes[nIdx].content, incoming: text)
                            self.notes[nIdx].updatedAt = Date()
                            self.saveNotes()
                            self.showStatus("🎙️ Uzun ses kaydı + tam metin eklendi ✓")
                        }
                    }
                )
            } else {
                StudioAIEngine.shared.transcribeRecordedVoiceTake(url: take.fileURL) { [weak self] spoken in
                guard let self = self, let nIdx = self.notes.firstIndex(where: { $0.id == noteId }) else { return }
                let stamp = AudioEngine.formatLRCTimeDetailed(lockedTime)
                if let spoken = spoken, !spoken.isEmpty {
                    let line = "\(stamp) 🎙️ \(spoken)"
                    self.notes[nIdx].content = StudioAIEngine.mergeTimestampedLyrics(existing: self.notes[nIdx].content, incoming: line)
                    self.notes[nIdx].updatedAt = Date()
                    self.saveNotes()
                    self.showStatus("🎙️ Ses kaydı + metin eklendi ✓")
                } else {
                    let line = "\(stamp) 🎙️ [\(takeTitle)]"
                    self.notes[nIdx].content = StudioAIEngine.mergeTimestampedLyrics(existing: self.notes[nIdx].content, incoming: line)
                    self.notes[nIdx].updatedAt = Date()
                    self.saveNotes()
                }
            }
            }
        }

        audioRecorder = nil
        activeRecordingFileName = nil
        activeRecordingNoteId = nil
        activeRecordingTimestamp = nil

        let wasPlaying = audioEngine.isPlaying
        let pos = audioEngine.currentTime
        audioEngine.configureAudioSession(forRecording: false)
        if wasPlaying {
            audioEngine.seek(to: pos)
        }
    }

    // MARK: Real-Time Vocal FX Take Playback (Voice Cleaner + Rap/Studio Presets)

    private func setupFXGraphIfNeeded(format: AVAudioFormat) {
        if !isFXGraphSetup {
            fxEngine.attach(takePlayerNode)
            fxEngine.attach(vocalPitchNode)
            fxEngine.attach(vocalEQ)
            fxEngine.attach(vocalReverb)
            fxEngine.attach(vocalDelay)
            isFXGraphSetup = true
        }
        fxEngine.disconnectNodeOutput(takePlayerNode)
        fxEngine.disconnectNodeOutput(vocalPitchNode)
        fxEngine.disconnectNodeOutput(vocalEQ)
        fxEngine.disconnectNodeOutput(vocalReverb)
        fxEngine.disconnectNodeOutput(vocalDelay)

        fxEngine.connect(takePlayerNode, to: vocalPitchNode, format: format)
        fxEngine.connect(vocalPitchNode, to: vocalEQ, format: format)
        fxEngine.connect(vocalEQ, to: vocalReverb, format: format)
        fxEngine.connect(vocalReverb, to: vocalDelay, format: format)
        fxEngine.connect(vocalDelay, to: fxEngine.mainMixerNode, format: format)
        applyVocalFXSettings()
    }

    func applyVocalFXSettings() {
        let blend = max(0, min(1, fxBlend))
        // Band 0: High-pass rumble/room cleaner (100Hz)
        vocalEQ.bands[0].filterType = .highPass
        vocalEQ.bands[0].frequency = voiceCleanerEnabled ? 115 : 40
        vocalEQ.bands[0].bypass = !voiceCleanerEnabled && activeVocalFX == .dry

        // Band 1: Mud cut (320Hz)
        vocalEQ.bands[1].filterType = .parametric
        vocalEQ.bands[1].frequency = 320
        vocalEQ.bands[1].bandwidth = 1.2

        // Band 2: Presence / Clarity (3.2kHz)
        vocalEQ.bands[2].filterType = .parametric
        vocalEQ.bands[2].frequency = 3200
        vocalEQ.bands[2].bandwidth = 1.1

        // Band 3: De-Esser / Air shelf (7.5kHz)
        vocalEQ.bands[3].filterType = .parametric
        vocalEQ.bands[3].frequency = 7500
        vocalEQ.bands[3].bandwidth = 1.0

        switch activeVocalFX {
        case .dry:
            vocalEQ.bands[1].gain = 0
            vocalEQ.bands[2].gain = 0
            vocalEQ.bands[3].gain = 0
            vocalReverb.wetDryMix = 0
            vocalDelay.wetDryMix = 0
        case .voiceCleaner:
            vocalEQ.bands[1].gain = -3.5 * blend
            vocalEQ.bands[2].gain = 2.5 * blend
            vocalEQ.bands[3].gain = -2.0 * blend
            vocalReverb.loadFactoryPreset(.smallRoom)
            vocalReverb.wetDryMix = 6 * blend
            vocalDelay.wetDryMix = 0
        case .darkRap:
            vocalEQ.bands[1].gain = -4.0 * blend
            vocalEQ.bands[2].gain = 3.5 * blend
            vocalEQ.bands[3].gain = -2.5 * blend
            vocalReverb.loadFactoryPreset(.mediumHall)
            vocalReverb.wetDryMix = 18 * blend
            vocalDelay.delayTime = 0.32
            vocalDelay.feedback = 18
            vocalDelay.wetDryMix = 12 * blend
        case .brightStudio:
            vocalEQ.bands[1].gain = -3.0 * blend
            vocalEQ.bands[2].gain = 4.5 * blend
            vocalEQ.bands[3].gain = 3.0 * blend
            vocalReverb.loadFactoryPreset(.mediumRoom)
            vocalReverb.wetDryMix = 14 * blend
            vocalDelay.wetDryMix = 6 * blend
        case .adlibRadio:
            vocalEQ.bands[0].frequency = 480
            vocalEQ.bands[0].bypass = false
            vocalEQ.bands[1].gain = -6.0 * blend
            vocalEQ.bands[2].gain = 5.0 * blend
            vocalEQ.bands[3].gain = -10.0 * blend
            vocalReverb.loadFactoryPreset(.largeHall)
            vocalReverb.wetDryMix = 28 * blend
            vocalDelay.delayTime = 0.42
            vocalDelay.feedback = 32
            vocalDelay.wetDryMix = 24 * blend
        case .wideAtmosphere:
            vocalEQ.bands[1].gain = -2.5 * blend
            vocalEQ.bands[2].gain = 2.0 * blend
            vocalEQ.bands[3].gain = 2.5 * blend
            vocalReverb.loadFactoryPreset(.cathedral)
            vocalReverb.wetDryMix = 36 * blend
            vocalDelay.delayTime = 0.50
            vocalDelay.feedback = 28
            vocalDelay.wetDryMix = 18 * blend
        }

        // 1) Real-time De-Esser (7.2kHz S/Ş sibilance surgical cut)
        if deEsserEnabled {
            vocalEQ.bands[3].frequency = 7200
            vocalEQ.bands[3].bandwidth = 0.55
            vocalEQ.bands[3].gain = min(vocalEQ.bands[3].gain, -8.5 * max(0.5, blend))
        }

        // 2) Key-Locked Auto-Tune Pitch Correction
        vocalPitchNode.bypass = !autoTuneEnabled
        vocalPitchNode.pitch = autoTuneEnabled ? autoTuneCents : 0

        // 3) AI Double-Track / Harmony Layer (22ms Haas stereo thickening)
        if doubleTrackEnabled {
            vocalDelay.delayTime = 0.022
            vocalDelay.feedback = 12
            vocalDelay.wetDryMix = max(vocalDelay.wetDryMix, 28 * max(0.5, blend))
        }
    }

    func togglePlayTake(_ take: VoiceTake, audioEngine: AudioEngine) {
        if playingTakeId == take.id {
            stopTakePlayback()
            return
        }
        stopTakePlayback()

        if audioEngine.isPlaying {
            audioEngine.pause()
        }

        do {
            let file = try AVAudioFile(forReading: take.fileURL)
            fxEngine.stop()
            setupFXGraphIfNeeded(format: file.processingFormat)
            fxEngine.prepare()
            try fxEngine.start()
            playingTakeId = take.id
            let targetId = take.id
            takePlayerNode.scheduleFile(file, at: nil) { [weak self] in
                DispatchQueue.main.async {
                    if self?.playingTakeId == targetId {
                        self?.playingTakeId = nil
                    }
                }
            }
            takePlayerNode.play()
        } catch {
            showStatus("Ses taslağı açılamadı")
        }
    }

    func stopTakePlayback() {
        takePlayerNode.stop()
        if fxEngine.isRunning { fxEngine.stop() }
        playingTakeId = nil
    }

    func deleteTake(_ take: VoiceTake, from noteId: UUID) {
        if playingTakeId == take.id {
            stopTakePlayback()
        }
        try? FileManager.default.removeItem(at: take.fileURL)
        if let idx = notes.firstIndex(where: { $0.id == noteId }) {
            notes[idx].takes.removeAll { $0.id == take.id }
            notes[idx].updatedAt = Date()
            saveNotes()
        }
    }

    // MARK: Turkish Syllable Counter & Rhyme Helper

    static func turkishSyllableCount(for line: String) -> Int {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return 0 }
        let cleaned = trimmed.replacingOccurrences(of: #"\[[^\]]+\]"#, with: "", options: .regularExpression)
        let vowels: Set<Character> = ["a", "e", "ı", "i", "o", "ö", "u", "ü", "A", "E", "I", "İ", "O", "Ö", "U", "Ü", "â", "î", "û", "Â", "Î", "Û"]
        return cleaned.reduce(0) { $0 + (vowels.contains($1) ? 1 : 0) }
    }

    static func rhymeEnding(for line: String) -> String? {
        let cleaned = line
            .replacingOccurrences(of: #"\[[^\]]+\]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastWord = cleaned.split(whereSeparator: { !$0.isLetter }).last else { return nil }
        let lower = String(lastWord).lowercased(with: Locale(identifier: "tr_TR"))
        guard lower.count >= 2 else { return nil }
        return String(lower.suffix(min(3, lower.count)))
    }

    // MARK: Tap Tempo

    func registerTempoTap() -> Int? {
        let now = Date()
        if let last = tapDates.last, now.timeIntervalSince(last) > 2.5 {
            tapDates.removeAll()
        }
        tapDates.append(now)
        if tapDates.count > 8 {
            tapDates.removeFirst()
        }
        guard tapDates.count >= 2 else { return nil }
        var intervals: [TimeInterval] = []
        for i in 1..<tapDates.count {
            intervals.append(tapDates[i].timeIntervalSince(tapDates[i - 1]))
        }
        let avg = intervals.reduce(0, +) / Double(intervals.count)
        guard avg > 0.15 else { return nil }
        return Int(round(60.0 / avg))
    }

    // MARK: Export (.lrc & .txt)

    func exportNoteAsLRC(_ note: StudioNote, audioEngine: AudioEngine) {
        let baseName: String
        if let linked = note.linkedSongFileName {
            baseName = URL(fileURLWithPath: linked).deletingPathExtension().lastPathComponent
        } else {
            baseName = note.title.replacingOccurrences(of: "/", with: "-")
        }
        let lrcURL = ProStudyoFolderManager.shared.lyricsFolderURL.appendingPathComponent("\(baseName).lrc")
        ProStudyoFolderManager.shared.ensureFolderStructure()
        let content = ProStudyoFolderManager.shared.buildLRCContent(title: note.title, rawLyrics: note.content)
        do {
            try content.write(to: lrcURL, atomically: true, encoding: .utf8)
            if let current = audioEngine.currentSong {
                audioEngine.loadLyrics(for: current)
            }
            showStatus("\(baseName).lrc oynatıcıya kaydedildi")
        } catch {
            showStatus(".lrc kaydedilemedi")
        }
    }

    func exportNoteAsTXTFile(_ note: StudioNote) -> URL? {
        var header = "# \(note.title)\n"
        if let bpm = note.bpm { header += "BPM: \(bpm)  " }
        if !note.musicalKey.isEmpty { header += "Ton: \(note.musicalKey)" }
        header += "\n\n\(note.content)\n"

        let safeTitle = note.title.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeTitle).txt")
        do {
            try header.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    func showStatus(_ msg: String) {
        DispatchQueue.main.async {
            self.studioStatus = msg
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                if self.studioStatus == msg {
                    self.studioStatus = nil
                }
            }
        }
    }
}
