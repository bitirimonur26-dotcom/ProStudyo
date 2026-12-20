import SwiftUI
import AVFoundation
import UIKit

// MARK: - Sütun 3: AI Müzik Prodüksiyon Kokpiti (Enerji Eğrisi, Versiyon Ağacı & Referans Parça DNA)

struct SectionEnergyBlock: Identifiable, Codable, Equatable {
    let id: UUID
    var sectionTag: String        // "[Intro]", "[Verse 1]", "[Hook]"
    var energyLevel: Int          // 1...10
    var instrumentCue: String     // "lo-fi piano + vinyl", "deep 808 + crisp snare"
    var vocalCue: String          // "whispered intimate", "layered emotional hook"
}

struct ProjectVersionNode: Identifiable, Codable, Equatable {
    let id: UUID
    var versionName: String       // "v1", "v2 (Nakarat Güçlü)"
    var noteText: String          // "1:12'de diksiyon hafif kaydı, v3'te düzelt"
    var rating: Int               // 1...5
    var createdAt: Date
}

struct ReferenceTrackDNA: Equatable {
    let songTitle: String
    let estimatedLUFS: Double
    let dynamicRangeDB: Double
    let lowWeight: Double
    let midWeight: Double
    let highWeight: Double
    let summary: String
}

final class StudioProductionCockpitStore: ObservableObject {
    static let shared = StudioProductionCockpitStore()

    @Published var energyBlocks: [SectionEnergyBlock] = [
        SectionEnergyBlock(id: UUID(), sectionTag: "[Intro]", energyLevel: 3, instrumentCue: "moody piano, rain ambience", vocalCue: "soft spoken"),
        SectionEnergyBlock(id: UUID(), sectionTag: "[Verse 1]", energyLevel: 6, instrumentCue: "deep 808, tight snare", vocalCue: "dry intimate baritone"),
        SectionEnergyBlock(id: UUID(), sectionTag: "[Hook]", energyLevel: 9, instrumentCue: "wide pads, heavy sub, layered drums", vocalCue: "emotional double vocal"),
        SectionEnergyBlock(id: UUID(), sectionTag: "[Verse 2]", energyLevel: 7, instrumentCue: "percussion groove, filtered piano", vocalCue: "tight rhythmic flow"),
        SectionEnergyBlock(id: UUID(), sectionTag: "[Outro]", energyLevel: 2, instrumentCue: "fading piano, sub tail", vocalCue: "whisper fade")
    ]

    @Published var versionNodes: [ProjectVersionNode] = []
    @Published var referenceDNA: ReferenceTrackDNA? = nil
    @Published var isAnalyzingRef: Bool = false

    private let versionsKey = "prostudyo_v5_version_tree"

    private init() {
        loadVersions()
    }

    func compileStructuredPrompt(bpm: Int, key: String) -> String {
        let header = "\(bpm) BPM, \(key.isEmpty ? "A minor" : key), Turkish Melancholic Studio Production"
        let sections = energyBlocks.map { blk in
            "\(blk.sectionTag) (Energy \(blk.energyLevel)/10 | \(blk.instrumentCue) | Vocal: \(blk.vocalCue))"
        }.joined(separator: "\n")
        return header + "\n\n" + sections
    }

    func addVersion(name: String, note: String, rating: Int) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let node = ProjectVersionNode(
            id: UUID(),
            versionName: cleanName.isEmpty ? "v\(versionNodes.count + 1)" : cleanName,
            noteText: note.trimmingCharacters(in: .whitespacesAndNewlines),
            rating: max(1, min(5, rating)),
            createdAt: Date()
        )
        versionNodes.insert(node, at: 0)
        saveVersions()
    }

    func deleteVersion(id: UUID) {
        versionNodes.removeAll { $0.id == id }
        saveVersions()
    }

    func analyzeReferenceDNA(song: Song) {
        isAnalyzingRef = true
        DispatchQueue.global(qos: .userInitiated).async {
            let url = song.fileURL
            let accessed = song.isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            guard let file = try? AVAudioFile(forReading: url) else {
                DispatchQueue.main.async { self.isAnalyzingRef = false }
                return
            }

            let fmt = file.processingFormat
            let sr = fmt.sampleRate
            let maxFrames = AVAudioFrameCount(min(Int64(sr * 30), file.length))
            guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: maxFrames) else {
                DispatchQueue.main.async { self.isAnalyzingRef = false }
                return
            }
            try? file.read(into: buf, frameCount: maxFrames)
            guard let ch0 = buf.floatChannelData?[0] else {
                DispatchQueue.main.async { self.isAnalyzingRef = false }
                return
            }

            let n = Int(buf.frameLength)
            var sumSq: Double = 0
            var peak: Float = 0
            var lowE: Double = 0
            var midE: Double = 0
            var highE: Double = 0
            var prev: Float = 0
            var lp: Float = 0

            for i in 0..<n {
                let s = ch0[i]
                let a = abs(s)
                if a > peak { peak = a }
                sumSq += Double(s * s)
                lp = lp * 0.96 + s * 0.04
                let diff = s - prev
                prev = s
                let mid = s - lp - diff * 0.35
                lowE += Double(lp * lp)
                highE += Double(diff * diff)
                midE += Double(mid * mid)
            }

            let rms = sqrt(sumSq / Double(max(1, n)))
            let lufs = max(-28.0, min(-5.0, 20.0 * log10(max(1e-6, rms)) - 0.7))
            let peakDB = 20.0 * log10(max(1e-6, Double(peak)))
            let dyn = max(2.0, min(20.0, peakDB - lufs))

            let totalSpec = max(1e-9, lowE + midE + highE)
            let lw = lowE / totalSpec
            let mw = midE / totalSpec
            let hw = highE / totalSpec

            let dna = ReferenceTrackDNA(
                songTitle: song.title,
                estimatedLUFS: lufs,
                dynamicRangeDB: dyn,
                lowWeight: lw,
                midWeight: mw,
                highWeight: hw,
                summary: String(format: "Hedef: %.1f LUFS · Dinamik: %.1f dB · Bas %%%d / Mid %%%d / Tiz %%%d", lufs, dyn, Int(lw * 100), Int(mw * 100), Int(hw * 100))
            )

            DispatchQueue.main.async {
                self.referenceDNA = dna
                self.isAnalyzingRef = false
            }
        }
    }

    private func saveVersions() {
        if let data = try? JSONEncoder().encode(versionNodes) {
            UserDefaults.standard.set(data, forKey: versionsKey)
        }
    }

    private func loadVersions() {
        if let data = UserDefaults.standard.data(forKey: versionsKey),
           let decoded = try? JSONDecoder().decode([ProjectVersionNode].self, from: data) {
            versionNodes = decoded
        }
    }
}

struct StudioAIProductionCockpitView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @ObservedObject private var cockpit = StudioProductionCockpitStore.shared
    let bpm: Int
    let musicalKey: String

    @State private var newVerName: String = ""
    @State private var newVerNote: String = ""
    @State private var newVerRating: Int = 4
    @State private var copiedNotice: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 1. Bölüm Bazlı Dinamik Enerji Eğrisi
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Bölüm Enerji Eğrisi & Metatag", systemImage: "chart.xyaxis.line")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.cyan)
                    Spacer()
                    Button("Prompt Kopyala") {
                        UIPasteboard.general.string = cockpit.compileStructuredPrompt(bpm: bpm, key: musicalKey)
                        copiedNotice = true
                    }
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.cyan.opacity(0.22), in: Capsule())
                    .foregroundColor(.cyan)
                }

                // Görsel Enerji Çubukları
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(cockpit.energyBlocks) { blk in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(AppColors.studioAccent.opacity(0.35 + Double(blk.energyLevel) * 0.065))
                                .frame(height: CGFloat(blk.energyLevel) * 6.5)
                            Text(blk.sectionTag.replacingOccurrences(of: "[", with: "").replacingOccurrences(of: "]", with: ""))
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundColor(design.textSecondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 82, alignment: .bottom)
                .padding(.vertical, 4)

                ForEach($cockpit.energyBlocks) { $blk in
                    HStack(spacing: 8) {
                        Text(blk.sectionTag)
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundColor(AppColors.studioAccent)
                            .frame(width: 68, alignment: .leading)
                        Slider(value: Binding(
                            get: { Double(blk.energyLevel) },
                            set: { blk.energyLevel = Int($0) }
                        ), in: 1...10, step: 1)
                        .tint(AppColors.studioAccent)
                        Text("\(blk.energyLevel)/10")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(design.textPrimary)
                            .frame(width: 34)
                    }
                }

                if copiedNotice {
                    Text("Bölüm bazlı tam üretim promptu panoya kopyalandı ✓")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.green)
                }
            }
            .padding(10)
            .background(design.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(design.border, lineWidth: 1))

            // 2. Referans Parça DNA Çıkarıcı
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Referans Parça DNA Çıkarıcı", systemImage: "scope")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.purple)
                    Spacer()
                    Button {
                        if let cur = audioEngine.currentSong {
                            cockpit.analyzeReferenceDNA(song: cur)
                        }
                    } label: {
                        Text(cockpit.isAnalyzingRef ? "Analiz..." : "Çalanı Referans Al")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.purple.opacity(0.22), in: Capsule())
                            .foregroundColor(design.textPrimary)
                    }
                    .disabled(audioEngine.currentSong == nil || cockpit.isAnalyzingRef)
                }

                if let dna = cockpit.referenceDNA {
                    Text("Referans: \(dna.songTitle)")
                        .font(.caption.weight(.bold))
                        .foregroundColor(design.textPrimary)
                    Text(dna.summary)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(design.cyan)
                } else {
                    Text("Beğendiğin bir referans şarkıyı çal ve hedef LUFS / frekans dengesini projeye kilitle.")
                        .font(.caption2)
                        .foregroundColor(design.textSecondary)
                }
            }
            .padding(10)
            .background(design.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(design.border, lineWidth: 1))

            // 3. Versiyon Ağacı (Take v1 -> v2 -> v3)
            VStack(alignment: .leading, spacing: 8) {
                Label("Versiyon Ağacı & Karşılaştırma Notları", systemImage: "point.3.connected.trianglepath.dotted")
                    .font(.caption.weight(.bold))
                    .foregroundColor(AppColors.studioAccent)

                HStack(spacing: 6) {
                    TextField("v2 (Nakarat)", text: $newVerName)
                        .font(.caption)
                        .padding(7)
                        .background(design.elevated, in: RoundedRectangle(cornerRadius: 8))
                        .frame(width: 105)
                    TextField("Zaman damgalı not (ör: 1:12 diksiyon)", text: $newVerNote)
                        .font(.caption)
                        .padding(7)
                        .background(design.elevated, in: RoundedRectangle(cornerRadius: 8))
                    Button("+") {
                        cockpit.addVersion(name: newVerName, note: newVerNote, rating: newVerRating)
                        newVerName = ""
                        newVerNote = ""
                    }
                    .font(.subheadline.weight(.bold))
                    .frame(width: 32, height: 32)
                    .background(AppColors.studioAccent, in: RoundedRectangle(cornerRadius: 8))
                    .foregroundColor(.black)
                }

                ForEach(cockpit.versionNodes) { ver in
                    HStack(alignment: .top, spacing: 8) {
                        Text(ver.versionName)
                            .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                            .foregroundColor(.cyan)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.cyan.opacity(0.16), in: Capsule())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ver.noteText.isEmpty ? "Not girilmedi" : ver.noteText)
                                .font(.caption)
                                .foregroundColor(design.textPrimary)
                            Text(ver.createdAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption2)
                                .foregroundColor(design.textSecondary)
                        }
                        Spacer()
                        Button {
                            cockpit.deleteVersion(id: ver.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundColor(.red.opacity(0.8))
                        }
                    }
                    .padding(7)
                    .background(design.elevated, in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(10)
            .background(design.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(design.border, lineWidth: 1))
        }
    }
}
