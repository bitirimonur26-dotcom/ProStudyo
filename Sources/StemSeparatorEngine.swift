import Foundation
import AVFoundation
import SwiftUI

// MARK: - 6. Cihaz İçi Ses Ayırma (Stem Separation: Vokal / Enstrümantal) & Canlı Çift Kanal Mikser

struct SeparatedStemsResult {
    let vocalURL: URL
    let instrumentalURL: URL
    let duration: TimeInterval
}

final class StemSeparatorEngine: ObservableObject {
    static let shared = StemSeparatorEngine()

    @Published var isSeparating: Bool = false
    @Published var progress: Double = 0
    @Published var isPlayingStems: Bool = false
    @Published var vocalVolume: Float = 1.0 {
        didSet { vocalNode.volume = vocalVolume }
    }
    @Published var instrumentalVolume: Float = 1.0 {
        didSet { instNode.volume = instrumentalVolume }
    }

    private let engine = AVAudioEngine()
    private let vocalNode = AVAudioPlayerNode()
    private let instNode = AVAudioPlayerNode()
    private var isEngineConfigured = false
    private var currentStems: SeparatedStemsResult?

    /// Mid-Side + 160Hz / 6.8kHz frequency-split Vocal vs. Instrumental stem separator.
    func separateStems(
        from url: URL,
        isExternalInPlace: Bool,
        completion: @escaping (Result<SeparatedStemsResult, Error>) -> Void
    ) {
        DispatchQueue.main.async {
            self.isSeparating = true
            self.progress = 0.05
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

            let format = inFile.processingFormat
            let sr = format.sampleRate
            let totalFrames = inFile.length
            let chunkFrames: AVAudioFrameCount = 32768

            guard let outFormat = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2),
                  let inBuf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunkFrames),
                  let vocBuf = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: chunkFrames),
                  let instBuf = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: chunkFrames) else {
                DispatchQueue.main.async {
                    self.isSeparating = false
                    completion(.failure(NSError(domain: "ProStudyoStem", code: 500, userInfo: [NSLocalizedDescriptionKey: "Tampon belleği oluşturulamadı."])))
                }
                return
            }

            let cacheDir = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyoStems", isDirectory: true)
            try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
            let vocURL = cacheDir.appendingPathComponent("vocal_\(UUID().uuidString.prefix(6)).caf")
            let instURL = cacheDir.appendingPathComponent("instrumental_\(UUID().uuidString.prefix(6)).caf")

            guard let vocFile = try? AVAudioFile(forWriting: vocURL, settings: outFormat.settings),
                  let instFile = try? AVAudioFile(forWriting: instURL, settings: outFormat.settings) else {
                DispatchQueue.main.async {
                    self.isSeparating = false
                    completion(.failure(NSError(domain: "ProStudyoStem", code: 501, userInfo: [NSLocalizedDescriptionKey: "Kanal dosyaları oluşturulamadı."])))
                }
                return
            }

            // 160 Hz high-pass and 6.8 kHz low-pass for vocal formant region
            let dt = 1.0 / sr
            let hpAlpha = Float((1.0 / (2.0 * Double.pi * 160.0)) / ((1.0 / (2.0 * Double.pi * 160.0)) + dt))
            let lpAlpha = Float(dt / ((1.0 / (2.0 * Double.pi * 6800.0)) + dt))

            var prevMid: Float = 0
            var hpMid: Float = 0
            var lpMid: Float = 0
            var processed: AVAudioFramePosition = 0

            while processed < totalFrames {
                let toRead = AVAudioFrameCount(min(Int64(chunkFrames), totalFrames - processed))
                inBuf.frameLength = 0
                guard (try? inFile.read(into: inBuf, frameCount: toRead)) != nil,
                      inBuf.frameLength > 0,
                      let ch0 = inBuf.floatChannelData?[0],
                      let vL = vocBuf.floatChannelData?[0],
                      let vR = vocBuf.floatChannelData?[1],
                      let iL = instBuf.floatChannelData?[0],
                      let iR = instBuf.floatChannelData?[1] else { break }

                let n = Int(inBuf.frameLength)
                let ch1 = inBuf.format.channelCount >= 2 ? inBuf.floatChannelData?[1] : nil
                vocBuf.frameLength = inBuf.frameLength
                instBuf.frameLength = inBuf.frameLength

                for k in 0..<n {
                    let l = ch0[k]
                    let r = ch1 != nil ? ch1![k] : l
                    let mid = 0.5 * (l + r)
                    let side = 0.5 * (l - r)

                    // Vocal bandpass on center signal
                    hpMid = hpAlpha * (hpMid + mid - prevMid)
                    prevMid = mid
                    lpMid = lpMid + lpAlpha * (hpMid - lpMid)

                    // Suppress wide stereo bleed from vocal stem
                    let sideAtten = max(0.0, 1.0 - min(1.0, abs(side) / (abs(mid) + 1e-4)) * 0.65)
                    let vocalSample = max(-1.0, min(1.0, lpMid * sideAtten))

                    // Instrumental preserves sub-bass (<160Hz), air (>6.8kHz), and stereo side field
                    let subAndAir = mid - vocalSample
                    let instL = max(-1.0, min(1.0, subAndAir + side))
                    let instR = max(-1.0, min(1.0, subAndAir - side))

                    vL[k] = vocalSample
                    vR[k] = vocalSample
                    iL[k] = instL
                    iR[k] = instR
                }

                try? vocFile.write(from: vocBuf)
                try? instFile.write(from: instBuf)
                processed += AVAudioFramePosition(n)

                let p = Double(processed) / Double(max(1, totalFrames))
                DispatchQueue.main.async { self.progress = p }
            }

            let dur = Double(totalFrames) / sr
            let result = SeparatedStemsResult(vocalURL: vocURL, instrumentalURL: instURL, duration: dur)
            DispatchQueue.main.async {
                self.currentStems = result
                self.isSeparating = false
                self.progress = 1.0
                completion(.success(result))
            }
        }
    }

    func playStems() {
        guard let stems = currentStems,
              let vFile = try? AVAudioFile(forReading: stems.vocalURL),
              let iFile = try? AVAudioFile(forReading: stems.instrumentalURL) else { return }

        stopStems()
        if !isEngineConfigured {
            engine.attach(vocalNode)
            engine.attach(instNode)
            engine.connect(vocalNode, to: engine.mainMixerNode, format: vFile.processingFormat)
            engine.connect(instNode, to: engine.mainMixerNode, format: iFile.processingFormat)
            isEngineConfigured = true
        }
        vocalNode.volume = vocalVolume
        instNode.volume = instrumentalVolume
        vocalNode.scheduleFile(vFile, at: nil)
        instNode.scheduleFile(iFile, at: nil)

        do {
            if !engine.isRunning { try engine.start() }
            vocalNode.play()
            instNode.play()
            isPlayingStems = true
        } catch {
            isPlayingStems = false
        }
    }

    func stopStems() {
        vocalNode.stop()
        instNode.stop()
        if engine.isRunning {
            engine.stop()
        }
        isPlayingStems = false
    }

    deinit {
        stopStems()
    }
}

struct StemMixerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var audioEngine: AudioEngine
    @ObservedObject private var stemEngine = StemSeparatorEngine.shared

    @State private var stemsResult: SeparatedStemsResult? = nil
    @State private var errorMsg: String? = nil
    @State private var shareItem: ExportURLItem? = nil

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Vokal & Enstrümantal (Beat) Kanal Ayırıcı")
                    .font(.headline)
                    .foregroundColor(.white)

                if let song = audioEngine.currentSong {
                    Text("Aktif Parça: \(song.title)")
                        .font(.subheadline)
                        .foregroundColor(.cyan)

                    if stemEngine.isSeparating {
                        VStack(spacing: 8) {
                            ProgressView(value: stemEngine.progress).tint(.cyan)
                            Text("Kanallar ayrıştırılıyor... %\(Int(stemEngine.progress * 100))")
                                .font(.caption.monospacedDigit())
                                .foregroundColor(.cyan)
                        }
                    } else if let res = stemsResult {
                        VStack(spacing: 14) {
                            HStack(spacing: 8) {
                                presetBtn("Sadece Vokal") {
                                    stemEngine.vocalVolume = 1.0
                                    stemEngine.instrumentalVolume = 0.0
                                }
                                presetBtn("Sadece Beat") {
                                    stemEngine.vocalVolume = 0.0
                                    stemEngine.instrumentalVolume = 1.0
                                }
                                presetBtn("Dengeli") {
                                    stemEngine.vocalVolume = 1.0
                                    stemEngine.instrumentalVolume = 1.0
                                }
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("🎤 Vokal Seviyesi: %\(Int(stemEngine.vocalVolume * 100))")
                                    .font(.caption.weight(.bold)).foregroundColor(.cyan)
                                Slider(value: $stemEngine.vocalVolume, in: 0...1).tint(.cyan)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("🥁 Enstrümantal / Beat Seviyesi: %\(Int(stemEngine.instrumentalVolume * 100))")
                                    .font(.caption.weight(.bold)).foregroundColor(.orange)
                                Slider(value: $stemEngine.instrumentalVolume, in: 0...1).tint(.orange)
                            }

                            Button {
                                if stemEngine.isPlayingStems {
                                    stemEngine.stopStems()
                                } else {
                                    audioEngine.pause()
                                    stemEngine.playStems()
                                }
                            } label: {
                                Label(stemEngine.isPlayingStems ? "Durdur" : "Ayrılmış Kanalları Dinle",
                                      systemImage: stemEngine.isPlayingStems ? "stop.fill" : "play.fill")
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Color.cyan)
                                    .foregroundColor(.black)
                                    .cornerRadius(12)
                            }

                            HStack(spacing: 10) {
                                Button("Vokal Dışa Aktar") { shareItem = ExportURLItem(url: res.vocalURL) }
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                                    .background(Color.white.opacity(0.08)).foregroundColor(.white).cornerRadius(10)
                                Button("Beat Dışa Aktar") { shareItem = ExportURLItem(url: res.instrumentalURL) }
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                                    .background(Color.white.opacity(0.08)).foregroundColor(.white).cornerRadius(10)
                            }
                        }
                    } else {
                        Button {
                            audioEngine.pause()
                            stemEngine.separateStems(from: song.fileURL, isExternalInPlace: song.isExternalInPlace) { res in
                                switch res {
                                case .success(let r): stemsResult = r
                                case .failure(let e): errorMsg = e.localizedDescription
                                }
                            }
                        } label: {
                            Label("Vokal ve Enstrümantali Ayır", systemImage: "waveform.path.ecg.rectangle")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Color.cyan)
                                .foregroundColor(.black)
                                .cornerRadius(14)
                        }
                    }

                    if let err = errorMsg {
                        Text(err).font(.caption).foregroundColor(.red)
                    }
                } else {
                    Text("Kanalları ayırmak için önce bir şarkı seç.")
                        .foregroundColor(.gray)
                }

                Spacer()
            }
            .padding()
            .background(Color(red: 0.06, green: 0.07, blue: 0.10).ignoresSafeArea())
            .navigationTitle("Ses Ayırma (Stems)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") {
                        stemEngine.stopStems()
                        dismiss()
                    }
                }
            }
            .onDisappear { stemEngine.stopStems() }
            .sheet(item: $shareItem) { item in
                ShareSheet(items: [item.url])
            }
        }
        .preferredColorScheme(.dark)
    }

    private func presetBtn(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.caption.weight(.bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.10))
            .foregroundColor(.white)
            .cornerRadius(9)
    }
}
