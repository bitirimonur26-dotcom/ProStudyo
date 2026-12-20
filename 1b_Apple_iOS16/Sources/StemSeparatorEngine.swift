import Foundation
import AVFoundation
import Accelerate
import SwiftUI

// MARK: - 6. Cihaz İçi STFT Spektral Ses Ayırma (Stem Separation: Vokal / Beat) & Canlı Çift Kanal Mikser

struct SeparatedStemsResult {
    let songID: UUID
    let songTitle: String
    let vocalURL: URL
    let instrumentalURL: URL
    let duration: TimeInterval
}

enum StemIsolationMode: String, CaseIterable, Identifiable {
    case balanced = "Dengeli"
    case tightVocal = "Sıkı Vokal"
    case softMix = "Yumuşak"

    var id: String { rawValue }

    var maskExponent: Float {
        switch self {
        case .balanced: return 1.65
        case .tightVocal: return 2.45
        case .softMix: return 1.15
        }
    }

    var sideWeight: Float {
        switch self {
        case .balanced: return 1.85
        case .tightVocal: return 2.80
        case .softMix: return 1.25
        }
    }

    var description: String {
        switch self {
        case .balanced: return "Vokal ve beat arasında doğal, dengeli ayrım"
        case .tightVocal: return "Arka plan enstrümanlarını daha sert bastırır"
        case .softMix: return "Daha doğal tını, minimum faz artefaktı"
        }
    }
}

final class StemSeparatorEngine: ObservableObject {
    static let shared = StemSeparatorEngine()

    @Published var isSeparating: Bool = false
    @Published var progress: Double = 0
    @Published var statusText: String = ""
    @Published var isPlayingStems: Bool = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var vocalMeter: Float = 0
    @Published var instMeter: Float = 0
    @Published var isABOriginal: Bool = false {
        didSet { applyVolumes() }
    }
    @Published var vocalVolume: Float = 1.0 {
        didSet { applyVolumes() }
    }
    @Published var instrumentalVolume: Float = 1.0 {
        didSet { applyVolumes() }
    }

    private let engine = AVAudioEngine()
    private let vocalNode = AVAudioPlayerNode()
    private let instNode = AVAudioPlayerNode()
    private var attachedNodes = false
    private var connectedSampleRate: Double = 0
    private var currentStems: SeparatedStemsResult?
    private var vocalFile: AVAudioFile?
    private var instFile: AVAudioFile?
    private var seekFrameOffset: AVAudioFramePosition = 0
    private var progressTimer: Timer?
    private var isTapInstalled = false
    private var isCancelledSeparation = false

    private func applyVolumes() {
        if isABOriginal {
            vocalNode.volume = 1.0
            instNode.volume = 1.0
        } else {
            vocalNode.volume = vocalVolume
            instNode.volume = instrumentalVolume
        }
    }

    func cancelSeparation() {
        isCancelledSeparation = true
    }

    /// 2048-nokta Hann pencereli STFT + Stereo Merkez Koherans + 155 Hz Sub-Bas Korumalı Profesyonel Kanal Ayırıcı (Accelerate vDSP).
    /// Çıktıları her uygulamada açılabilen standart 16-bit PCM WAV olarak üretir.
    func separateStems(
        songID: UUID,
        songTitle: String,
        from url: URL,
        isExternalInPlace: Bool,
        mode: StemIsolationMode = .balanced,
        completion: @escaping (Result<SeparatedStemsResult, Error>) -> Void
    ) {
        stopStems()
        isCancelledSeparation = false
        DispatchQueue.main.async {
            self.isSeparating = true
            self.progress = 0.02
            self.statusText = "Ses dosyası okunuyor..."
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let accessed = isExternalInPlace ? url.startAccessingSecurityScopedResource() : false
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            guard let inFile = try? AVAudioFile(forReading: url) else {
                DispatchQueue.main.async {
                    self.isSeparating = false
                    completion(.failure(NSError(domain: "ProStudyoStem", code: 404, userInfo: [NSLocalizedDescriptionKey: "Ses dosyası açılamadı."])))
                }
                return
            }

            let srcFormat = inFile.processingFormat
            let sr = srcFormat.sampleRate
            let totalFrames = Int(inFile.length)
            guard totalFrames > 0 else {
                DispatchQueue.main.async {
                    self.isSeparating = false
                    completion(.failure(NSError(domain: "ProStudyoStem", code: 405, userInfo: [NSLocalizedDescriptionKey: "Ses dosyası boş."])))
                }
                return
            }

            // Tüm parçayı stereo Float dizisine güvenli şekilde oku
            let readChunk: AVAudioFrameCount = 65536
            guard let readBuf = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: readChunk) else {
                DispatchQueue.main.async {
                    self.isSeparating = false
                    completion(.failure(NSError(domain: "ProStudyoStem", code: 500, userInfo: [NSLocalizedDescriptionKey: "Bellek tamponu oluşturulamadı."])))
                }
                return
            }

            var inL = [Float](repeating: 0, count: totalFrames)
            var inR = [Float](repeating: 0, count: totalFrames)
            var offset = 0

            while offset < totalFrames {
                if self.isCancelledSeparation {
                    DispatchQueue.main.async { self.isSeparating = false }
                    return
                }
                let toRead = AVAudioFrameCount(min(Int(readChunk), totalFrames - offset))
                readBuf.frameLength = 0
                guard (try? inFile.read(into: readBuf, frameCount: toRead)) != nil,
                      readBuf.frameLength > 0,
                      let ch0 = readBuf.floatChannelData?[0] else { break }
                let n = Int(readBuf.frameLength)
                let ch1 = readBuf.format.channelCount >= 2 ? readBuf.floatChannelData?[1] : nil
                for i in 0..<n {
                    inL[offset + i] = ch0[i]
                    inR[offset + i] = ch1 != nil ? ch1![i] : ch0[i]
                }
                offset += n
                let readProg = 0.02 + 0.16 * (Double(offset) / Double(totalFrames))
                DispatchQueue.main.async {
                    self.progress = readProg
                    self.statusText = "Spektral analiz hazırlanıyor..."
                }
            }

            // STFT Parametreleri: 2048 FFT, %50 örtüşme (hop = 1024), Hann penceresi
            let fftSize = 2048
            let log2n = vDSP_Length(11)
            let hop = fftSize / 2
            let halfN = fftSize / 2

            guard let fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2)) else {
                DispatchQueue.main.async {
                    self.isSeparating = false
                    completion(.failure(NSError(domain: "ProStudyoStem", code: 502, userInfo: [NSLocalizedDescriptionKey: "FFT motoru başlatılamadı."])))
                }
                return
            }
            defer { vDSP_destroy_fftsetup(fftSetup) }

            var window = [Float](repeating: 0, count: fftSize)
            vDSP_hann_window(&window, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))

            var vocL = [Float](repeating: 0, count: totalFrames + fftSize)
            var vocR = [Float](repeating: 0, count: totalFrames + fftSize)
            var instL = [Float](repeating: 0, count: totalFrames + fftSize)
            var instR = [Float](repeating: 0, count: totalFrames + fftSize)
            var normAcc = [Float](repeating: 0, count: totalFrames + fftSize)

            // Frekans bandı maske ağırlıkları (bin başına önceden hesaplanır)
            let binHz = Float(sr) / Float(fftSize)
            var vocalBandWeight = [Float](repeating: 0, count: halfN)
            for k in 0..<halfN {
                let freq = Float(k) * binHz
                if freq < 145.0 {
                    // Sub-bas (<145 Hz): %100 Beat/Kick kanalında kalır
                    vocalBandWeight[k] = 0.0
                } else if freq < 240.0 {
                    // Yumuşak geçiş (145–240 Hz)
                    vocalBandWeight[k] = (freq - 145.0) / 95.0
                } else if freq <= 5200.0 {
                    // Ana insan sesi formant bölgesi (240 Hz – 5.2 kHz)
                    vocalBandWeight[k] = 1.0
                } else if freq <= 8800.0 {
                    // Ünsüz/hava bölgesi yumuşak azalma (hi-hat koruması)
                    vocalBandWeight[k] = max(0.0, 1.0 - (freq - 5200.0) / 3600.0) * 0.78
                } else {
                    vocalBandWeight[k] = 0.0
                }
            }

            // Çalışma tamponları
            var frameL = [Float](repeating: 0, count: fftSize)
            var frameR = [Float](repeating: 0, count: fftSize)
            var realL = [Float](repeating: 0, count: halfN)
            var imagL = [Float](repeating: 0, count: halfN)
            var realR = [Float](repeating: 0, count: halfN)
            var imagR = [Float](repeating: 0, count: halfN)

            var vRealL = [Float](repeating: 0, count: halfN)
            var vImagL = [Float](repeating: 0, count: halfN)
            var iRealL = [Float](repeating: 0, count: halfN)
            var iImagL = [Float](repeating: 0, count: halfN)
            var iRealR = [Float](repeating: 0, count: halfN)
            var iImagR = [Float](repeating: 0, count: halfN)

            var outVocFrame = [Float](repeating: 0, count: fftSize)
            var outInstLFrame = [Float](repeating: 0, count: fftSize)
            var outInstRFrame = [Float](repeating: 0, count: fftSize)

            // Zamansal maske yumuşatma (su altı / robotik artefaktı önler)
            var prevMask = [Float](repeating: 0, count: halfN)
            let maskExp = mode.maskExponent
            let sideW = mode.sideWeight
            let fftScale: Float = 1.0 / Float(2 * fftSize)

            let numFrames = max(1, (totalFrames + hop - 1) / hop)
            var frameIdx = 0
            var pos = 0

            while pos < totalFrames {
                if self.isCancelledSeparation {
                    DispatchQueue.main.async { self.isSeparating = false }
                    return
                }

                let avail = min(fftSize, totalFrames - pos)
                for i in 0..<avail {
                    frameL[i] = inL[pos + i] * window[i]
                    frameR[i] = inR[pos + i] * window[i]
                }
                if avail < fftSize {
                    for i in avail..<fftSize {
                        frameL[i] = 0
                        frameR[i] = 0
                    }
                }

                // Forward FFT (L & R)
                realL.withUnsafeMutableBufferPointer { rLB in
                    imagL.withUnsafeMutableBufferPointer { iLB in
                        var splitL = DSPSplitComplex(realp: rLB.baseAddress!, imagp: iLB.baseAddress!)
                        frameL.withUnsafeBufferPointer { fB in
                            fB.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cPtr in
                                vDSP_ctoz(cPtr, 2, &splitL, 1, vDSP_Length(halfN))
                            }
                        }
                        vDSP_fft_zrip(fftSetup, &splitL, 1, log2n, FFTDirection(FFT_FORWARD))
                    }
                }

                realR.withUnsafeMutableBufferPointer { rRB in
                    imagR.withUnsafeMutableBufferPointer { iRB in
                        var splitR = DSPSplitComplex(realp: rRB.baseAddress!, imagp: iRB.baseAddress!)
                        frameR.withUnsafeBufferPointer { fB in
                            fB.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cPtr in
                                vDSP_ctoz(cPtr, 2, &splitR, 1, vDSP_Length(halfN))
                            }
                        }
                        vDSP_fft_zrip(fftSetup, &splitR, 1, log2n, FFTDirection(FFT_FORWARD))
                    }
                }

                // Bin-bazlı Merkez Koherans + Wiener Spektral Maske
                vRealL[0] = 0; vImagL[0] = 0
                iRealL[0] = realL[0]; iImagL[0] = imagL[0]
                iRealR[0] = realR[0]; iImagR[0] = imagR[0]

                for k in 1..<halfN {
                    let lr = realL[k]; let li = imagL[k]
                    let rr = realR[k]; let ri = imagR[k]

                    let mr = 0.5 * (lr + rr)
                    let mi = 0.5 * (li + ri)
                    let srRe = 0.5 * (lr - rr)
                    let srIm = 0.5 * (li - ri)

                    let midPow = mr * mr + mi * mi
                    let sidePow = srRe * srRe + srIm * srIm

                    let bandW = vocalBandWeight[k]
                    let rawCoherence = midPow / (midPow + sideW * sidePow + 1e-10)
                    let targetMask = bandW * powf(max(0.0, min(1.0, rawCoherence)), maskExp)
                    let smoothMask = 0.38 * prevMask[k] + 0.62 * targetMask
                    prevMask[k] = smoothMask

                    // Vokal spektrumu (temiz merkez formant)
                    let vr = mr * smoothMask
                    let vi = mi * smoothMask
                    vRealL[k] = vr
                    vImagL[k] = vi

                    // Enstrümantal = Orijinal - Vokal (tam enerji korunumu)
                    iRealL[k] = lr - vr
                    iImagL[k] = li - vi
                    iRealR[k] = rr - vr
                    iImagR[k] = ri - vi
                }

                // Inverse FFT -> Vokal (mono->stereo) & Beat (stereo L/R)
                vRealL.withUnsafeMutableBufferPointer { rB in
                    vImagL.withUnsafeMutableBufferPointer { iB in
                        var split = DSPSplitComplex(realp: rB.baseAddress!, imagp: iB.baseAddress!)
                        vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_INVERSE))
                        outVocFrame.withUnsafeMutableBufferPointer { oB in
                            oB.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cPtr in
                                vDSP_ztoc(&split, 1, cPtr, 2, vDSP_Length(halfN))
                            }
                        }
                    }
                }

                iRealL.withUnsafeMutableBufferPointer { rB in
                    iImagL.withUnsafeMutableBufferPointer { iB in
                        var split = DSPSplitComplex(realp: rB.baseAddress!, imagp: iB.baseAddress!)
                        vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_INVERSE))
                        outInstLFrame.withUnsafeMutableBufferPointer { oB in
                            oB.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cPtr in
                                vDSP_ztoc(&split, 1, cPtr, 2, vDSP_Length(halfN))
                            }
                        }
                    }
                }

                iRealR.withUnsafeMutableBufferPointer { rB in
                    iImagR.withUnsafeMutableBufferPointer { iB in
                        var split = DSPSplitComplex(realp: rB.baseAddress!, imagp: iB.baseAddress!)
                        vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_INVERSE))
                        outInstRFrame.withUnsafeMutableBufferPointer { oB in
                            oB.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cPtr in
                                vDSP_ztoc(&split, 1, cPtr, 2, vDSP_Length(halfN))
                            }
                        }
                    }
                }

                // Overlap-Add (Hann sentezi)
                for i in 0..<fftSize {
                    let w = window[i]
                    let idx = pos + i
                    let vs = outVocFrame[i] * fftScale * w
                    vocL[idx] += vs
                    vocR[idx] += vs
                    instL[idx] += outInstLFrame[i] * fftScale * w
                    instR[idx] += outInstRFrame[i] * fftScale * w
                    normAcc[idx] += w * w
                }

                pos += hop
                frameIdx += 1
                if frameIdx % 48 == 0 {
                    let stftProg = 0.18 + 0.68 * (Double(frameIdx) / Double(numFrames))
                    DispatchQueue.main.async {
                        self.progress = min(0.88, stftProg)
                        self.statusText = "STFT spektral kanallar ayrılıyor..."
                    }
                }
            }

            // Normalizasyon & kırpılma koruması
            for i in 0..<totalFrames {
                let norm = max(0.001, normAcc[i])
                vocL[i] = max(-0.99, min(0.99, vocL[i] / norm))
                vocR[i] = max(-0.99, min(0.99, vocR[i] / norm))
                instL[i] = max(-0.99, min(0.99, instL[i] / norm))
                instR[i] = max(-0.99, min(0.99, instR[i] / norm))
            }

            DispatchQueue.main.async {
                self.progress = 0.90
                self.statusText = "16-bit WAV dosyaları yazılıyor..."
            }

            // Temiz dosya adıyla standart 16-bit PCM WAV çıktısı üret
            let cacheDir = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyoStems", isDirectory: true)
            try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)

            let safeBase = songTitle
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { !$0.isEmpty }
                .joined(separator: "_")
                .prefix(28)
            let prefix = safeBase.isEmpty ? "ProStudyo" : String(safeBase)
            let stamp = UUID().uuidString.prefix(5)
            let vocURL = cacheDir.appendingPathComponent("\(prefix)_Vokal_\(stamp).wav")
            let instURL = cacheDir.appendingPathComponent("\(prefix)_Beat_\(stamp).wav")

            let wavSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sr,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false
            ]

            guard let outFormat = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2),
                  let vocFile = try? AVAudioFile(forWriting: vocURL, settings: wavSettings, commonFormat: .pcmFormatFloat32, interleaved: false),
                  let instFile = try? AVAudioFile(forWriting: instURL, settings: wavSettings, commonFormat: .pcmFormatFloat32, interleaved: false),
                  let wVocBuf = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: readChunk),
                  let wInstBuf = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: readChunk) else {
                DispatchQueue.main.async {
                    self.isSeparating = false
                    completion(.failure(NSError(domain: "ProStudyoStem", code: 503, userInfo: [NSLocalizedDescriptionKey: "WAV çıktı dosyaları yazılamadı."])))
                }
                return
            }

            var writeOff = 0
            while writeOff < totalFrames {
                let n = min(Int(readChunk), totalFrames - writeOff)
                wVocBuf.frameLength = AVAudioFrameCount(n)
                wInstBuf.frameLength = AVAudioFrameCount(n)
                if let v0 = wVocBuf.floatChannelData?[0],
                   let v1 = wVocBuf.floatChannelData?[1],
                   let i0 = wInstBuf.floatChannelData?[0],
                   let i1 = wInstBuf.floatChannelData?[1] {
                    for j in 0..<n {
                        v0[j] = vocL[writeOff + j]
                        v1[j] = vocR[writeOff + j]
                        i0[j] = instL[writeOff + j]
                        i1[j] = instR[writeOff + j]
                    }
                    try? vocFile.write(from: wVocBuf)
                    try? instFile.write(from: wInstBuf)
                }
                writeOff += n
            }

            let dur = Double(totalFrames) / sr
            let result = SeparatedStemsResult(
                songID: songID,
                songTitle: songTitle,
                vocalURL: vocURL,
                instrumentalURL: instURL,
                duration: dur
            )

            DispatchQueue.main.async {
                self.currentStems = result
                self.duration = dur
                self.currentTime = 0
                self.isSeparating = false
                self.progress = 1.0
                self.statusText = "Hazır"
                completion(.success(result))
            }
        }
    }

    func playStems(from startTime: TimeInterval? = nil) {
        guard let stems = currentStems,
              let vFile = try? AVAudioFile(forReading: stems.vocalURL),
              let iFile = try? AVAudioFile(forReading: stems.instrumentalURL) else { return }

        stopStems(resetPosition: false)
        vocalFile = vFile
        instFile = iFile

        let fmt = vFile.processingFormat
        if !attachedNodes {
            engine.attach(vocalNode)
            engine.attach(instNode)
            attachedNodes = true
        }
        if connectedSampleRate != fmt.sampleRate {
            engine.disconnectNodeOutput(vocalNode)
            engine.disconnectNodeOutput(instNode)
            engine.connect(vocalNode, to: engine.mainMixerNode, format: fmt)
            engine.connect(instNode, to: engine.mainMixerNode, format: fmt)
            connectedSampleRate = fmt.sampleRate
        }

        let targetSec = max(0, min(stems.duration - 0.1, startTime ?? currentTime))
        let startFrame = AVAudioFramePosition(targetSec * fmt.sampleRate)
        let remaining = max(0, vFile.length - startFrame)
        guard remaining > 1024 else {
            currentTime = 0
            playStems(from: 0)
            return
        }

        seekFrameOffset = startFrame
        applyVolumes()
        vocalNode.scheduleSegment(vFile, startingFrame: startFrame, frameCount: AVAudioFrameCount(remaining), at: nil)
        instNode.scheduleSegment(iFile, startingFrame: startFrame, frameCount: AVAudioFrameCount(remaining), at: nil)

        installMeterTaps(format: fmt)

        do {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try? AVAudioSession.sharedInstance().setActive(true)
            if !engine.isRunning { try engine.start() }
            vocalNode.play()
            instNode.play()
            isPlayingStems = true
            startProgressTimer()
        } catch {
            isPlayingStems = false
        }
    }

    func seek(to time: TimeInterval) {
        guard let stems = currentStems else { return }
        let clamped = max(0, min(stems.duration, time))
        currentTime = clamped
        if isPlayingStems {
            playStems(from: clamped)
        }
    }

    private func installMeterTaps(format: AVAudioFormat) {
        removeMeterTaps()
        vocalNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buf, _ in
            guard let ch = buf.floatChannelData?[0] else { return }
            let n = Int(buf.frameLength)
            guard n > 0 else { return }
            var rms: Float = 0
            vDSP_rmsqv(ch, 1, &rms, vDSP_Length(n))
            let level = min(1.0, rms * 3.6)
            DispatchQueue.main.async {
                guard let self, self.isPlayingStems else { return }
                let effective = self.isABOriginal ? level : level * self.vocalVolume
                self.vocalMeter = self.vocalMeter * 0.55 + effective * 0.45
            }
        }
        instNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buf, _ in
            guard let ch = buf.floatChannelData?[0] else { return }
            let n = Int(buf.frameLength)
            guard n > 0 else { return }
            var rms: Float = 0
            vDSP_rmsqv(ch, 1, &rms, vDSP_Length(n))
            let level = min(1.0, rms * 3.2)
            DispatchQueue.main.async {
                guard let self, self.isPlayingStems else { return }
                let effective = self.isABOriginal ? level : level * self.instrumentalVolume
                self.instMeter = self.instMeter * 0.55 + effective * 0.45
            }
        }
        isTapInstalled = true
    }

    private func removeMeterTaps() {
        guard isTapInstalled else { return }
        vocalNode.removeTap(onBus: 0)
        instNode.removeTap(onBus: 0)
        isTapInstalled = false
    }

    private func startProgressTimer() {
        progressTimer?.invalidate()
        let t = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
            guard let self, self.isPlayingStems,
                  let nodeTime = self.vocalNode.lastRenderTime,
                  let playerTime = self.vocalNode.playerTime(forNodeTime: nodeTime),
                  let fmt = self.vocalFile?.processingFormat else { return }
            let cur = Double(self.seekFrameOffset + playerTime.sampleTime) / fmt.sampleRate
            if cur >= self.duration && self.duration > 0 {
                self.stopStems(resetPosition: true)
            } else {
                self.currentTime = max(0, cur)
            }
        }
        t.tolerance = 0.04
        progressTimer = t
    }

    func stopStems(resetPosition: Bool = false) {
        progressTimer?.invalidate()
        progressTimer = nil
        removeMeterTaps()
        vocalNode.stop()
        instNode.stop()
        if engine.isRunning {
            engine.stop()
        }
        isPlayingStems = false
        vocalMeter = 0
        instMeter = 0
        if resetPosition {
            currentTime = 0
        }
    }

    deinit {
        stopStems(resetPosition: true)
    }
}

// MARK: - Ses Ayırma (Stems) Stüdyo Arayüzü

struct StemMixerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var audioEngine: AudioEngine
    @ObservedObject private var stemEngine = StemSeparatorEngine.shared

    @State private var stemsResult: SeparatedStemsResult? = nil
    @State private var isolationMode: StemIsolationMode = .balanced
    @State private var activePreset: String = "Dengeli"
    @State private var errorMsg: String? = nil
    @State private var shareItem: ExportURLItem? = nil

    private var accentCyan: Color { Color(red: 0.22, green: 0.80, blue: 0.92) }
    private var accentOrange: Color { Color(red: 0.97, green: 0.68, blue: 0.22) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    infoHeaderCard

                    if let song = audioEngine.currentSong {
                        activeSongCard(song)

                        if stemEngine.isSeparating {
                            separatingCard
                        } else if let res = stemsResult, res.songID == song.id {
                            liveMixerSection(res, song: song)
                        } else {
                            modeSelectorCard
                            startSeparationButton(song)
                        }

                        if let err = errorMsg {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                Text(err)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                        }
                    } else {
                        emptySongCard
                    }
                }
                .padding()
            }
            .background(Color(red: 0.05, green: 0.06, blue: 0.09).ignoresSafeArea())
            .navigationTitle("Ses Ayırma (Stems)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") {
                        stemEngine.cancelSeparation()
                        stemEngine.stopStems(resetPosition: true)
                        dismiss()
                    }
                    .foregroundColor(accentCyan)
                }
            }
            .onDisappear {
                stemEngine.cancelSeparation()
                stemEngine.stopStems(resetPosition: true)
            }
            .sheet(item: $shareItem) { item in
                ShareSheet(items: [item.url])
            }
        }
        .preferredColorScheme(.dark)
    }

    private var infoHeaderCard: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(accentCyan)
                .frame(width: 36, height: 36)
                .background(accentCyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                Text("STFT Spektral Vokal & Beat Ayırıcı")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text("Çalan şarkıyı 2048-nokta FFT ve sub-bas korumasıyla Vokal ile Beat olarak iki kanala ayırır; canlı dinleyip WAV olarak dışa aktarabilirsin.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func activeSongCard(_ song: Song) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.black)
                .frame(width: 34, height: 34)
                .background(accentCyan, in: RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 2) {
                Text("AKTİF PARÇA")
                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(.white.opacity(0.5))
                Text(song.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }
            Spacer()
            if stemsResult?.songID == song.id {
                Text("Ayrıldı ✓")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(.mint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.mint.opacity(0.15), in: Capsule())
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
    }

    private var modeSelectorCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Ayrıştırma Hassasiyeti")
                .font(.caption.weight(.bold))
                .foregroundColor(.white.opacity(0.75))
            HStack(spacing: 8) {
                ForEach(StemIsolationMode.allCases) { mode in
                    Button {
                        isolationMode = mode
                    } label: {
                        Text(mode.rawValue)
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(
                                isolationMode == mode ? accentCyan.opacity(0.24) : Color.white.opacity(0.06),
                                in: RoundedRectangle(cornerRadius: 10)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(isolationMode == mode ? accentCyan : Color.white.opacity(0.08), lineWidth: 1.1)
                            )
                            .foregroundColor(isolationMode == mode ? accentCyan : .white.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(isolationMode.description)
                .font(.caption2)
                .foregroundColor(.white.opacity(0.55))
        }
        .padding(12)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))
    }

    private func startSeparationButton(_ song: Song) -> some View {
        Button {
            errorMsg = nil
            audioEngine.pause()
            stemEngine.separateStems(
                songID: song.id,
                songTitle: song.title,
                from: song.fileURL,
                isExternalInPlace: song.isExternalInPlace,
                mode: isolationMode
            ) { res in
                switch res {
                case .success(let r):
                    stemsResult = r
                    activePreset = "Dengeli"
                    stemEngine.isABOriginal = false
                    stemEngine.vocalVolume = 1.0
                    stemEngine.instrumentalVolume = 1.0
                case .failure(let e):
                    errorMsg = e.localizedDescription
                }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg.rectangle")
                    .font(.system(size: 16, weight: .bold))
                Text("Vokal ve Beat'i Ayır (STFT)")
                    .font(.subheadline.weight(.bold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(accentCyan, in: RoundedRectangle(cornerRadius: 14))
            .foregroundColor(.black)
        }
        .buttonStyle(.plain)
    }

    private var separatingCard: some View {
        VStack(spacing: 10) {
            ProgressView(value: stemEngine.progress)
                .tint(accentCyan)
            HStack {
                Text(stemEngine.statusText)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.8))
                Spacer()
                Text("%\(Int(stemEngine.progress * 100))")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundColor(accentCyan)
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
    }

    private func liveMixerSection(_ res: SeparatedStemsResult, song: Song) -> some View {
        VStack(spacing: 14) {
            // Hızlı Ön Ayarlar (Aktif seçim vurgulu, sıfır gri kutu)
            HStack(spacing: 8) {
                presetBtn("Sadece Vokal", icon: "mic.fill", color: accentCyan) {
                    activePreset = "Sadece Vokal"
                    stemEngine.isABOriginal = false
                    stemEngine.vocalVolume = 1.0
                    stemEngine.instrumentalVolume = 0.0
                }
                presetBtn("Sadece Beat", icon: "music.quarternote.3", color: accentOrange) {
                    activePreset = "Sadece Beat"
                    stemEngine.isABOriginal = false
                    stemEngine.vocalVolume = 0.0
                    stemEngine.instrumentalVolume = 1.0
                }
                presetBtn("Dengeli", icon: "slider.horizontal.3", color: .mint) {
                    activePreset = "Dengeli"
                    stemEngine.isABOriginal = false
                    stemEngine.vocalVolume = 1.0
                    stemEngine.instrumentalVolume = 1.0
                }
            }

            // Canlı Seviye Ölçer + Fader Kartları
            VStack(spacing: 12) {
                channelFaderRow(
                    title: "Vokal Kanalı",
                    icon: "mic.fill",
                    color: accentCyan,
                    value: $stemEngine.vocalVolume,
                    meter: stemEngine.vocalMeter
                )
                Divider().background(Color.white.opacity(0.08))
                channelFaderRow(
                    title: "Enstrümantal / Beat",
                    icon: "waveform",
                    color: accentOrange,
                    value: $stemEngine.instrumentalVolume,
                    meter: stemEngine.instMeter
                )
            }
            .padding(13)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))

            // Sarılabilir Zaman Çubuğu (Nakarata/Verse'e direkt atla)
            VStack(spacing: 4) {
                Slider(
                    value: Binding(
                        get: { stemEngine.currentTime },
                        set: { stemEngine.seek(to: $0) }
                    ),
                    in: 0...max(1, stemEngine.duration)
                )
                .tint(accentCyan)
                HStack {
                    Text(formatTime(stemEngine.currentTime))
                    Spacer()
                    Text(formatTime(stemEngine.duration))
                }
                .font(.caption2.monospacedDigit())
                .foregroundColor(.white.opacity(0.55))
            }
            .padding(.horizontal, 4)

            // Oynat / Durdur + A/B Orijinal Kıyaslama
            HStack(spacing: 10) {
                Button {
                    if stemEngine.isPlayingStems {
                        stemEngine.stopStems(resetPosition: false)
                    } else {
                        audioEngine.pause()
                        stemEngine.playStems()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: stemEngine.isPlayingStems ? "stop.fill" : "play.fill")
                        Text(stemEngine.isPlayingStems ? "Durdur" : "Kanalları Dinle")
                    }
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(accentCyan, in: RoundedRectangle(cornerRadius: 13))
                    .foregroundColor(.black)
                }
                .buttonStyle(.plain)

                Button {
                    stemEngine.isABOriginal.toggle()
                } label: {
                    Text(stemEngine.isABOriginal ? "Orijinal" : "A/B")
                        .font(.caption.weight(.heavy))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .background(
                            stemEngine.isABOriginal ? Color.mint.opacity(0.28) : Color.white.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 13)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 13)
                                .stroke(stemEngine.isABOriginal ? Color.mint : Color.white.opacity(0.12), lineWidth: 1.1)
                        )
                        .foregroundColor(stemEngine.isABOriginal ? .mint : .white)
                }
                .buttonStyle(.plain)
            }

            // WAV Dışa Aktarma Butonları
            HStack(spacing: 10) {
                Button {
                    shareItem = ExportURLItem(url: res.vocalURL)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                        Text("Vokal (.wav)")
                    }
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(accentCyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(accentCyan.opacity(0.35), lineWidth: 1))
                    .foregroundColor(accentCyan)
                }
                .buttonStyle(.plain)

                Button {
                    shareItem = ExportURLItem(url: res.instrumentalURL)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                        Text("Beat (.wav)")
                    }
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(accentOrange.opacity(0.14), in: RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(accentOrange.opacity(0.35), lineWidth: 1))
                    .foregroundColor(accentOrange)
                }
                .buttonStyle(.plain)
            }

            // Farklı hassasiyetle yeniden ayır
            Button {
                stemEngine.stopStems(resetPosition: true)
                stemsResult = nil
            } label: {
                Text("Ayrıştırma Hassasiyetini Değiştir / Yeniden Ayır")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.55))
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
        }
    }

    private func channelFaderRow(
        title: String,
        icon: String,
        color: Color,
        value: Binding<Float>,
        meter: Float
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(title, systemImage: icon)
                    .font(.caption.weight(.bold))
                    .foregroundColor(color)
                Spacer()
                Text("%\(Int(value.wrappedValue * 100))")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundColor(.white)
            }
            // Canlı VU seviye çubuğu
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [color.opacity(0.6), color], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(4, geo.size.width * CGFloat(min(1, max(0, meter)))))
                        .animation(.linear(duration: 0.08), value: meter)
                }
            }
            .frame(height: 5)
            Slider(value: value, in: 0...1)
                .tint(color)
                .onChange(of: value.wrappedValue) { _ in
                    activePreset = "Özel"
                    stemEngine.isABOriginal = false
                }
        }
    }

    private func presetBtn(_ title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        let selected = activePreset == title && !stemEngine.isABOriginal
        return Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                Text(title)
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                selected ? color.opacity(0.24) : Color.white.opacity(0.06),
                in: RoundedRectangle(cornerRadius: 11)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11)
                    .stroke(selected ? color : Color.white.opacity(0.09), lineWidth: 1.2)
            )
            .foregroundColor(selected ? color : .white.opacity(0.85))
        }
        .buttonStyle(.plain)
    }

    private var emptySongCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "music.note.list")
                .font(.title2)
                .foregroundColor(.white.opacity(0.45))
            Text("Kanalları ayırmak için önce kütüphaneden bir şarkı seç.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))
    }

    private func formatTime(_ t: TimeInterval) -> String {
        let total = max(0, Int(t))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
