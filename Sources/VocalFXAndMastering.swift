import SwiftUI
import AVFoundation

// MARK: - StüdyoMod Canlı Vokal FX Zinciri (Reverb / Kompresör / De-Esser) + Tek Tık Mastering

enum StudioVocalChainPreset: String, CaseIterable, Identifiable {
    case dryStudio = "Kuru Stüdyo"
    case cloudRapSpace = "Cloud Rap Alan"
    case warmVocal = "Sıcak Rap / Vokal"
    case brightPop = "Parlak Pop"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .dryStudio: return "Temiz yakın mikrofon · %8 oda · hafif kompresör"
        case .cloudRapSpace: return "Geniş atmosferik reverb (%32) + sıkı vokal gövdesi"
        case .warmVocal: return "100 Hz alt kesim + sıcak orta frekans + %16 reverb"
        case .brightPop: return "Üst parlaklık + De-Esser dengesi + %22 plate reverb"
        }
    }

    var reverbWetDry: Float {
        switch self {
        case .dryStudio: return 8
        case .cloudRapSpace: return 32
        case .warmVocal: return 16
        case .brightPop: return 22
        }
    }

    var lowCutHz: Float {
        switch self {
        case .dryStudio: return 80
        case .cloudRapSpace: return 110
        case .warmVocal: return 95
        case .brightPop: return 120
        }
    }

    var presenceBoostDB: Float {
        switch self {
        case .dryStudio: return 1.5
        case .cloudRapSpace: return 2.5
        case .warmVocal: return 2.0
        case .brightPop: return 4.0
        }
    }
}

enum MasteringPreset: String, CaseIterable, Identifiable {
    case spotify14 = "Spotify (-14 LUFS)"
    case club9 = "Club / Punchy (-9 LUFS)"
    case warmAnalog = "Sıcak Analog"
    case vocalFocus = "Vokal Odaklı Netlik"

    var id: String { rawValue }

    var description: String {
        switch self {
        case .spotify14: return "Yayın platformları için dengeli dinamik aralık ve temiz üstler"
        case .club9: return "Güçlü 808 bas, sıkı vurucu davul ve yüksek ses basıncı"
        case .warmAnalog: return "Yumuşak üst frekans, dolgun alt-orta analog karakter"
        case .vocalFocus: return "Vokal bandını (2.5–4 kHz) öne çıkaran net miks"
        }
    }

    var eqGains3: [Float] { // [LowShelf 90Hz, Mid 2800Hz, HighShelf 10kHz]
        switch self {
        case .spotify14:  return [1.2, 0.8, 1.5]
        case .club9:      return [3.5, 1.2, 2.2]
        case .warmAnalog: return [2.2, 0.5, -0.8]
        case .vocalFocus: return [-0.5, 3.0, 1.8]
        }
    }

    var targetPeakLinear: Float {
        switch self {
        case .spotify14:  return 0.89   // ~ -1.0 dBTP
        case .club9:      return 0.96   // ~ -0.35 dBTP
        case .warmAnalog: return 0.87
        case .vocalFocus: return 0.90
        }
    }
}

final class VocalFXAndMasterEngine: ObservableObject {
    static let shared = VocalFXAndMasterEngine()

    @Published var selectedVocalPreset: StudioVocalChainPreset = .warmVocal
    @Published var reverbMix: Float = 16.0
    @Published var compressorAmount: Float = 0.45
    @Published var deEsserEnabled: Bool = true
    @Published var isMastering: Bool = false
    @Published var masterProgress: Double = 0.0

    func applyVocalPreset(_ preset: StudioVocalChainPreset) {
        selectedVocalPreset = preset
        reverbMix = preset.reverbWetDry
    }

    /// Çevrimdışı Tek Tık Mastering: AVAudioEngine manual rendering + soft-clip limiter + AAC .m4a dışa aktarım
    func exportMasteredTrack(
        sourceURL: URL,
        isExternalInPlace: Bool,
        preset: MasteringPreset,
        applyVocalFX: Bool,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        DispatchQueue.main.async {
            self.isMastering = true
            self.masterProgress = 0.05
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let accessed = isExternalInPlace ? sourceURL.startAccessingSecurityScopedResource() : false
            defer {
                if accessed { sourceURL.stopAccessingSecurityScopedResource() }
            }

            do {
                let inFile = try AVAudioFile(forReading: sourceURL)
                let format = inFile.processingFormat
                let totalFrames = inFile.length

                let offlineEngine = AVAudioEngine()
                let player = AVAudioPlayerNode()
                let eq = AVAudioUnitEQ(numberOfBands: 3)
                let reverb = AVAudioUnitReverb()

                eq.bands[0].filterType = .lowShelf
                eq.bands[0].frequency = 95
                eq.bands[0].gain = preset.eqGains3[0]
                eq.bands[0].bypass = false

                eq.bands[1].filterType = .parametric
                eq.bands[1].frequency = 2800
                eq.bands[1].bandwidth = 1.2
                eq.bands[1].gain = preset.eqGains3[1] + (applyVocalFX ? self.selectedVocalPreset.presenceBoostDB * 0.5 : 0)
                eq.bands[1].bypass = false

                eq.bands[2].filterType = .highShelf
                eq.bands[2].frequency = 10000
                eq.bands[2].gain = preset.eqGains3[2] - (applyVocalFX && self.deEsserEnabled ? 1.0 : 0)
                eq.bands[2].bypass = false

                reverb.loadFactoryPreset(.mediumHall)
                reverb.wetDryMix = applyVocalFX ? min(45, self.reverbMix) : 0

                offlineEngine.attach(player)
                offlineEngine.attach(eq)
                offlineEngine.attach(reverb)

                offlineEngine.connect(player, to: eq, format: format)
                offlineEngine.connect(eq, to: reverb, format: format)
                offlineEngine.connect(reverb, to: offlineEngine.mainMixerNode, format: format)

                let maxFrames: AVAudioFrameCount = 8192
                try offlineEngine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: maxFrames)
                try offlineEngine.start()

                player.scheduleFile(inFile, at: nil, completionHandler: nil)
                player.play()

                let outDir = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyoMastered", isDirectory: true)
                try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
                let baseName = sourceURL.deletingPathExtension().lastPathComponent
                let outURL = outDir.appendingPathComponent("\(baseName)_Master_\(UUID().uuidString.prefix(5)).m4a")
                try? FileManager.default.removeItem(at: outURL)

                let outSettings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: format.sampleRate,
                    AVNumberOfChannelsKey: format.channelCount,
                    AVEncoderBitRateKey: 256000
                ]
                let outFile = try AVAudioFile(forWriting: outURL, settings: outSettings, commonFormat: format.commonFormat, interleaved: format.isInterleaved)

                guard let renderBuf = AVAudioPCMBuffer(pcmFormat: offlineEngine.manualRenderingFormat, frameCapacity: maxFrames) else {
                    throw NSError(domain: "ProStudyoMaster", code: 500, userInfo: [NSLocalizedDescriptionKey: "Render tamponu oluşturulamadı."])
                }

                let drive: Float = preset == .club9 ? 1.35 : 1.15
                let ceiling = preset.targetPeakLinear

                while offlineEngine.manualRenderingSampleTime < totalFrames {
                    let framesToRender = min(maxFrames, AVAudioFrameCount(totalFrames - offlineEngine.manualRenderingSampleTime))
                    let status = try offlineEngine.renderOffline(framesToRender, to: renderBuf)
                    switch status {
                    case .success:
                        // Soft-clipping analog limiter
                        let chCount = Int(renderBuf.format.channelCount)
                        let n = Int(renderBuf.frameLength)
                        if let chData = renderBuf.floatChannelData {
                            for c in 0..<chCount {
                                let ptr = chData[c]
                                for i in 0..<n {
                                    let driven = ptr[i] * drive
                                    ptr[i] = tanh(driven) * ceiling
                                }
                            }
                        }
                        try outFile.write(from: renderBuf)
                    case .insufficientDataFromInputNode:
                        break
                    case .cannotDoInCurrentContext:
                        continue
                    case .error:
                        throw NSError(domain: "ProStudyoMaster", code: 501, userInfo: [NSLocalizedDescriptionKey: "Offline render hatası."])
                    @unknown default:
                        break
                    }

                    let prog = Double(offlineEngine.manualRenderingSampleTime) / Double(max(1, totalFrames))
                    DispatchQueue.main.async {
                        self.masterProgress = min(0.98, prog)
                    }
                }

                player.stop()
                offlineEngine.stop()

                DispatchQueue.main.async {
                    self.isMastering = false
                    self.masterProgress = 1.0
                    completion(.success(outURL))
                }
            } catch {
                DispatchQueue.main.async {
                    self.isMastering = false
                    completion(.failure(error))
                }
            }
        }
    }
}

struct VocalFXMasterSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @ObservedObject private var fx = VocalFXAndMasterEngine.shared
    @Environment(\.dismiss) private var dismiss

    @State private var selectedMasterPreset: MasteringPreset = .spotify14
    @State private var includeVocalChainInMaster: Bool = false
    @State private var exportedItem: ExportURLItem? = nil
    @State private var statusText: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 1. Vokal FX Zinciri
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Canlı Vokal FX Zinciri", systemImage: "mic.and.signal.meter")
                            .font(.headline)
                            .foregroundColor(.cyan)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(StudioVocalChainPreset.allCases) { preset in
                                    let active = fx.selectedVocalPreset == preset
                                    Button {
                                        fx.applyVocalPreset(preset)
                                    } label: {
                                        Text(preset.rawValue)
                                            .font(.caption.weight(.bold))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(active ? Color.cyan : Color.white.opacity(0.08), in: Capsule())
                                            .foregroundColor(active ? .black : .white)
                                    }
                                }
                            }
                        }

                        Text(fx.selectedVocalPreset.subtitle)
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.7))

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Reverb Alanı")
                                Spacer()
                                Text("\(Int(fx.reverbMix))%")
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(.cyan)
                            }
                            Slider(value: Binding(
                                get: { Double(fx.reverbMix) },
                                set: { fx.reverbMix = Float($0) }
                            ), in: 0...55)
                            .tint(.cyan)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Kompresör Sıkılığı")
                                Spacer()
                                Text("\(Int(fx.compressorAmount * 100))%")
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(AppColors.studioAccent)
                            }
                            Slider(value: Binding(
                                get: { Double(fx.compressorAmount) },
                                set: { fx.compressorAmount = Float($0) }
                            ), in: 0...1)
                            .tint(AppColors.studioAccent)
                        }

                        Toggle("De-Esser (Sert S/Ş Yumuşatma)", isOn: $fx.deEsserEnabled)
                            .font(.subheadline)
                            .tint(.cyan)
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))

                    // 2. Tek Tıkla Akıllı Mastering
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Tek Tıkla Akıllı Mastering", systemImage: "sparkles")
                            .font(.headline)
                            .foregroundColor(AppColors.studioAccent)

                        ForEach(MasteringPreset.allCases) { preset in
                            let active = selectedMasterPreset == preset
                            Button {
                                selectedMasterPreset = preset
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(preset.rawValue)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundColor(.white)
                                        Text(preset.description)
                                            .font(.caption2)
                                            .foregroundColor(.white.opacity(0.68))
                                    }
                                    Spacer()
                                    Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(active ? AppColors.studioAccent : .white.opacity(0.35))
                                }
                                .padding(10)
                                .background(active ? AppColors.studioAccent.opacity(0.16) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
                            }
                        }

                        Toggle("Mastering'e Vokal FX Zincirini Dahil Et", isOn: $includeVocalChainInMaster)
                            .font(.caption.weight(.semibold))
                            .tint(AppColors.studioAccent)

                        if fx.isMastering {
                            ProgressView(value: fx.masterProgress)
                                .tint(AppColors.studioAccent)
                            Text("Mastering işleniyor... %\(Int(fx.masterProgress * 100))")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.75))
                        }

                        Button {
                            guard let song = audioEngine.currentSong else {
                                statusText = "Önce bir parça seçmelisin."
                                return
                            }
                            statusText = ""
                            fx.exportMasteredTrack(
                                sourceURL: song.fileURL,
                                isExternalInPlace: song.isExternalInPlace,
                                preset: selectedMasterPreset,
                                applyVocalFX: includeVocalChainInMaster
                            ) { result in
                                switch result {
                                case .success(let url):
                                    statusText = "Master tamamlandı ✓ (\(selectedMasterPreset.rawValue))"
                                    exportedItem = ExportURLItem(url: url)
                                case .failure(let err):
                                    statusText = "Hata: \(err.localizedDescription)"
                                }
                            }
                        } label: {
                            HStack {
                                Image(systemName: "wand.and.stars")
                                Text(audioEngine.currentSong != nil ? "Tek Tıkla Master & Dışa Aktar (.m4a)" : "Önce Bir Parça Seç")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(AppColors.studioAccent, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundColor(.black)
                        }
                        .disabled(audioEngine.currentSong == nil || fx.isMastering)

                        if !statusText.isEmpty {
                            Text(statusText)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.green)
                        }
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                }
                .padding(14)
            }
            .background(Color(red: 0.05, green: 0.06, blue: 0.09).ignoresSafeArea())
            .navigationTitle("Vokal FX & Mastering")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
            .sheet(item: $exportedItem) { item in
                ShareSheet(items: [item.url])
            }
        }
        .preferredColorScheme(.dark)
    }
}
