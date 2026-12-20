import SwiftUI
import AVFoundation

// MARK: - Sütun 4: 4-Stem Gelişmiş Ayırıcı (Vokal / Davul / Bas / Diğer) + Mastering Metresi + Çoklu Format Paketi

struct FourStemResult {
    let vocalURL: URL
    let bassURL: URL
    let drumsURL: URL
    let otherURL: URL
    let duration: TimeInterval
}

struct MasteringMeterSnapshot {
    let integratedLUFS: Double
    let truePeakDBTP: Double
    let dynamicRangeDB: Double
    let phaseCorrelation: Double   // -1.0 ... +1.0
    let spotifyReady: Bool
    let appleMusicReady: Bool
}

final class FourStemSeparatorEngine: ObservableObject {
    static let shared = FourStemSeparatorEngine()

    @Published var isProcessing: Bool = false
    @Published var progress: Double = 0.0
    @Published var isPlaying: Bool = false

    @Published var vocalGain: Float = 1.0
    @Published var drumsGain: Float = 1.0
    @Published var bassGain: Float = 1.0
    @Published var otherGain: Float = 1.0

    @Published var muteVocal: Bool = false
    @Published var muteDrums: Bool = false
    @Published var muteBass: Bool = false
    @Published var muteOther: Bool = false

    private let engine = AVAudioEngine()
    private let pVocal = AVAudioPlayerNode()
    private let pDrums = AVAudioPlayerNode()
    private let pBass = AVAudioPlayerNode()
    private let pOther = AVAudioPlayerNode()
    private var activeStems: FourStemResult? = nil

    private init() {
        for p in [pVocal, pDrums, pBass, pOther] {
            engine.attach(p)
        }
    }

    func separate4Stems(url: URL, isExternalInPlace: Bool, completion: @escaping (Result<FourStemResult, Error>) -> Void) {
        stopPlayback()
        DispatchQueue.main.async {
            self.isProcessing = true
            self.progress = 0.05
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let accessed = isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            do {
                let inFile = try AVAudioFile(forReading: url)
                let fmt = inFile.processingFormat
                let sr = fmt.sampleRate
                let totalFrames = inFile.length
                let chunk: AVAudioFrameCount = 32768

                guard let outFmt = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2),
                      let inBuf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: chunk),
                      let vocBuf = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: chunk),
                      let basBuf = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: chunk),
                      let drmBuf = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: chunk),
                      let othBuf = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: chunk) else {
                    throw NSError(domain: "FourStem", code: 500, userInfo: [NSLocalizedDescriptionKey: "Ses tamponları oluşturulamadı."])
                }

                let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyo4Stems", isDirectory: true)
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let tag = String(UUID().uuidString.prefix(5))
                let vocURL = dir.appendingPathComponent("vocal_\(tag).caf")
                let basURL = dir.appendingPathComponent("bass_\(tag).caf")
                let drmURL = dir.appendingPathComponent("drums_\(tag).caf")
                let othURL = dir.appendingPathComponent("other_\(tag).caf")

                let vocFile = try AVAudioFile(forWriting: vocURL, settings: outFmt.settings)
                let basFile = try AVAudioFile(forWriting: basURL, settings: outFmt.settings)
                let drmFile = try AVAudioFile(forWriting: drmURL, settings: outFmt.settings)
                let othFile = try AVAudioFile(forWriting: othURL, settings: outFmt.settings)

                let dt = 1.0 / sr
                let bassAlpha = Float(dt / ((1.0 / (2.0 * Double.pi * 155.0)) + dt))
                let vocHPAlpha = Float((1.0 / (2.0 * Double.pi * 210.0)) / ((1.0 / (2.0 * Double.pi * 210.0)) + dt))
                let vocLPAlpha = Float(dt / ((1.0 / (2.0 * Double.pi * 5800.0)) + dt))

                var bassLP: Float = 0
                var prevMid: Float = 0
                var vocHP: Float = 0
                var vocLP: Float = 0
                var envFast: Float = 0
                var envSlow: Float = 0

                var processed: AVAudioFramePosition = 0
                while processed < totalFrames {
                    let toRead = AVAudioFrameCount(min(Int64(chunk), totalFrames - processed))
                    try inFile.read(into: inBuf, frameCount: toRead)
                    let n = Int(inBuf.frameLength)
                    if n == 0 { break }

                    guard let ch0 = inBuf.floatChannelData?[0],
                          let vL = vocBuf.floatChannelData?[0], let vR = vocBuf.floatChannelData?[1],
                          let bL = basBuf.floatChannelData?[0], let bR = basBuf.floatChannelData?[1],
                          let dL = drmBuf.floatChannelData?[0], let dR = drmBuf.floatChannelData?[1],
                          let oL = othBuf.floatChannelData?[0], let oR = othBuf.floatChannelData?[1] else { break }

                    let ch1 = inBuf.format.channelCount >= 2 ? inBuf.floatChannelData?[1] : nil

                    vocBuf.frameLength = inBuf.frameLength
                    basBuf.frameLength = inBuf.frameLength
                    drmBuf.frameLength = inBuf.frameLength
                    othBuf.frameLength = inBuf.frameLength

                    for k in 0..<n {
                        let l = ch0[k]
                        let r = ch1 != nil ? ch1![k] : l
                        let mid = 0.5 * (l + r)
                        let side = 0.5 * (l - r)

                        // 1. Bas (<155 Hz mono sub/bass)
                        bassLP = bassLP + bassAlpha * (mid - bassLP)
                        let bassSample = max(-1.0, min(1.0, bassLP))

                        // 2. Vokal (center 210 Hz - 5.8 kHz)
                        let remMid = mid - bassSample
                        vocHP = vocHPAlpha * (vocHP + remMid - prevMid)
                        prevMid = remMid
                        vocLP = vocLP + vocLPAlpha * (vocHP - vocLP)
                        let sideAtten = max(0.0, 1.0 - min(1.0, abs(side) / (abs(remMid) + 1e-4)) * 0.70)
                        let vocalSample = max(-1.0, min(1.0, vocLP * sideAtten))

                        // 3. Davul (transient detector on residual)
                        let resid = remMid - vocalSample
                        let absR = abs(resid)
                        envFast = envFast * 0.85 + absR * 0.15
                        envSlow = envSlow * 0.992 + absR * 0.008
                        let transientGate = min(1.0, max(0.0, (envFast - envSlow * 1.15) * 6.0))
                        let drumSample = max(-1.0, min(1.0, resid * transientGate + (bassSample * 0.18 * transientGate)))

                        // 4. Diğer (wide stereo harmonics + remaining bed)
                        let otherL = max(-1.0, min(1.0, (resid - drumSample) + side))
                        let otherR = max(-1.0, min(1.0, (resid - drumSample) - side))

                        vL[k] = vocalSample; vR[k] = vocalSample
                        bL[k] = bassSample;  bR[k] = bassSample
                        dL[k] = drumSample;  dR[k] = drumSample
                        oL[k] = otherL;      oR[k] = otherR
                    }

                    try vocFile.write(from: vocBuf)
                    try basFile.write(from: basBuf)
                    try drmFile.write(from: drmBuf)
                    try othFile.write(from: othBuf)

                    processed += AVAudioFramePosition(n)
                    let prog = Double(processed) / Double(max(1, totalFrames))
                    DispatchQueue.main.async { self.progress = prog }
                }

                let res = FourStemResult(
                    vocalURL: vocURL,
                    bassURL: basURL,
                    drumsURL: drmURL,
                    otherURL: othURL,
                    duration: Double(totalFrames) / max(1, sr)
                )
                DispatchQueue.main.async {
                    self.activeStems = res
                    self.isProcessing = false
                    self.progress = 1.0
                    completion(.success(res))
                }
            } catch {
                DispatchQueue.main.async {
                    self.isProcessing = false
                    completion(.failure(error))
                }
            }
        }
    }

    func togglePlay() {
        if isPlaying {
            stopPlayback()
            return
        }
        guard let st = activeStems,
              let fV = try? AVAudioFile(forReading: st.vocalURL),
              let fD = try? AVAudioFile(forReading: st.drumsURL),
              let fB = try? AVAudioFile(forReading: st.bassURL),
              let fO = try? AVAudioFile(forReading: st.otherURL) else { return }

        let pairs: [(AVAudioPlayerNode, AVAudioFile)] = [(pVocal, fV), (pDrums, fD), (pBass, fB), (pOther, fO)]
        for (node, file) in pairs {
            engine.disconnectNodeOutput(node)
            engine.connect(node, to: engine.mainMixerNode, format: file.processingFormat)
            node.scheduleFile(file, at: nil, completionHandler: nil)
        }
        applyGains()
        do {
            try engine.start()
            for (node, _) in pairs { node.play() }
            isPlaying = true
        } catch {
            isPlaying = false
        }
    }

    func applyGains() {
        pVocal.volume = muteVocal ? 0 : vocalGain
        pDrums.volume = muteDrums ? 0 : drumsGain
        pBass.volume = muteBass ? 0 : bassGain
        pOther.volume = muteOther ? 0 : otherGain
    }

    func stopPlayback() {
        for p in [pVocal, pDrums, pBass, pOther] { p.stop() }
        if engine.isRunning { engine.stop() }
        isPlaying = false
    }
}

final class MasteringMeterAnalyzer {
    static let shared = MasteringMeterAnalyzer()

    func analyze(song: Song, completion: @escaping (MasteringMeterSnapshot?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let url = song.fileURL
            let accessed = song.isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            guard let file = try? AVAudioFile(forReading: url) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            let fmt = file.processingFormat
            let maxFrames = AVAudioFrameCount(min(Int64(fmt.sampleRate * 45), file.length))
            guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: maxFrames) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            try? file.read(into: buf, frameCount: maxFrames)
            guard let ch0 = buf.floatChannelData?[0] else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let ch1 = buf.format.channelCount >= 2 ? buf.floatChannelData?[1] : nil
            let n = Int(buf.frameLength)
            guard n > 0 else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            var sumSq: Double = 0
            var peak: Float = 0
            var sumLR: Double = 0
            var sumLL: Double = 0
            var sumRR: Double = 0

            // 4x Oversampled Catmull-Rom Cubic True-Peak (Inter-Sample Peak tespiti)
            for i in 0..<n {
                let l = ch0[i]
                let r = ch1 != nil ? ch1![i] : l
                var a = max(abs(l), abs(r))
                if i >= 1 && i + 2 < n {
                    let l0 = ch0[i - 1], l1 = l, l2 = ch0[i + 1], l3 = ch0[i + 2]
                    for t in [Float(0.25), Float(0.5), Float(0.75)] {
                        let t2 = t * t
                        let t3 = t2 * t
                        let interpL = 0.5 * ((2 * l1) + (-l0 + l2) * t + (2 * l0 - 5 * l1 + 4 * l2 - l3) * t2 + (-l0 + 3 * l1 - 3 * l2 + l3) * t3)
                        if abs(interpL) > a { a = abs(interpL) }
                    }
                }
                if a > peak { peak = a }
                sumSq += Double(0.5 * (l * l + r * r))
                sumLR += Double(l * r)
                sumLL += Double(l * l)
                sumRR += Double(r * r)
            }

            let rms = sqrt(sumSq / Double(n))
            let lufs = max(-30.0, min(-4.0, 20.0 * log10(max(1e-6, rms)) - 0.69))
            let truePeak = 20.0 * log10(max(1e-6, Double(peak)))
            let dr = max(1.5, min(22.0, truePeak - lufs))
            let denom = sqrt(max(1e-12, sumLL * sumRR))
            let phase = max(-1.0, min(1.0, sumLR / denom))

            let snap = MasteringMeterSnapshot(
                integratedLUFS: lufs,
                truePeakDBTP: truePeak,
                dynamicRangeDB: dr,
                phaseCorrelation: phase,
                spotifyReady: truePeak <= -0.8 && lufs >= -16.5 && lufs <= -10.5,
                appleMusicReady: truePeak <= -1.0 && lufs >= -18.5 && lufs <= -13.0
            )
            DispatchQueue.main.async { completion(snap) }
        }
    }
}

final class StudioMultiFormatExporter {
    static let shared = StudioMultiFormatExporter()

    func exportStudioWAV24Bit(song: Song, completion: @escaping (Result<URL, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let url = song.fileURL
            let accessed = song.isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            do {
                let inFile = try AVAudioFile(forReading: url)
                let fmt = inFile.processingFormat
                let outDir = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyoWAVExport", isDirectory: true)
                try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
                let safeTitle = song.title.replacingOccurrences(of: "/", with: "_")
                let outURL = outDir.appendingPathComponent("\(safeTitle)_24bit.wav")
                try? FileManager.default.removeItem(at: outURL)

                let wavSettings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatLinearPCM,
                    AVSampleRateKey: fmt.sampleRate,
                    AVNumberOfChannelsKey: fmt.channelCount,
                    AVLinearPCMBitDepthKey: 24,
                    AVLinearPCMIsFloatKey: false,
                    AVLinearPCMIsBigEndianKey: false
                ]
                let outFile = try AVAudioFile(forWriting: outURL, settings: wavSettings, commonFormat: fmt.commonFormat, interleaved: fmt.isInterleaved)

                let chunk: AVAudioFrameCount = 32768
                guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: chunk) else {
                    throw NSError(domain: "WAVExport", code: 500, userInfo: [NSLocalizedDescriptionKey: "Tampon oluşturulamadı."])
                }
                while inFile.framePosition < inFile.length {
                    let rem = AVAudioFrameCount(min(Int64(chunk), inFile.length - inFile.framePosition))
                    try inFile.read(into: buf, frameCount: rem)
                    if buf.frameLength == 0 { break }
                    // TPDF Dithering (32-bit float -> 24-bit PCM kuantizasyon temizliği)
                    let chCount = Int(buf.format.channelCount)
                    let frames = Int(buf.frameLength)
                    let lsb24: Float = 1.0 / 8388608.0
                    if let chData = buf.floatChannelData {
                        for c in 0..<chCount {
                            let ptr = chData[c]
                            for k in 0..<frames {
                                let dither = (Float.random(in: -0.5...0.5) + Float.random(in: -0.5...0.5)) * lsb24
                                ptr[k] = max(-1.0, min(1.0, ptr[k] + dither))
                            }
                        }
                    }
                    try outFile.write(from: buf)
                }
                DispatchQueue.main.async { completion(.success(outURL)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }
}

struct StudioProMixAndMasterView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @ObservedObject private var stems = FourStemSeparatorEngine.shared

    @State private var meter: MasteringMeterSnapshot? = nil
    @State private var isMeasuring: Bool = false
    @State private var statusText: String = ""
    @State private var exportItem: ExportURLItem? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 1. 4-Stem Gelişmiş Mikser
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("4-Stem Mikser (Vokal · Davul · Bas · Diğer)", systemImage: "slider.vertical.3")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.purple)
                    Spacer()
                    Button {
                        guard let cur = audioEngine.currentSong else { return }
                        stems.separate4Stems(url: cur.fileURL, isExternalInPlace: cur.isExternalInPlace) { res in
                            switch res {
                            case .success:
                                statusText = "4-Stem ayrımı tamamlandı ✓"
                            case .failure(let err):
                                statusText = "Hata: \(err.localizedDescription)"
                            }
                        }
                    } label: {
                        Text(stems.isProcessing ? "%\(Int(stems.progress * 100))" : "4 Kanala Ayır")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.purple, in: Capsule())
                            .foregroundColor(.white)
                    }
                    .disabled(audioEngine.currentSong == nil || stems.isProcessing)
                }

                if stems.isProcessing {
                    ProgressView(value: stems.progress).tint(.purple)
                }

                stemRow("Vokal", value: $stems.vocalGain, muted: $stems.muteVocal, color: AppColors.studioAccent)
                stemRow("Davul", value: $stems.drumsGain, muted: $stems.muteDrums, color: .pink)
                stemRow("Bas", value: $stems.bassGain, muted: $stems.muteBass, color: .cyan)
                stemRow("Diğer", value: $stems.otherGain, muted: $stems.muteOther, color: .green)

                Button {
                    stems.togglePlay()
                } label: {
                    HStack {
                        Image(systemName: stems.isPlaying ? "stop.fill" : "play.fill")
                        Text(stems.isPlaying ? "4-Stem Dinlemeyi Durdur" : "4-Stem Canlı Dinle")
                            .font(.caption.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(design.elevated, in: RoundedRectangle(cornerRadius: 10))
                    .foregroundColor(design.textPrimary)
                }
            }
            .padding(10)
            .background(design.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(design.border, lineWidth: 1))

            // 2. Görsel Mastering Metresi (LUFS / True Peak / Faz)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Mastering Metresi (LUFS · True Peak · Faz)", systemImage: "gauge.with.dots.needle.67percent")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.cyan)
                    Spacer()
                    Button(isMeasuring ? "Ölçülüyor..." : "Ölç") {
                        guard let cur = audioEngine.currentSong else { return }
                        isMeasuring = true
                        MasteringMeterAnalyzer.shared.analyze(song: cur) { snap in
                            isMeasuring = false
                            meter = snap
                        }
                    }
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.cyan.opacity(0.24), in: Capsule())
                    .foregroundColor(.cyan)
                    .disabled(audioEngine.currentSong == nil || isMeasuring)
                }

                if let m = meter {
                    HStack(spacing: 8) {
                        meterBadge("LUFS", String(format: "%.1f", m.integratedLUFS), color: .cyan)
                        meterBadge("True Peak", String(format: "%.1f dB", m.truePeakDBTP), color: m.truePeakDBTP > -0.5 ? .red : .green)
                        meterBadge("Dinamik", String(format: "%.1f dB", m.dynamicRangeDB), color: AppColors.studioAccent)
                        meterBadge("Faz", String(format: "%+.2f", m.phaseCorrelation), color: m.phaseCorrelation >= 0.2 ? .green : .orange)
                    }
                    HStack(spacing: 8) {
                        Text(m.spotifyReady ? "Spotify -14 LUFS: UYGUN ✓" : "Spotify -14 LUFS: Master Önerilir")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(m.spotifyReady ? .green : .orange)
                        Spacer()
                        Text(m.appleMusicReady ? "Apple Music ✓" : "Peak Yüksek")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(m.appleMusicReady ? .green : .orange)
                    }
                } else {
                    Text("Yayın öncesi LUFS, True Peak (-1 dBTP tavanı) ve stereo faz korelasyonunu ölç.")
                        .font(.caption2)
                        .foregroundColor(design.textSecondary)
                }
            }
            .padding(10)
            .background(design.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(design.border, lineWidth: 1))

            // 3. Çoklu Format Stüdyo Dışa Aktarım (24-Bit WAV)
            Button {
                guard let cur = audioEngine.currentSong else { return }
                statusText = "24-bit WAV hazırlanıyor..."
                StudioMultiFormatExporter.shared.exportStudioWAV24Bit(song: cur) { res in
                    switch res {
                    case .success(let url):
                        statusText = "24-bit Kayıpsız WAV hazır ✓"
                        exportItem = ExportURLItem(url: url)
                    case .failure(let err):
                        statusText = "Hata: \(err.localizedDescription)"
                    }
                }
            } label: {
                HStack {
                    Image(systemName: "arrow.up.doc.fill")
                    Text("24-Bit Kayıpsız Stüdyo WAV Dışa Aktar")
                        .font(.subheadline.weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Color.cyan, in: RoundedRectangle(cornerRadius: 12))
                .foregroundColor(.black)
            }
            .disabled(audioEngine.currentSong == nil)

            if !statusText.isEmpty {
                Text(statusText)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.green)
            }
        }
        .sheet(item: $exportItem) { item in
            ShareSheet(items: [item.url])
        }
    }

    private func stemRow(_ title: String, value: Binding<Float>, muted: Binding<Bool>, color: Color) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundColor(color)
                .frame(width: 44, alignment: .leading)
            Slider(value: Binding(
                get: { Double(value.wrappedValue) },
                set: {
                    value.wrappedValue = Float($0)
                    stems.applyGains()
                }
            ), in: 0...1.2)
            .tint(color)
            Button(muted.wrappedValue ? "SUSTU" : "M") {
                muted.wrappedValue.toggle()
                stems.applyGains()
            }
            .font(.system(size: 9.5, weight: .heavy))
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(muted.wrappedValue ? Color.red : design.elevated, in: RoundedRectangle(cornerRadius: 6))
            .foregroundColor(muted.wrappedValue ? .white : design.textPrimary)
        }
    }

    private func meterBadge(_ label: String, _ val: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(val)
                .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                .foregroundColor(color)
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(design.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(design.elevated, in: RoundedRectangle(cornerRadius: 8))
    }
}
