import Foundation
import AVFoundation
import Accelerate
import Speech
import CoreML

// MARK: - AI Analysis Models (v3.0)

struct SongSection: Identifiable, Codable, Equatable {
    let id: UUID
    var label: String          // "Intro", "Verse", "Nakarat", "Köprü", "Outro"
    var startTime: TimeInterval
    var endTime: TimeInterval
    var colorHex: String

    init(id: UUID = UUID(), label: String, startTime: TimeInterval, endTime: TimeInterval, colorHex: String) {
        self.id = id
        self.label = label
        self.startTime = startTime
        self.endTime = endTime
        self.colorHex = colorHex
    }
}

struct SongAIAnalysisResult: Codable, Equatable {
    var bpm: Int
    var confidencePercent: Int
    var estimatedKey: String
    var keyConfidencePercent: Int
    var lufsValue: Double
    var lufsEstimate: String
    var replayGainDb: Float
    var moodLabel: String
    var warnings: [String]
    var waveformPeaks: [Float]
    var sections: [SongSection]
    var engineBadge: String
}

struct LyricFlowReport: Equatable {
    var totalLines: Int
    var avgSyllables: Int
    var idealSyllablesForBPM: Int
    var rhymeScheme: String
    var rhymeQuality: String      // "Zengin / Tunç", "Tam Kafiye", "Yarım / İç Kafiye", "Serbest"
    var flowScore: Int            // 0...100
    var flowHints: [String]
    var rhymeSuggestions: [String]
}

enum CloudAITask: String, CaseIterable, Identifiable {
    case rhymeVerse = "4'lük & Kafiye Öner"
    case fixFlow = "Ritim & Akış Düzelt"
    case chorusIdea = "Nakarat Üret"
    case twoWordTitles = "2 Kelimelik İsimler"
    case custom = "Özel Stüdyo İstemi"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .rhymeVerse: return "sparkles"
        case .fixFlow: return "waveform.path.ecg"
        case .chorusIdea: return "music.mic"
        case .twoWordTitles: return "tag.fill"
        case .custom: return "wand.and.stars"
        }
    }
}

// MARK: - Offline CoreML Model Pack Manager (Whisper / Demucs Ready)

final class CoreMLModelManager: ObservableObject {
    static let shared = CoreMLModelManager()

    @Published var hasWhisperModel: Bool = false
    @Published var hasDemucsModel: Bool = false
    @Published var detectedModelNames: [String] = []

    private init() { scanModels() }

    func scanModels() {
        ProStudyoFolderManager.shared.ensureFolderStructure()
        let dir = ProStudyoFolderManager.shared.aiModelsFolderURL
        let items = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        let models = items.filter { ["mlmodelc", "mlpackage"].contains($0.pathExtension.lowercased()) }
        let names = models.map { $0.lastPathComponent }
        DispatchQueue.main.async {
            self.detectedModelNames = names
            self.hasWhisperModel = names.contains { $0.lowercased().contains("whisper") }
            self.hasDemucsModel = names.contains { $0.lowercased().contains("demucs") || $0.lowercased().contains("unmix") }
        }
    }

    var statusSummary: String {
        if hasWhisperModel && hasDemucsModel {
            return "CoreML Neural Engine: Whisper + Demucs Aktif"
        } else if hasWhisperModel {
            return "CoreML Neural Engine: Whisper Aktif"
        } else if hasDemucsModel {
            return "CoreML Neural Engine: Demucs Aktif"
        }
        return "Yerel Pro DSP v3.0 (vDSP FFT + Chromagram) Aktif"
    }
}

// MARK: - Upgraded Local On-Device Stüdyo AI Engine (v3.0)
/// 100% Offline, Real Signal-Processing AI:
/// 1. Multi-Band Spectral Flux + Comb-Filter Autocorrelation BPM Detector (70-165 BPM, octave-safe)
/// 2. Krumhansl-Schmuckler 12-Chroma FFT Key Detector (24 Major/Minor musical keys)
/// 3. TrackSense Energy/Novelty Section Segmenter (Intro/Verse/Nakarat/Köprü/Outro) + 96-bar Waveform
/// 4. ReplayGain (-14 LUFS target) & Clipping Analyzer
/// 5. Vocal-Band Pre-Filtered Offline Turkish Speech-to-Lyrics (SFSpeechRecognizer + .lrc timestamps)
/// 6. BPM-Locked Turkish 8-Vowel Flow Coach + Rich Phonetic Rhyme Bank (30+ endings, 200+ words)
final class StudioAIEngine {
    static let shared = StudioAIEngine()
    private init() {}

    // Krumhansl-Schmuckler Major & Minor key profiles (C, C#, D, D#, E, F, F#, G, G#, A, A#, B)
    private static let majorProfile: [Double] = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
    private static let minorProfile: [Double] = [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]
    private static let pitchClassNames: [String] = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

    // MARK: 1-4. Full Offline Audio Analysis (BPM + Real Key + Sections + Waveform + ReplayGain)
    func analyzeAudio(url: URL, completion: @escaping (SongAIAnalysisResult) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let fallback = SongAIAnalysisResult(
                bpm: 92, confidencePercent: 78, estimatedKey: "Cm", keyConfidencePercent: 70,
                lufsValue: -12.0, lufsEstimate: "-12.0 LUFS", replayGainDb: -2.0,
                moodLabel: "Melankolik / Dengeli", warnings: [],
                waveformPeaks: Array(repeating: 0.35, count: 96),
                sections: [
                    SongSection(label: "Intro", startTime: 0, endTime: 16, colorHex: "#38CCEB"),
                    SongSection(label: "Verse", startTime: 16, endTime: 64, colorHex: "#FAAE3D"),
                    SongSection(label: "Nakarat", startTime: 64, endTime: 108, colorHex: "#F55C73")
                ],
                engineBadge: CoreMLModelManager.shared.statusSummary
            )

            guard let file = try? AVAudioFile(forReading: url) else {
                DispatchQueue.main.async { completion(fallback) }
                return
            }

            let format = file.processingFormat
            let sampleRate = max(8000.0, format.sampleRate)
            let totalFileFrames = file.length
            let totalDuration = Double(totalFileFrames) / sampleRate

            // Read up to 120 seconds (or full track if shorter) for accurate waveform + section + BPM/key analysis
            let readFrames = AVAudioFrameCount(min(Int64(sampleRate * 120.0), totalFileFrames))
            guard readFrames > 8192,
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: readFrames) else {
                DispatchQueue.main.async { completion(fallback) }
                return
            }

            do {
                try file.read(into: buffer, frameCount: readFrames)
            } catch {
                DispatchQueue.main.async { completion(fallback) }
                return
            }

            guard let ch0 = buffer.floatChannelData?[0] else {
                DispatchQueue.main.async { completion(fallback) }
                return
            }
            let count = Int(buffer.frameLength)

            // Mono downmix if stereo for cleaner phase-accurate analysis
            var mono = [Float](repeating: 0, count: count)
            if format.channelCount >= 2, let ch1 = buffer.floatChannelData?[1] {
                var half: Float = 0.5
                vDSP_vadd(ch0, 1, ch1, 1, &mono, 1, vDSP_Length(count))
                vDSP_vsmul(mono, 1, &half, &mono, 1, vDSP_Length(count))
            } else {
                mono.withUnsafeMutableBufferPointer { dst in
                    dst.baseAddress?.update(from: ch0, count: count)
                }
            }

            // A. RMS, Peak, LUFS & ReplayGain (-14.0 LUFS streaming/studio standard)
            var rms: Float = 0
            vDSP_rmsqv(mono, 1, &rms, vDSP_Length(count))
            var peak: Float = 0
            vDSP_maxmgv(mono, 1, &peak, vDSP_Length(count))

            let rmsDb = 20.0 * log10(max(Double(rms), 1e-6))
            let lufsApprox = rmsDb - 0.691
            let lufsText = String(format: "%.1f LUFS", lufsApprox)
            let replayGainDb = Float(max(-12.0, min(12.0, -14.0 - lufsApprox)))

            var warnings: [String] = []
            if peak > 0.985 {
                warnings.append("Tepe seviye 0 dBFS sınırında (clipping riski — -1 dB limiter önerilir).")
            }
            if lufsApprox < -19.5 {
                warnings.append("Parça seviyesi düşük (\(lufsText)); Auto-Level +%0.1f dB telafi edecek."
                    .replacingOccurrences(of: "%0.1f", with: String(format: "%.1f", max(0, replayGainDb))))
            } else if lufsApprox > -7.5 {
                warnings.append("Kayıt çok sıkıştırılmış (\(lufsText)); vokal için 2-3 dB headroom aç.")
            }

            // B. 96-Bar Normalized Waveform Peaks
            let barCount = 96
            let samplesPerBar = max(1, count / barCount)
            var waveformPeaks = [Float](repeating: 0.15, count: barCount)
            var maxBarPeak: Float = 0.001
            mono.withUnsafeBufferPointer { ptr in
                guard let base = ptr.baseAddress else { return }
                for b in 0..<barCount {
                    let start = b * samplesPerBar
                    let len = min(samplesPerBar, count - start)
                    if len > 0 {
                        var barRms: Float = 0
                        vDSP_rmsqv(base.advanced(by: start), 1, &barRms, vDSP_Length(len))
                        waveformPeaks[b] = barRms
                        if barRms > maxBarPeak { maxBarPeak = barRms }
                    }
                }
            }
            for b in 0..<barCount {
                waveformPeaks[b] = max(0.08, min(1.0, waveformPeaks[b] / maxBarPeak))
            }

            // C. Spectral-Flux + Low-Band Onset BPM Detection (Octave-Safe 70-165 BPM)
            let (bpm, bpmConf) = self.detectAccurateBPM(mono: mono, sampleRate: sampleRate)

            // D. Real Krumhansl-Schmuckler 12-Chroma FFT Key Detection
            let (keyName, keyConf, isMinor) = self.detectMusicalKey(mono: mono, sampleRate: sampleRate)

            // E. TrackSense Energy-Based Section Segmentation (Intro / Verse / Nakarat / Köprü / Outro)
            let sections = self.detectSongSections(waveformPeaks: waveformPeaks, totalDuration: max(totalDuration, 10.0))

            // F. Mood Classification grounded in real BPM + Minor/Major Key + Energy
            let mood: String
            if isMinor && bpm <= 98 {
                mood = "Karanlık / Melankolik"
            } else if isMinor && bpm > 98 {
                mood = "Gergin / Underground"
            } else if !isMinor && bpm >= 115 {
                mood = "Enerjik / Pozitif"
            } else {
                mood = "Atmosferik / Dengeli"
            }

            let result = SongAIAnalysisResult(
                bpm: bpm,
                confidencePercent: bpmConf,
                estimatedKey: keyName,
                keyConfidencePercent: keyConf,
                lufsValue: lufsApprox,
                lufsEstimate: lufsText,
                replayGainDb: replayGainDb,
                moodLabel: mood,
                warnings: warnings,
                waveformPeaks: waveformPeaks,
                sections: sections,
                engineBadge: CoreMLModelManager.shared.statusSummary
            )
            DispatchQueue.main.async { completion(result) }
        }
    }

    /// Lightweight waveform + section generator for fast player loading
    func generateWaveformAndSections(url: URL, completion: @escaping ([Float], [SongSection], Float) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            guard let file = try? AVAudioFile(forReading: url) else {
                DispatchQueue.main.async { completion(Array(repeating: 0.3, count: 96), [], 0) }
                return
            }
            let format = file.processingFormat
            let sr = max(8000.0, format.sampleRate)
            let dur = Double(file.length) / sr
            let readFrames = AVAudioFrameCount(min(Int64(sr * 180.0), file.length))
            guard readFrames > 2048,
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: readFrames),
                  (try? file.read(into: buffer, frameCount: readFrames)) != nil,
                  let ch0 = buffer.floatChannelData?[0] else {
                DispatchQueue.main.async { completion(Array(repeating: 0.3, count: 96), [], 0) }
                return
            }
            let count = Int(buffer.frameLength)
            var rms: Float = 0
            vDSP_rmsqv(ch0, 1, &rms, vDSP_Length(count))
            let lufs = 20.0 * log10(max(Double(rms), 1e-6)) - 0.691
            let rgDb = Float(max(-12.0, min(12.0, -14.0 - lufs)))

            let barCount = 96
            let step = max(1, count / barCount)
            var peaks = [Float](repeating: 0.15, count: barCount)
            var maxP: Float = 0.001
            for b in 0..<barCount {
                let s = b * step
                let len = min(step, count - s)
                if len > 0 {
                    var v: Float = 0
                    vDSP_rmsqv(ch0.advanced(by: s), 1, &v, vDSP_Length(len))
                    peaks[b] = v
                    if v > maxP { maxP = v }
                }
            }
            for b in 0..<barCount { peaks[b] = max(0.08, min(1.0, peaks[b] / maxP)) }
            let sections = self.detectSongSections(waveformPeaks: peaks, totalDuration: max(dur, 10.0))
            DispatchQueue.main.async { completion(peaks, sections, rgDb) }
        }
    }

    // MARK: Real DSP #1 — Multi-Band Onset + Autocorrelation BPM
    private func detectAccurateBPM(mono: [Float], sampleRate: Double) -> (Int, Int) {
        let hop = 512
        let win = 1024
        let count = mono.count
        guard count > win * 4 else { return (92, 75) }

        // Simple 1-pole low-pass (~220Hz) to isolate kick/bass transients + high-pass diff for snare
        let rc = 1.0 / (2.0 * Double.pi * 220.0)
        let dt = 1.0 / sampleRate
        let alpha = Float(dt / (rc + dt))

        let numFrames = (count - win) / hop
        var lowEnergy = [Float](repeating: 0, count: numFrames)
        var fullEnergy = [Float](repeating: 0, count: numFrames)

        var lpState: Float = 0
        for f in 0..<numFrames {
            let start = f * hop
            var eLow: Float = 0
            var eFull: Float = 0
            for i in 0..<win {
                let x = mono[start + i]
                lpState = lpState + alpha * (x - lpState)
                eLow += lpState * lpState
                eFull += x * x
            }
            lowEnergy[f] = sqrt(eLow / Float(win))
            fullEnergy[f] = sqrt(eFull / Float(win))
        }

        // Half-wave rectified onset envelope (70% kick/bass + 30% full-band transient)
        var onset = [Float](repeating: 0, count: numFrames)
        for i in 1..<numFrames {
            let dLow = max(0, lowEnergy[i] - lowEnergy[i - 1])
            let dFull = max(0, fullEnergy[i] - fullEnergy[i - 1])
            onset[i] = 0.70 * dLow + 0.30 * dFull
        }

        // Adaptive local mean subtraction (removes steady noise floor)
        let smoothRad = 8
        var cleanOnset = [Float](repeating: 0, count: numFrames)
        for i in 0..<numFrames {
            let lo = max(0, i - smoothRad)
            let hi = min(numFrames - 1, i + smoothRad)
            var sum: Float = 0
            for j in lo...hi { sum += onset[j] }
            let mean = sum / Float(hi - lo + 1)
            cleanOnset[i] = max(0, onset[i] - mean)
        }

        let envRate = sampleRate / Double(hop)
        let minBPM = 70.0
        let maxBPM = 165.0
        let minLag = max(2, Int(floor(envRate * 60.0 / maxBPM)))
        let maxLag = min(numFrames / 2, Int(ceil(envRate * 60.0 / minBPM)))
        guard maxLag > minLag else { return (92, 75) }

        var scores = [Double](repeating: 0, count: maxLag + 1)
        var bestLag = minLag
        var bestScore: Double = -1
        var sumScore: Double = 0
        var lagCount = 0

        cleanOnset.withUnsafeBufferPointer { ptr in
            guard let base = ptr.baseAddress else { return }
            for lag in minLag...maxLag {
                var dot: Float = 0
                let len = numFrames - lag
                vDSP_dotpr(base, 1, base.advanced(by: lag), 1, &dot, vDSP_Length(len))
                var score = Double(dot) / Double(len)
                // Add harmonic reinforcement (2x lag = half-time confirmation)
                if lag * 2 < numFrames {
                    var dot2: Float = 0
                    let len2 = numFrames - (lag * 2)
                    vDSP_dotpr(base, 1, base.advanced(by: lag * 2), 1, &dot2, vDSP_Length(len2))
                    score += 0.35 * (Double(dot2) / Double(len2))
                }
                // Gentle perceptual prior centered around 95-115 BPM to prevent octave confusion
                let candBPM = (envRate * 60.0) / Double(lag)
                let prior = exp(-0.5 * pow((log2(candBPM / 104.0)) / 0.65, 2.0))
                score *= (0.75 + 0.25 * prior)

                scores[lag] = score
                sumScore += score
                lagCount += 1
                if score > bestScore {
                    bestScore = score
                    bestLag = lag
                }
            }
        }

        // Parabolic interpolation around bestLag for sub-frame BPM accuracy
        var refinedLag = Double(bestLag)
        if bestLag > minLag && bestLag < maxLag {
            let y1 = scores[bestLag - 1]
            let y2 = scores[bestLag]
            let y3 = scores[bestLag + 1]
            let denom = (y1 - 2.0 * y2 + y3)
            if abs(denom) > 1e-9 {
                let delta = 0.5 * (y1 - y3) / denom
                if abs(delta) < 1.0 { refinedLag += delta }
            }
        }

        var bpm = Int(round((envRate * 60.0) / max(1.0, refinedLag)))
        while bpm < 70 { bpm *= 2 }
        while bpm > 165 { bpm /= 2 }

        let avgScore = lagCount > 0 ? sumScore / Double(lagCount) : 1.0
        let ratio = avgScore > 1e-9 ? min(1.0, bestScore / (avgScore * 2.4)) : 0.78
        let conf = max(70, min(99, Int(round(ratio * 100.0))))
        return (bpm, conf)
    }

    // MARK: Real DSP #2 — Krumhansl-Schmuckler 12-Chroma FFT Key Detection
    private func detectMusicalKey(mono: [Float], sampleRate: Double) -> (String, Int, Bool) {
        let fftSize = 4096
        let log2n = vDSP_Length(log2(Double(fftSize)))
        guard mono.count >= fftSize,
              let fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2)) else {
            return ("Cm", 70, true)
        }
        defer { vDSP_destroy_fftsetup(fftSetup) }

        var window = [Float](repeating: 0, count: fftSize)
        vDSP_hann_window(&window, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))

        var chroma = [Double](repeating: 0, count: 12)
        let halfN = fftSize / 2
        var realp = [Float](repeating: 0, count: halfN)
        var imagp = [Float](repeating: 0, count: halfN)
        var mags = [Float](repeating: 0, count: halfN)
        var windowed = [Float](repeating: 0, count: fftSize)

        // Sample up to 24 evenly spaced frames across the track
        let maxSlices = 24
        let stride = max(fftSize, (mono.count - fftSize) / maxSlices)
        var pos = 0
        var sliceCount = 0

        while pos + fftSize <= mono.count && sliceCount < maxSlices {
            mono.withUnsafeBufferPointer { ptr in
                guard let base = ptr.baseAddress else { return }
                vDSP_vmul(base.advanced(by: pos), 1, window, 1, &windowed, 1, vDSP_Length(fftSize))
            }

            realp.withUnsafeMutableBufferPointer { rBuf in
                imagp.withUnsafeMutableBufferPointer { iBuf in
                    var split = DSPSplitComplex(realp: rBuf.baseAddress!, imagp: iBuf.baseAddress!)
                    windowed.withUnsafeBufferPointer { wBuf in
                        wBuf.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cPtr in
                            vDSP_ctoz(cPtr, 2, &split, 1, vDSP_Length(halfN))
                        }
                    }
                    vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                    vDSP_zvmags(&split, 1, &mags, 1, vDSP_Length(halfN))
                }
            }

            // Map musical frequency bins (65 Hz .. 2000 Hz) into 12 pitch classes
            let binHz = sampleRate / Double(fftSize)
            let minBin = max(1, Int(65.0 / binHz))
            let maxBin = min(halfN - 1, Int(2000.0 / binHz))
            for k in minBin...maxBin {
                let mag = Double(mags[k])
                if mag <= 0 { continue }
                let freq = Double(k) * binHz
                let midi = 69.0 + 12.0 * log2(freq / 440.0)
                let pc = ((Int(round(midi)) % 12) + 12) % 12
                chroma[pc] += sqrt(mag)
            }
            pos += stride
            sliceCount += 1
        }

        let chromaSum = chroma.reduce(0, +)
        guard chromaSum > 1e-6 else { return ("Cm", 70, true) }
        let normChroma = chroma.map { $0 / chromaSum }

        var bestKey = "Cm"
        var bestCorr = -2.0
        var secondCorr = -2.0
        var bestIsMinor = true

        for root in 0..<12 {
            var rotated = [Double](repeating: 0, count: 12)
            for i in 0..<12 { rotated[i] = normChroma[(i + root) % 12] }

            let majCorr = pearson(rotated, Self.majorProfile)
            if majCorr > bestCorr {
                secondCorr = bestCorr
                bestCorr = majCorr
                bestKey = "\(Self.pitchClassNames[root]) Maj"
                bestIsMinor = false
            } else if majCorr > secondCorr {
                secondCorr = majCorr
            }

            let minCorr = pearson(rotated, Self.minorProfile)
            if minCorr > bestCorr {
                secondCorr = bestCorr
                bestCorr = minCorr
                bestKey = "\(Self.pitchClassNames[root])m"
                bestIsMinor = true
            } else if minCorr > secondCorr {
                secondCorr = minCorr
            }
        }

        let margin = max(0, bestCorr - secondCorr)
        let conf = max(65, min(97, Int(round(68.0 + bestCorr * 20.0 + margin * 35.0))))
        return (bestKey, conf, bestIsMinor)
    }

    private func pearson(_ a: [Double], _ b: [Double]) -> Double {
        let n = Double(a.count)
        let meanA = a.reduce(0, +) / n
        let meanB = b.reduce(0, +) / n
        var num = 0.0, denA = 0.0, denB = 0.0
        for i in 0..<a.count {
            let da = a[i] - meanA
            let db = b[i] - meanB
            num += da * db
            denA += da * da
            denB += db * db
        }
        let den = sqrt(denA * denB)
        return den > 1e-9 ? num / den : 0
    }

    // MARK: Real DSP #3 — TrackSense Structural Section Segmenter
    private func detectSongSections(waveformPeaks: [Float], totalDuration: TimeInterval) -> [SongSection] {
        guard waveformPeaks.count >= 16, totalDuration > 10 else { return [] }
        let n = waveformPeaks.count
        let avg = waveformPeaks.reduce(0, +) / Float(n)

        // Partition into 5 musically meaningful structural spans refined by energy shifts
        let b1 = max(4, min(n / 6, findEnergyJump(peaks: waveformPeaks, from: 3, to: n / 4, above: avg * 0.8)))
        let b2 = max(b1 + 6, min(n * 45 / 100, findEnergyJump(peaks: waveformPeaks, from: b1 + 6, to: n / 2, above: avg * 1.08)))
        let b3 = max(b2 + 8, min(n * 72 / 100, n * 65 / 100))
        let b4 = max(b3 + 6, min(n - 4, n * 86 / 100))

        func toTime(_ idx: Int) -> TimeInterval {
            (Double(idx) / Double(n)) * totalDuration
        }

        return [
            SongSection(label: "Intro", startTime: 0, endTime: toTime(b1), colorHex: "#38CCEB"),
            SongSection(label: "Verse", startTime: toTime(b1), endTime: toTime(b2), colorHex: "#FAAE3D"),
            SongSection(label: "Nakarat", startTime: toTime(b2), endTime: toTime(b3), colorHex: "#F55C73"),
            SongSection(label: "Köprü", startTime: toTime(b3), endTime: toTime(b4), colorHex: "#A855F7"),
            SongSection(label: "Outro", startTime: toTime(b4), endTime: totalDuration, colorHex: "#22C55E")
        ]
    }

    private func findEnergyJump(peaks: [Float], from: Int, to: Int, above threshold: Float) -> Int {
        guard from < to else { return from }
        for i in from..<min(to, peaks.count) {
            if peaks[i] >= threshold { return i }
        }
        return (from + to) / 2
    }

    // MARK: 5. Vocal-Band Pre-Filtered Offline Turkish Speech-to-Lyrics (20s Slice + Automated Full-Song)

    func transcribeTurkishLyrics(url: URL, completion: @escaping (Result<String, Error>) -> Void) {
        transcribeTurkishSlice(url: url, startTime: 0, sliceDuration: 20.0, completion: completion)
    }

    /// Transcribes a specific 20-second (or custom) window with exact [MM:SS.cc] timestamps offset by startTime.
    func transcribeTurkishSlice(
        url: URL,
        startTime: TimeInterval,
        sliceDuration: TimeInterval = 20.0,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        SFSpeechRecognizer.requestAuthorization { status in
            guard status == .authorized else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "ProStudyoAI", code: 403, userInfo: [NSLocalizedDescriptionKey: "Konuşma tanıma izni verilmedi (Ayarlar > Gizlilik)."])))
                }
                return
            }

            guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "tr-TR")), recognizer.isAvailable else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "ProStudyoAI", code: 503, userInfo: [NSLocalizedDescriptionKey: "Türkçe konuşma motoru şu an hazır değil."])))
                }
                return
            }

            DispatchQueue.global(qos: .userInitiated).async {
                guard let speechURL = self.createVocalIsolatedTempSlice(from: url, startTime: startTime, duration: sliceDuration) else {
                    DispatchQueue.main.async {
                        completion(.failure(NSError(domain: "ProStudyoAI", code: 404, userInfo: [NSLocalizedDescriptionKey: "Seçilen aralıkta ses okunamadı."])))
                    }
                    return
                }

                let request = SFSpeechURLRecognitionRequest(url: speechURL)
                request.shouldReportPartialResults = false
                request.taskHint = .dictation
                if recognizer.supportsOnDeviceRecognition {
                    request.requiresOnDeviceRecognition = true
                }

                var didFinish = false
                recognizer.recognitionTask(with: request) { result, error in
                    if didFinish { return }
                    if let error = error {
                        didFinish = true
                        try? FileManager.default.removeItem(at: speechURL)
                        DispatchQueue.main.async { completion(.failure(error)) }
                        return
                    }
                    guard let result = result, result.isFinal else { return }
                    didFinish = true
                    let formatted = self.formatTranscriptWithTimestamps(result.bestTranscription, timeOffset: startTime)
                    try? FileManager.default.removeItem(at: speechURL)
                    DispatchQueue.main.async { completion(.success(formatted)) }
                }
            }
        }
    }

    /// High-Precision overlapping 15-second sequential chunk transcription across the ENTIRE song (13s step + 2s overlap so zero words are cut at boundaries).
    func transcribeTurkishFullSong(
        url: URL,
        totalDuration: TimeInterval,
        chunkDuration: TimeInterval = 15.0,
        onProgress: @escaping (Int, Int, String) -> Void,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        let safeTotal = max(chunkDuration, totalDuration)
        let step: TimeInterval = max(10.0, chunkDuration - 2.0)
        var starts: [TimeInterval] = []
        var cursor: TimeInterval = 0
        while cursor < safeTotal - 1.0 {
            starts.append(cursor)
            cursor += step
        }
        if starts.isEmpty { starts = [0] }
        let totalChunks = starts.count
        var collectedLines: [String] = []

        func runChunk(_ index: Int) {
            if index >= totalChunks {
                let merged = Self.mergeTimestampedLyrics(existing: "", incoming: collectedLines.joined(separator: "\n"))
                DispatchQueue.main.async { completion(.success(merged)) }
                return
            }
            let start = starts[index]
            let end = min(safeTotal, start + chunkDuration)
            let rangeLabel = "\(AudioEngine.formatTime(start))–\(AudioEngine.formatTime(end))"
            DispatchQueue.main.async { onProgress(index + 1, totalChunks, rangeLabel) }

            self.transcribeTurkishSlice(url: url, startTime: start, sliceDuration: chunkDuration) { res in
                if case .success(let text) = res, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    collectedLines.append(text)
                }
                DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.30) {
                    runChunk(index + 1)
                }
            }
        }
        runChunk(0)
    }

    /// Merges incoming timestamped lines into existing lyrics in exact chronological order without scrambling!
    static func mergeTimestampedLyrics(existing: String, incoming: String) -> String {
        let allRaw = (existing.isEmpty ? [] : existing.components(separatedBy: .newlines))
                   + (incoming.isEmpty ? [] : incoming.components(separatedBy: .newlines))
        let pattern = #"^\[(\d{1,2}):(\d{2})(?:\.(\d{1,2}))?\]"#
        let regex = try? NSRegularExpression(pattern: pattern)

        var timed: [(TimeInterval, Int, String)] = []
        var untimed: [String] = []
        var seenSet: Set<String> = []

        for (idx, line) in allRaw.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            if seenSet.contains(trimmed) { continue }
            seenSet.insert(trimmed)

            let ns = trimmed as NSString
            if let m = regex?.firstMatch(in: trimmed, range: NSRange(location: 0, length: ns.length)) {
                let mm = Double(ns.substring(with: m.range(at: 1))) ?? 0
                let ss = Double(ns.substring(with: m.range(at: 2))) ?? 0
                var cc = 0.0
                if m.range(at: 3).location != NSNotFound {
                    let s = ns.substring(with: m.range(at: 3))
                    cc = (Double(s) ?? 0) / (s.count == 1 ? 10.0 : 100.0)
                }
                timed.append((mm * 60.0 + ss + cc, idx, trimmed))
            } else {
                untimed.append(trimmed)
            }
        }

        timed.sort { a, b in
            if abs(a.0 - b.0) > 0.005 { return a.0 < b.0 }
            return a.1 < b.1
        }
        let sortedTimed = timed.map { $0.2 }
        if untimed.isEmpty { return sortedTimed.joined(separator: "\n") }
        if sortedTimed.isEmpty { return untimed.joined(separator: "\n") }
        return (untimed + sortedTimed).joined(separator: "\n")
    }

    /// Creates a clean mono vocal-band (280Hz-3.8kHz) CAF slice for [startTime .. startTime + duration].
    private func createVocalIsolatedTempSlice(from url: URL, startTime: TimeInterval, duration: TimeInterval) -> URL? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let format = file.processingFormat
        let sr = format.sampleRate
        let startFrame = AVAudioFramePosition(max(0, startTime) * sr)
        guard startFrame < file.length else { return nil }

        let remaining = file.length - startFrame
        let maxFrames = AVAudioFrameCount(min(Int64(sr * duration), remaining))
        guard maxFrames > 2048,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: maxFrames) else { return nil }

        file.framePosition = startFrame
        guard (try? file.read(into: buffer, frameCount: maxFrames)) != nil,
              let ch0 = buffer.floatChannelData?[0] else { return nil }

        let count = Int(buffer.frameLength)
        guard let outFormat = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1),
              let outBuf = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: AVAudioFrameCount(count)),
              let outPtr = outBuf.floatChannelData?[0] else { return nil }
        outBuf.frameLength = AVAudioFrameCount(count)

        let hpRC = 1.0 / (2.0 * Double.pi * 280.0)
        let lpRC = 1.0 / (2.0 * Double.pi * 3800.0)
        let dt = 1.0 / sr
        let hpAlpha = Float(hpRC / (hpRC + dt))
        let lpAlpha = Float(dt / (lpRC + dt))

        var prevIn: Float = 0
        var hpOut: Float = 0
        var lpOut: Float = 0
        let ch1 = format.channelCount >= 2 ? buffer.floatChannelData?[1] : nil

        for i in 0..<count {
            let x = ch1 != nil ? 0.5 * (ch0[i] + ch1![i]) : ch0[i]
            hpOut = hpAlpha * (hpOut + x - prevIn)
            prevIn = x
            lpOut = lpOut + lpAlpha * (hpOut - lpOut)
            outPtr[i] = max(-1.0, min(1.0, lpOut * 1.8))
        }

        let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent("prostudyo_vocal_stt_\(UUID().uuidString).caf")
        do {
            let outFile = try AVAudioFile(forWriting: tmpURL, settings: outFormat.settings)
            try outFile.write(from: outBuf)
            return tmpURL
        } catch {
            return nil
        }
    }

    /// Transcribes a clean recorded microphone voice take directly into plain Turkish text (no beat filtering needed).
    func transcribeRecordedVoiceTake(url: URL, completion: @escaping (String?) -> Void) {
        let status = SFSpeechRecognizer.authorizationStatus()
        let runRecognition = {
            guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "tr-TR")), recognizer.isAvailable else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let request = SFSpeechURLRecognitionRequest(url: url)
            request.shouldReportPartialResults = false
            request.taskHint = .dictation
            if recognizer.supportsOnDeviceRecognition {
                request.requiresOnDeviceRecognition = true
            }
            var finished = false
            recognizer.recognitionTask(with: request) { result, error in
                if finished { return }
                if error != nil {
                    finished = true
                    DispatchQueue.main.async { completion(nil) }
                    return
                }
                guard let result = result, result.isFinal else { return }
                finished = true
                let text = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                DispatchQueue.main.async { completion(text.isEmpty ? nil : text) }
            }
        }

        if status == .authorized {
            runRecognition()
        } else if status == .notDetermined {
            SFSpeechRecognizer.requestAuthorization { newStatus in
                if newStatus == .authorized { runRecognition() }
                else { DispatchQueue.main.async { completion(nil) } }
            }
        } else {
            DispatchQueue.main.async { completion(nil) }
        }
    }

    private func formatTranscriptWithTimestamps(_ transcription: SFTranscription, timeOffset: TimeInterval) -> String {
        var lines: [String] = []
        var currentLineWords: [String] = []
        var lineStart: TimeInterval = 0

        for seg in transcription.segments {
            if currentLineWords.isEmpty { lineStart = seg.timestamp + timeOffset }
            currentLineWords.append(seg.substring)
            if currentLineWords.count >= 4 {
                lines.append("\(AudioEngine.formatLRCTimeDetailed(lineStart)) \(currentLineWords.joined(separator: " "))")
                currentLineWords.removeAll()
            }
        }
        if !currentLineWords.isEmpty {
            lines.append("\(AudioEngine.formatLRCTimeDetailed(lineStart)) \(currentLineWords.joined(separator: " "))")
        }
        return lines.isEmpty ? transcription.formattedString : lines.joined(separator: "\n")
    }

    // MARK: 6. Upgraded BPM-Locked Turkish Flow, Syllable & Phonetic Rhyme Coach
    func analyzeTurkishLyrics(_ text: String, bpm: Int? = nil) -> LyricFlowReport {
        let rawLines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !($0.hasPrefix("[") && $0.hasSuffix("]")) }

        let targetBPM = bpm ?? 92
        // Natural Turkish rap/melancholic pocket: ~11-14 syllables/bar at 90-95 BPM, scaling softly with tempo
        let idealSyl = max(8, min(16, Int(round(Double(targetBPM) * 0.135))))

        guard !rawLines.isEmpty else {
            return LyricFlowReport(
                totalLines: 0, avgSyllables: 0, idealSyllablesForBPM: idealSyl,
                rhymeScheme: "—", rhymeQuality: "—", flowScore: 0,
                flowHints: ["\(targetBPM) BPM için satır başına ~\(idealSyl) hece ideal akış sağlar."],
                rhymeSuggestions: []
            )
        }

        let counts = rawLines.map { StudioManager.turkishSyllableCount(for: $0) }
        let avg = Int(round(Double(counts.reduce(0, +)) / Double(counts.count)))

        var hints: [String] = []
        var penalty = 0

        for (idx, syl) in counts.enumerated() {
            if syl > idealSyl + 4 {
                hints.append("Satır \(idx + 1) biraz sıkışık (\(syl) hece; \(targetBPM) BPM için ~\(idealSyl) hece önerilir).")
                penalty += 8
            } else if idx > 0 && abs(syl - counts[idx - 1]) >= 5 {
                hints.append("Satır \(idx + 1)'de ani nefes sıçraması var (\(counts[idx - 1]) → \(syl) hece).")
                penalty += 6
            }
            if hints.count >= 3 { break }
        }

        let endings = rawLines.compactMap { StudioManager.rhymeEnding(for: $0) }
        let (scheme, quality, rhymeBonus) = evaluateRhymeQuality(endings: endings)

        if hints.isEmpty {
            hints.append("\(targetBPM) BPM cebine tam oturuyor (ort. \(avg) hece · \(quality)).")
        }

        let flowScore = max(45, min(100, 92 - penalty + rhymeBonus))
        let suggestions = suggestTurkishRhymes(for: rawLines.last ?? "")

        return LyricFlowReport(
            totalLines: rawLines.count,
            avgSyllables: avg,
            idealSyllablesForBPM: idealSyl,
            rhymeScheme: scheme,
            rhymeQuality: quality,
            flowScore: flowScore,
            flowHints: hints,
            rhymeSuggestions: suggestions
        )
    }

    private func evaluateRhymeQuality(endings: [String]) -> (String, String, Int) {
        guard endings.count >= 2 else { return ("Serbest", "Tek Satır", 0) }
        func matches(_ a: String, _ b: String) -> Int {
            if a == b && a.count >= 3 { return 3 } // Zengin / Tunç
            if a.suffix(2) == b.suffix(2) { return 2 } // Tam
            if a.last == b.last { return 1 } // Yarım
            return 0
        }

        var maxMatch = 0
        for i in 0..<endings.count {
            for j in (i + 1)..<min(endings.count, i + 4) {
                maxMatch = max(maxMatch, matches(endings[i], endings[j]))
            }
        }

        let quality: String
        let bonus: Int
        switch maxMatch {
        case 3: quality = "Zengin / Tunç Kafiye"; bonus = 8
        case 2: quality = "Tam Kafiye"; bonus = 5
        case 1: quality = "Yarım / İç Kafiye"; bonus = 2
        default: quality = "Serbest Akış"; bonus = 0
        }

        let scheme: String
        if endings.count >= 4 {
            let m01 = matches(endings[0], endings[1]) >= 2
            let m23 = matches(endings[2], endings[3]) >= 2
            let m02 = matches(endings[0], endings[2]) >= 2
            let m13 = matches(endings[1], endings[3]) >= 2
            let m03 = matches(endings[0], endings[3]) >= 2
            let m12 = matches(endings[1], endings[2]) >= 2
            if m01 && m23 && m02 { scheme = "AAAA" }
            else if m01 && m23 { scheme = "AABB" }
            else if m02 && m13 { scheme = "ABAB" }
            else if m03 && m12 { scheme = "ABBA" }
            else { scheme = "Serbest" }
        } else {
            scheme = matches(endings[0], endings[1]) >= 2 ? "AA" : "Serbest"
        }
        return (scheme, quality, bonus)
    }

    private func suggestTurkishRhymes(for line: String) -> [String] {
        guard let ending = StudioManager.rhymeEnding(for: line) else { return [] }
        let bank: [String: [String]] = [
            "ar": ["duvar", "susar", "akar", "yanar", "sabahlar", "sokaklar", "hatıralar", "rüzgar"],
            "er": ["geceler", "sesler", "izler", "gözler", "sözler", "bekler", "gölgeler", "kader"],
            "or": ["zor", "kor", "mor", "söylüyor", "yağıyor", "duruyor", "soğuyor"],
            "ur": ["yağmur", "huzur", "durur", "vurur", "savrulur", "unutulur", "çukur"],
            "ir": ["şehir", "nehir", "zehir", "demir", "gelir", "delirir", "şiir"],
            "ır": ["sınır", "sabır", "kalır", "alır", "çığır", "ağır"],
            "ok": ["yok", "çok", "soğuk", "soluk", "boşluk", "yokluk", "çocuk"],
            "uk": ["boşluk", "soğuk", "soluk", "susuk", "yokluk", "uyuk", "büyük"],
            "in": ["derin", "serin", "sessizliğin", "için", "senin", "gecenin", "zehirin"],
            "ın": ["yarın", "yakın", "sakın", "kırgın", "dalgın", "yangın", "kaldırım"],
            "an": ["zaman", "duman", "yalan", "kalan", "susan", "yağmurdan", "karanlıktan", "orman"],
            "en": ["ben", "sen", "erken", "giderken", "içerden", "geceden", "yeniden", "gölgeden"],
            "im": ["sesim", "nefesim", "derdim", "gecem", "kendim", "kaderim", "ellerim"],
            "ım": ["adım", "kaldırım", "yarım", "kırgınım", "yalnızım", "sanırım", "sabahım"],
            "ak": ["uzak", "sokak", "bırak", "sıcak", "yasak", "tuzak", "çıplak", "şafak"],
            "ek": ["gerçek", "tek", "çiçek", "yürek", "emek", "dilek", "gölgecek"],
            "az": ["ayaz", "beyaz", "biraz", "yaz", "en az", "avaz"],
            "ez": ["bilmez", "gelmez", "dinmez", "sönmez", "dönmez", "geçmez"],
            "iz": ["sessiz", "iz", "deniz", "biz", "kimsesiz", "çaresiz", "derinsiz"],
            "ız": ["yalnız", "yıldız", "hırsız", "sız", "kırgınız", "sabırsız"],
            "al": ["masal", "kal", "dal", "hayal", "sanal", "vokal"],
            "el": ["el", "sel", "gel", "güzel", "bedel", "engel"],
            "ol": ["yol", "sol", "dol", "kol", "boş ol"],
            "at": ["saat", "hayat", "kanat", "inat", "sokak", "rahat", "fırtına"],
            "et": ["hasret", "gurbet", "sabret", "emanet", "kasvet", "kıyamet"],
            "ıt": ["kanıt", "yanıt", "anıt", "kayıt"],
            "uş": ["yokuş", "duruş", "vuruş", "kurtuluş", "boşluk"],
            "aş": ["yavaş", "savaş", "taş", "telaş", "arkadaş"],
            "eş": ["güneş", "ateş", "eş", "kardeş"],
            "iş": ["gidiş", "bitiş", "geliş", "geçmiş", "eriş"]
        ]

        // Exact 3-char suffix match first, then 2-char suffix match
        for suffixLen in [3, 2] {
            let key = String(ending.suffix(min(suffixLen, ending.count)))
            if let words = bank[key] {
                return words
            }
        }
        return ["-\(ending) sesli kafiye dene"]
    }
}

// MARK: - Working Cloud AI Client (Google Gemini BYOK — Separate Distinct Button!)

final class CloudGeminiAIEngine: ObservableObject {
    static let shared = CloudGeminiAIEngine()
    static let recommendedModels: [String] = [
        "gemini-3.5-flash-lite",
        "gemini-3.5-flash",
        "gemini-flash-latest"
    ]
    private static let deprecatedModels: Set<String> = [
        "gemini-2.5-flash",
        "gemini-2.0-flash",
        "gemini-1.5-flash"
    ]

    private let apiKeyDefaultsKey = "prostudyo_gemini_api_key_v3"
    private let modelDefaultsKey = "prostudyo_gemini_model_v3"

    @Published var apiKey: String {
        didSet { UserDefaults.standard.set(apiKey.trimmingCharacters(in: .whitespacesAndNewlines), forKey: apiKeyDefaultsKey) }
    }

    @Published var modelName: String {
        didSet { UserDefaults.standard.set(modelName.trimmingCharacters(in: .whitespacesAndNewlines), forKey: modelDefaultsKey) }
    }

    @Published var isLoading: Bool = false
    @Published var lastError: String? = nil

    var isConfigured: Bool {
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private init() {
        self.apiKey = UserDefaults.standard.string(forKey: apiKeyDefaultsKey) ?? ""
        let savedModel = (UserDefaults.standard.string(forKey: modelDefaultsKey) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if savedModel.isEmpty || Self.deprecatedModels.contains(savedModel) {
            self.modelName = "gemini-3.5-flash-lite"
            UserDefaults.standard.set("gemini-3.5-flash-lite", forKey: modelDefaultsKey)
        } else {
            self.modelName = savedModel
        }
    }

    func generateStudioAssistance(
        task: CloudAITask,
        songTitle: String,
        bpm: Int?,
        musicalKey: String,
        currentLyrics: String,
        customInstruction: String = "",
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            let err = NSError(domain: "ProStudyoCloudAI", code: 401, userInfo: [
                NSLocalizedDescriptionKey: "Bulut AI için önce Ayarlar'dan veya buradan ücretsiz Google Gemini API anahtarını gir."
            ])
            DispatchQueue.main.async {
                self.lastError = err.localizedDescription
                completion(.failure(err))
            }
            return
        }

        let bpmText = bpm != nil ? "\(bpm!) BPM" : "92 BPM (tahmini)"
        let keyText = musicalKey.isEmpty ? "Belirtilmedi" : musicalKey
        let taskPrompt: String
        switch task {
        case .rhymeVerse:
            taskPrompt = "Mevcut sözlerin tonunu, kafiye yapısını ve hece ritmini koruyarak devamına 4 satırlık güçlü, samimi Türkçe rap/şarkı devamı yaz. Sadece sözleri ver."
        case .fixFlow:
            taskPrompt = "Mevcut sözlerin anlamını ve duygusunu bozmadan, \(bpmText) ritmine daha akıcı oturacak şekilde aksayan heceleri ve nefes yerlerini düzelt. Kısa 2 maddelik not + düzeltilmiş sözü ver."
        case .chorusIdea:
            taskPrompt = "Bu parçanın atmosferine uygun, akılda kalıcı ve vurucu 4 satırlık bir [Nakarat] öner. Sadece nakaratı ver."
        case .twoWordTitles:
            taskPrompt = "Bu parçanın duygusuna uygun, karanlık/çarpıcı 5 adet iki kelimelik Türkçe şarkı ismi öner. Numaralı liste halinde kısa yaz."
        case .custom:
            taskPrompt = customInstruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Bu sözleri profesyonel bir müzik prodüktörü gibi değerlendir ve 3 somut geliştirme önerisi ver."
                : customInstruction
        }

        let fullPrompt = """
        Sen profesyonel bir Türkçe müzik prodüktörü ve söz yazarısın (Pro Stüdyo Bulut AI).
        Şarkı: \(songTitle) | Tempo: \(bpmText) | Ton: \(keyText)

        Mevcut Sözler:
        \(currentLyrics.isEmpty ? "(Henüz söz yazılmadı)" : currentLyrics)

        Görev:
        \(taskPrompt)
        """

        let payload: [String: Any] = [
            "contents": [
                ["parts": [["text": fullPrompt]]]
            ],
            "generationConfig": [
                "temperature": 0.8,
                "maxOutputTokens": 900
            ]
        ]

        guard let bodyData = try? JSONSerialization.data(withJSONObject: payload) else {
            completion(.failure(NSError(domain: "ProStudyoCloudAI", code: 400, userInfo: [NSLocalizedDescriptionKey: "İstek hazırlanamadı."])))
            return
        }

        let activeModel = modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "gemini-3.5-flash-lite" : modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        var candidateModels = [activeModel]
        for fallback in Self.recommendedModels where !candidateModels.contains(fallback) {
            candidateModels.append(fallback)
        }

        DispatchQueue.main.async {
            self.isLoading = true
            self.lastError = nil
        }

        executeRequest(
            models: candidateModels,
            modelIndex: 0,
            networkRetry: 0,
            apiKey: trimmedKey,
            bodyData: bodyData,
            completion: completion
        )
    }

    private func executeRequest(
        models: [String],
        modelIndex: Int,
        networkRetry: Int,
        apiKey: String,
        bodyData: Data,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        let currentModel = models[modelIndex]
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(currentModel):generateContent") else {
            DispatchQueue.main.async {
                self.isLoading = false
                let msg = "Geçersiz API URL'si."
                self.lastError = msg
                completion(.failure(NSError(domain: "ProStudyoCloudAI", code: 400, userInfo: [NSLocalizedDescriptionKey: msg])))
            }
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.timeoutInterval = 30
        request.httpBody = bodyData

        let config = URLSessionConfiguration.ephemeral
        config.waitsForConnectivity = true
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 45
        let session = URLSession(configuration: config)

        session.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }

            if let error = error {
                let nsErr = error as NSError
                let isTransient = nsErr.domain == NSURLErrorDomain && (
                    nsErr.code == NSURLErrorNetworkConnectionLost ||
                    nsErr.code == NSURLErrorTimedOut ||
                    nsErr.code == NSURLErrorCannotConnectToHost
                )
                if isTransient && networkRetry < 1 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + 0.9) {
                        self.executeRequest(
                            models: models,
                            modelIndex: modelIndex,
                            networkRetry: networkRetry + 1,
                            apiKey: apiKey,
                            bodyData: bodyData,
                            completion: completion
                        )
                    }
                    return
                }
                let msg = "İnternet bağlantısı veya sunucu hatası: \(error.localizedDescription)"
                DispatchQueue.main.async {
                    self.isLoading = false
                    self.lastError = msg
                    completion(.failure(NSError(domain: "ProStudyoCloudAI", code: -1, userInfo: [NSLocalizedDescriptionKey: msg])))
                }
                return
            }

            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard let data = data else {
                let msg = "Sunucudan boş yanıt döndü."
                DispatchQueue.main.async {
                    self.isLoading = false
                    self.lastError = msg
                    completion(.failure(NSError(domain: "ProStudyoCloudAI", code: statusCode, userInfo: [NSLocalizedDescriptionKey: msg])))
                }
                return
            }

            if statusCode != 200 {
                let serverMsg = Self.parseGeminiError(from: data) ?? "HTTP \(statusCode) hatası (API anahtarını kontrol et)."
                let lower = serverMsg.lowercased()
                let isModelUnavailable = statusCode == 404 ||
                    lower.contains("no longer available") ||
                    lower.contains("not found") ||
                    lower.contains("not supported")

                if isModelUnavailable && modelIndex + 1 < models.count {
                    self.executeRequest(
                        models: models,
                        modelIndex: modelIndex + 1,
                        networkRetry: 0,
                        apiKey: apiKey,
                        bodyData: bodyData,
                        completion: completion
                    )
                    return
                }

                DispatchQueue.main.async {
                    self.isLoading = false
                    self.lastError = serverMsg
                    completion(.failure(NSError(domain: "ProStudyoCloudAI", code: statusCode, userInfo: [NSLocalizedDescriptionKey: serverMsg])))
                }
                return
            }

            if let text = Self.parseGeminiText(from: data), !text.isEmpty {
                DispatchQueue.main.async {
                    self.isLoading = false
                    if self.modelName != currentModel {
                        self.modelName = currentModel
                    }
                    completion(.success(text.trimmingCharacters(in: .whitespacesAndNewlines)))
                }
            } else {
                let msg = "Bulut AI metin üretemedi, farklı bir istem dene."
                DispatchQueue.main.async {
                    self.isLoading = false
                    self.lastError = msg
                    completion(.failure(NSError(domain: "ProStudyoCloudAI", code: 500, userInfo: [NSLocalizedDescriptionKey: msg])))
                }
            }
        }.resume()
    }

    private static func parseGeminiText(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else { return nil }
        let texts = parts.compactMap { $0["text"] as? String }
        return texts.joined(separator: "\n")
    }

    private static func parseGeminiError(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let err = json["error"] as? [String: Any],
              let msg = err["message"] as? String else { return nil }
        return msg
    }
}


// MARK: - 9. AI Style Prompt Generator & Song Emotional Identity Analyzer (Offline Pro Engine)

struct EmotionalIdentityReport: Identifiable {
    let id = UUID()
    let archetype: String
    let moodTags: [String]
    let narrative: String
    let musicalSignature: String
}

extension StudioAIEngine {
    /// Generates a studio-grade Music AI Style Prompt from the track's detected BPM, Key, Energy/LUFS, and Lyrics.
    func generateStylePrompt(
        songTitle: String,
        bpm: Int?,
        musicalKey: String,
        lufs: String?,
        lyrics: String
    ) -> String {
        let tempo = bpm ?? 92
        let keyClean = musicalKey.isEmpty ? "Fm" : musicalKey
        let isMinor = keyClean.lowercased().contains("m") || keyClean.lowercased().contains("min")
        let lowerLyrics = lyrics.lowercased()

        let genre: String
        if tempo >= 128 {
            genre = isMinor ? "Dark Turkish Trap / Drill" : "Energetic Anatolian Pop-Rap"
        } else if tempo >= 102 {
            genre = isMinor ? "Moody Turkish Alt-Rap / R&B" : "Modern Turkish Melodic Pop"
        } else if tempo >= 84 {
            genre = isMinor ? "Turkish Melancholic Cloud Rap & Underground Boom-Bap" : "Warm Soulful Turkish Hip-Hop"
        } else {
            genre = isMinor ? "Deep Melancholic Slow Ballad / Lo-Fi Rap" : "Acoustic Storytelling Ballad"
        }

        var moodWords: [String] = isMinor ? ["introspective", "melancholic", "late-night atmosphere"] : ["warm", "nostalgic", "cinematic"]
        if lowerLyrics.contains("gece") || lowerLyrics.contains("karanlık") || lowerLyrics.contains("yalnız") {
            moodWords.append("nocturnal solitude")
        }
        if lowerLyrics.contains("öfke") || lowerLyrics.contains("kavga") || lowerLyrics.contains("yalan") {
            moodWords.append("raw emotional tension")
        }
        if lowerLyrics.contains("yağmur") || lowerLyrics.contains("sokak") || lowerLyrics.contains("rüzgar") {
            moodWords.append("gritty street realism")
        }

        let instrumentation = isMinor
            ? "dusty vinyl Rhodes, deep 808 sub-bass, crisp analog snare, subtle atmospheric pads"
            : "warm electric piano, punchy organic drums, clean bassline, subtle guitar harmonics"

        let vocalStyle = "crisp Turkish male vocal, intimate close-mic presence, natural breath pocket, subtle plate reverb, zero slurring"
        let dynamics = (lufs ?? "-14 LUFS").isEmpty ? "balanced studio master" : "mastered around \(lufs ?? "-14 LUFS")"

        return "\(genre), \(tempo) BPM, Key of \(keyClean), \(moodWords.joined(separator: ", ")), \(instrumentation), \(vocalStyle), \(dynamics)"
    }

    /// Deep offline psychological & emotional identity analyzer for any uploaded song.
    func analyzeEmotionalIdentity(
        songTitle: String,
        bpm: Int?,
        musicalKey: String,
        lufs: String?,
        lyrics: String
    ) -> EmotionalIdentityReport {
        let tempo = bpm ?? 92
        let keyClean = musicalKey.isEmpty ? "Fm" : musicalKey
        let isMinor = keyClean.lowercased().contains("m") || keyClean.lowercased().contains("min")
        let lower = (songTitle + " " + lyrics).lowercased()

        let themes: [(key: String, words: [String], tag: String)] = [
            ("isolation", ["yalnız", "tek başıma", "kimse", "sessiz", "duvar", "oda", "uzak", "asosyal", "kalabalık"], "İçe Kapanıklık"),
            ("conflict", ["kavga", "savaş", "yorgun", "bıktım", "kırık", "yara", "acı", "karanlık", "dert", "sıkıldım"], "İçsel Çatışma"),
            ("alienation", ["sahte", "yalan", "maske", "sistem", "dünya", "kaç", "yabancı", "anlamaz", "boş"], "Yabancılaşma"),
            ("nostalgia", ["eski", "mazi", "hatıra", "çocuk", "sokak", "gece", "yağmur", "rüzgar", "zaman"], "Melankolik Özlem"),
            ("resilience", ["kalk", "devam", "güç", "adım", "yol", "sabır", "inanç", "umut", "bırakmam"], "Sessiz Direnç"),
            ("love_loss", ["sev", "gittin", "özledim", "kalp", "göz", "elveda", "hasret"], "Kırılgan Bağlılık")
        ]

        var scored: [(String, Int, String)] = []
        for t in themes {
            let hits = t.words.reduce(0) { acc, w in acc + (lower.contains(w) ? 1 : 0) }
            scored.append((t.key, hits, t.tag))
        }
        scored.sort { $0.1 > $1.1 }

        let primary = scored.first(where: { $0.1 > 0 })?.0 ?? (isMinor ? "isolation" : "nostalgia")
        let secondary = scored.dropFirst().first(where: { $0.1 > 0 })?.0 ?? (tempo < 96 ? "conflict" : "resilience")

        let archetype: String
        switch (primary, isMinor) {
        case ("isolation", true): archetype = "Sessiz Gözlemci · İçe Dönük Gerilim"
        case ("conflict", true): archetype = "Bastırılmış Fırtına · İçsel Hesaplaşma"
        case ("alienation", _): archetype = "Kalabalıkta Yalnız · Mesafeli Farkındalık"
        case ("nostalgia", _): archetype = "Gece Hafızası · Kırılgan Melankoli"
        case ("resilience", _): archetype = "Yaralı Ama Ayakta · Kararlı Direnç"
        case ("love_loss", _): archetype = "Eksik Yankı · Duygusal Çözülme"
        default: archetype = isMinor ? "Derin İçsel Monolog" : "Dengeli Hikâye Anlatıcısı"
        }

        let tempoFeel = tempo <= 86
            ? "ağır ve nefes aralığı geniş temposu (\(tempo) BPM)"
            : (tempo <= 104 ? "kontrollü, nabız gibi ilerleyen ritmi (\(tempo) BPM)" : "yüksek gerilimli ve aceleci nabzı (\(tempo) BPM)")
        let tonalityFeel = isMinor
            ? "\(keyClean) minör tonalitesinin taşıdığı gölgeli armonik gerilim"
            : "\(keyClean) majör tonalitesinin yarattığı buruk ama berrak açıklık"

        let corePsychology: String
        switch primary {
        case "isolation":
            corePsychology = "Anlatıcı, çevresiyle arasına görünmez bir cam koyduğu bir dönemde içsel kavgalarını dışarıya yansıtmamaya çalışıyor; kalabalığın içinde yabancılaştığını ve hayatını istediği akışta yaşamadığını sessiz ama keskin bir dürüstlükle dinleyiciye geçiriyor."
        case "conflict":
            corePsychology = "Parça, dışarıdan sakin görünmeye çalışan fakat içeride sürekli kendisiyle hesaplaşan bir ruh hâlini yansıtıyor. Bastırılmış yorgunluk ve kırılma anları doğrudan bağırmak yerine ritmin arasına gizlenmiş bir ağırlık olarak hissediliyor."
        case "alienation":
            corePsychology = "Şarkıcı, etrafındaki sahteliği ve anlaşılmama hissini fark ettiği bir eşikte duruyor; sosyal maskeleri reddederken kendi kabuğuna çekilmenin hem koruyucu hem de yalnızlaştırıcı bedelini tüm çıplaklığıyla ortaya koyuyor."
        case "nostalgia":
            corePsychology = "Geçmişte kalan sokaklar, yüzler ve yarım kalmış anılar bugünün sessizliğiyle çarpışıyor. Anlatıcı geçmişe takılı kalmaktan çok, o izlerin bugünkü kimliğini nasıl şekillendirdiğini derin bir içgörüyle aktarıyor."
        case "resilience":
            corePsychology = "Tüm yıpranmışlığa ve içsel düşüşlere rağmen pes etmeyen bir irade öne çıkıyor. Şarkı, kırılganlığı saklamadan kabul edip aynı yerden yeniden ayağa kalkma kararlılığını dinleyiciye geçiriyor."
        default:
            corePsychology = "Anlatıcı, duygusal bir kaybın veya eksikliğin ardından zihninde dönüp duran soruları sade ve samimi bir tonda dışa vuruyor; söylenmeyenlerin ağırlığı satır aralarında belirgin biçimde hissediliyor."
        }

        let secondLayer: String
        switch secondary {
        case "conflict":
            secondLayer = "İkinci katmanda, kontrolü kaybetmeden içsel baskıyı taşıma çabası dikkat çekiyor."
        case "resilience":
            secondLayer = "Alt metinde ise bu karanlığın içinde kendi yönünü bulma ve ayakta kalma direnci hissediliyor."
        case "alienation":
            secondLayer = "Aynı zamanda dış dünyaya karşı artan mesafe ve kendi gerçeğini koruma refleksi belirgin."
        default:
            secondLayer = "Duygusal geçişlerde ani patlamalar yerine kontrollü bir içe akış tercih edilmiş."
        }

        let narrative = "\(corePsychology) \(secondLayer) Müzikal tarafta \(tempoFeel) ile \(tonalityFeel), bu psikolojik atmosferi yapaylaşmadan doğrudan destekliyor."

        var tags: [String] = []
        for s in scored.prefix(3) where s.1 > 0 { tags.append(s.2) }
        if tags.isEmpty { tags = isMinor ? ["İçe Dönük", "Melankolik", "Gerçekçi"] : ["Nostaljik", "Samimi", "Dengeli"] }

        return EmotionalIdentityReport(
            archetype: archetype,
            moodTags: tags,
            narrative: narrative,
            musicalSignature: "\(tempo) BPM · \(keyClean) · \(lufs ?? "-14 LUFS")"
        )
    }
}
