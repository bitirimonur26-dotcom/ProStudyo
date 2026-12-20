import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

// MARK: - ProStüdyo v5.1 Audiophile Hi-Fi DSP Paketi
// 1. Crossfeed | 2. Adaptive Loudness (ALC) | 3. AutoEQ / APO Import + L/R Balance + Mono
// 4. Gapless + Skip Silence | 5. Sıfır-Ses-Kısma Subsonic (<25 Hz) | 6. ReplayGain + USB DAC Yolu

enum AudioBufferProfile: String, CaseIterable, Identifiable {
    case ultraStablePlayback = "Ultra-Kararlı (1024 · Pil)"
    case balanced = "Dengeli (512)"
    case lowLatencyRecord = "Düşük Gecikme (256 · Kayıt)"

    var id: String { rawValue }

    var durationSeconds: TimeInterval {
        switch self {
        case .ultraStablePlayback: return 1024.0 / 44100.0
        case .balanced: return 512.0 / 44100.0
        case .lowLatencyRecord: return 256.0 / 44100.0
        }
    }
}

enum ReplayGainMode: String, CaseIterable, Identifiable {
    case off = "Kapalı"
    case track = "Track Gain"
    case album = "Album Gain"
    var id: String { rawValue }
}

struct AudioOutputPathInfo: Equatable {
    let portName: String
    let portCategory: String   // "USB DAC", "Bluetooth", "Kablolu", "Hoparlör"
    let sampleRateKHz: Double
    let channels: Int
    let latencyMs: Double
    let isExternalDAC: Bool

    static func current() -> AudioOutputPathInfo {
        let session = AVAudioSession.sharedInstance()
        let out = session.currentRoute.outputs.first
        let name = out?.portName ?? "iPhone Hoparlör"
        let portType = out?.portType ?? .builtInSpeaker
        let sr = session.sampleRate / 1000.0
        let ch = max(1, session.outputNumberOfChannels)
        let lat = session.outputLatency * 1000.0

        let category: String
        let isDAC: Bool
        switch portType {
        case .usbAudio:
            category = "USB DAC (Hi-Res)"
            isDAC = true
        case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP:
            category = "Bluetooth"
            isDAC = false
        case .headphones, .lineOut:
            category = "Kablolu Çıkış"
            isDAC = false
        case .carAudio:
            category = "CarPlay / Araç"
            isDAC = false
        case .airPlay:
            category = "AirPlay"
            isDAC = false
        default:
            category = "Dahili Hoparlör"
            isDAC = false
        }

        return AudioOutputPathInfo(
            portName: name,
            portCategory: category,
            sampleRateKHz: sr > 0 ? sr : 44.1,
            channels: ch,
            latencyMs: lat,
            isExternalDAC: isDAC
        )
    }

    var badgeText: String {
        String(format: "%.1f kHz · %dch · %@", sampleRateKHz, channels, portCategory)
    }
}

// MARK: - ReplayGain Etiket Okuyucu (Track / Album Gain)

struct ReplayGainMetadata {
    let trackGainDB: Float?
    let albumGainDB: Float?
}

final class ReplayGainTagReader {
    static let shared = ReplayGainTagReader()

    func readTags(from url: URL) -> ReplayGainMetadata {
        let asset = AVURLAsset(url: url)
        var trackDB: Float? = nil
        var albumDB: Float? = nil

        for item in asset.metadata {
            let keyStr = (item.commonKey?.rawValue ?? (item.key as? String) ?? "").lowercased()
            guard let valStr = item.stringValue?.lowercased() else { continue }
            if keyStr.contains("replaygain_track_gain") || keyStr.contains("r128_track_gain") {
                trackDB = parseGainDB(valStr)
            } else if keyStr.contains("replaygain_album_gain") || keyStr.contains("r128_album_gain") {
                albumDB = parseGainDB(valStr)
            }
        }
        return ReplayGainMetadata(trackGainDB: trackDB, albumGainDB: albumDB)
    }

    private func parseGainDB(_ raw: String) -> Float? {
        let cleaned = raw
            .replacingOccurrences(of: "db", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Float(cleaned)
    }
}

// MARK: - AutoEQ / Equalizer APO (.txt) Parser & Hazır Referans Kulaklık Profilleri

struct AutoEQProfile: Identifiable {
    let id = UUID()
    let name: String
    let subtitle: String
    let gains10: [Float]   // 31, 62, 125, 250, 500, 1K, 2K, 4K, 8K, 16K
}

final class AutoEQParser {
    static let shared = AutoEQParser()
    private let targetFreqs: [Float] = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]

    static let builtInAutoEQProfiles: [AutoEQProfile] = [
        AutoEQProfile(
            name: "AirPods Pro 2 (Harman)",
            subtitle: "Temiz alt-bas + doğal üst-orta",
            gains10: [1.8, 1.4, 0.2, -0.8, -0.4, 0.4, 1.2, 1.6, 0.8, 1.2]
        ),
        AutoEQProfile(
            name: "AirPods Max (AutoEQ)",
            subtitle: "Sıcak orta bant + açık sahne",
            gains10: [1.0, 0.8, 0.0, -0.6, 0.4, 1.2, 2.2, 1.8, 0.6, 1.0]
        ),
        AutoEQProfile(
            name: "Sony WH-1000XM5 (AutoEQ)",
            subtitle: "Çamurlu bası temizler, vokali açar",
            gains10: [-1.5, -2.2, -2.5, -1.8, 0.2, 1.4, 2.4, 2.8, 1.5, 1.2]
        ),
        AutoEQProfile(
            name: "Sennheiser HD 650 (AutoEQ)",
            subtitle: "Sub-bas desteği + referans netlik",
            gains10: [4.2, 2.8, 0.6, -0.8, -0.4, 0.0, 0.6, 1.2, 1.6, 1.0]
        ),
        AutoEQProfile(
            name: "Beyerdynamic DT 770 Pro",
            subtitle: "8 kHz keskinliğini yumuşatır",
            gains10: [1.5, 0.8, -0.6, 0.4, 0.8, 0.4, 1.0, 1.4, -3.2, -1.0]
        ),
        AutoEQProfile(
            name: "Audio-Technica ATH-M50x",
            subtitle: "Dengeli stüdyo monitör eğrisi",
            gains10: [1.2, 0.4, -1.4, -1.0, 0.6, 1.0, 1.2, -0.8, -1.2, 0.8]
        )
    ]

    /// Equalizer APO / AutoEQ .txt dosyasını 10-bant parametrik EQ'ya dönüştürür (Preamp'ı yok sayar, sesi kısmaz!)
    func parseAPOTo10BandGains(_ text: String) -> [Float]? {
        var accum = [Float](repeating: 0, count: 10)
        var matchedAny = false

        let lines = text.components(separatedBy: .newlines)
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.lowercased().hasPrefix("filter"),
                  trimmed.uppercased().contains(" ON ") else { continue }

            guard let fcRange = trimmed.range(of: #"Fc\s+([0-9]+(?:\.[0-9]+)?)"#, options: .regularExpression),
                  let gainRange = trimmed.range(of: #"Gain\s+([+-]?[0-9]+(?:\.[0-9]+)?)"#, options: .regularExpression) else {
                continue
            }

            let fcStr = String(trimmed[fcRange]).replacingOccurrences(of: "Fc", with: "").trimmingCharacters(in: .whitespaces)
            let gainStr = String(trimmed[gainRange]).replacingOccurrences(of: "Gain", with: "").trimmingCharacters(in: .whitespaces)

            guard let fc = Float(fcStr), let gain = Float(gainStr) else { continue }
            matchedAny = true

            // En yakın logaritmik banda dağıt
            let logFc = log2(max(20, fc))
            var bestIdx = 0
            var bestDist: Float = 999
            for (idx, tf) in targetFreqs.enumerated() {
                let d = abs(log2(tf) - logFc)
                if d < bestDist {
                    bestDist = d
                    bestIdx = idx
                }
            }
            accum[bestIdx] = max(-12, min(12, accum[bestIdx] + gain))
        }

        return matchedAny ? accum : nil
    }
}

// MARK: - Audiophile Hi-Fi DSP Ayar Ekranı

struct AudiophileDSPSheet: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @Environment(\.dismiss) private var dismiss

    private var outputInfo: AudioOutputPathInfo { audioEngine.currentOutputPathInfo }
    @State private var showAPOImporter: Bool = false
    @State private var apoPasteText: String = ""
    @State private var importFeedback: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // 1. Canlı Hi-Fi Çıkış & USB DAC Yolu Kartı
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: outputInfo.isExternalDAC ? "cable.connector.horizontal" : "hifispeaker.fill")
                                .foregroundColor(outputInfo.isExternalDAC ? .green : design.cyan)
                            Text("Aktif Ses Çıkış Yolu & DAC")
                                .font(design.font(12.5, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            Spacer()
                            Button("Yenile") {
                                audioEngine.updateCurrentOutputRoute()
                            }
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.cyan)
                        }

                        Text(outputInfo.portName)
                            .font(design.font(15, weight: .bold))
                            .foregroundColor(design.textPrimary)

                        HStack(spacing: 8) {
                            Text(outputInfo.badgeText)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(outputInfo.isExternalDAC ? .green : design.studio)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background((outputInfo.isExternalDAC ? Color.green : design.studio).opacity(0.16), in: Capsule())

                            Text(String(format: "Gecikme: %.1f ms", outputInfo.latencyMs))
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(design.textSecondary)
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                    // 1b. Ses Motoru Sağlığı, I/O Tampon & Pil/Isı Koruması (v5.2)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: "thermometer.snowflake")
                                .foregroundColor(.green)
                            Text("Pil, Isı Koruması & Ses Motoru Sağlığı")
                                .font(design.font(12.5, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            Spacer()
                            Text(audioEngine.thermalStateLabel)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundColor(audioEngine.isThermalThrottling ? .orange : .green)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background((audioEngine.isThermalThrottling ? Color.orange : Color.green).opacity(0.16), in: Capsule())
                        }

                        Picker("I/O Tampon", selection: Binding(
                            get: { audioEngine.bufferProfile },
                            set: { audioEngine.setBufferProfile($0) }
                        )) {
                            ForEach(AudioBufferProfile.allCases) { prof in
                                Text(prof.rawValue).tag(prof)
                            }
                        }
                        .pickerStyle(.menu)

                        Toggle("Doğal Örnekleme Hızı Eşleştir (Native Sample-Rate)", isOn: $audioEngine.nativeSampleRateMatching)
                            .font(design.font(12.5, weight: .semibold))
                            .tint(design.cyan)

                        HStack {
                            Text("Düşük Güç Modu: \(audioEngine.isLowPowerMode ? "Aktif (Otomatik Tasarruf)" : "Kapalı")")
                            Spacer()
                            Text("Rota Kurtarma: \(audioEngine.routeRecoveryCount)")
                        }
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(design.textSecondary)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                    // 1.5. Tek Tık "Saf Stüdyo Sesi" (Bluetooth Hoparlör / Ses Bombası Koruması)
                    Button {
                        audioEngine.toggleEQ(false)
                        audioEngine.setCrossfeed(enabled: false)
                        audioEngine.setALCEnabled(false)
                        audioEngine.setSubsonicFilterEnabled(false)
                        audioEngine.setStereoBalance(0)
                        audioEngine.setMonoOutputEnabled(false)
                        audioEngine.setReplayGainMode(.off)
                        audioEngine.setPitchSemitones(0)
                        audioEngine.setPlaybackRate(1.0)
                        audioEngine.showStatus("Saf Stüdyo Sesi aktif: Tüm DSP ve EQ kapatıldı")
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.black)
                                .frame(width: 32, height: 32)
                                .background(Color.mint, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Saf Stüdyo Sesi (Tüm DSP'yi Kapat)")
                                    .font(design.font(13, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                Text("Bluetooth hoparlörde (ses bombası) veya bozulma duyarsan tek tıkla orijinal master sese dön.")
                                    .font(design.font(11))
                                    .foregroundColor(design.textSecondary)
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Color.mint.opacity(0.12)))
                        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Color.mint.opacity(0.42), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    // 2. Crossfeed & Adaptive Loudness (ALC) & Subsonic (<25 Hz)
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Odyofil Sahne & Dinamik Kalite")
                                .font(design.font(12.5, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            FeatureInfoButton(
                                title: "Odyofil Sahne & Dinamik Kalite",
                                detail: "Crossfeed yalnızca kulaklık içindir; Bluetooth hoparlörde (ses bombası) faz bozulması yapabileceği için kapalı tutun. Adaptive Loudness sadece çok kısık seste etkilidir; yüksek seste kapalı kalması önerilir."
                            )
                            Spacer()
                        }

                        Toggle("Kulaklık Crossfeed (Doğal Monitör Sahnesi)", isOn: Binding(
                            get: { audioEngine.crossfeedEnabled },
                            set: { audioEngine.setCrossfeed(enabled: $0) }
                        ))
                        .font(design.font(13, weight: .semibold))
                        .tint(design.cyan)

                        if audioEngine.crossfeedEnabled {
                            HStack {
                                Text("Sahne Doğallığı")
                                    .font(design.font(11.5))
                                    .foregroundColor(design.textSecondary)
                                Slider(value: Binding(
                                    get: { Double(audioEngine.crossfeedStrength) },
                                    set: { audioEngine.setCrossfeed(enabled: true, strength: Float($0)) }
                                ), in: 0.1...1.0)
                                .tint(design.cyan)
                                Text("\(Int(audioEngine.crossfeedStrength * 100))%")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .frame(width: 38)
                            }
                        }

                        Divider()

                        Toggle("Adaptive Loudness (Düşük Seste Bas/Tiz Koruma)", isOn: Binding(
                            get: { audioEngine.alcEnabled },
                            set: { audioEngine.setALCEnabled($0) }
                        ))
                        .font(design.font(13, weight: .semibold))
                        .tint(design.studio)

                        Text("Kısık seste insan kulağının kaybettiği alt bas ve üst parlaklığı dinamik telafi eder.")
                            .font(design.font(11))
                            .foregroundColor(design.textSecondary)

                        Divider()

                        Toggle("Subsonic Temizleyici (<24 Hz · Sıfır Ses Kısma)", isOn: Binding(
                            get: { audioEngine.subsonicFilterEnabled },
                            set: { audioEngine.setSubsonicFilterEnabled($0) }
                        ))
                        .font(design.font(13, weight: .semibold))
                        .tint(.green)

                        Text("Duyulmayan 24 Hz altı çamuru temizler; çıkış ses seviyesini kesinlikle kısmaz (0 dB kayıp).")
                            .font(design.font(11))
                            .foregroundColor(design.textSecondary)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                    // 3. Kanal Balansı (L/R), Mono & Gapless / Skip Silence / ReplayGain
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Kanal Kontrolü, Akış & ReplayGain")
                                .font(design.font(12.5, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            FeatureInfoButton(
                                title: "Kanal Kontrolü & ReplayGain",
                                detail: "Sol/Sağ balans ve Mono modu özel dinleme içindir (normal müzikte merkezde ve stereo bırakın). ReplayGain albüm/parça arası ani ses farklarını eşitler."
                            )
                            Spacer()
                        }

                        HStack {
                            Text("Sol / Sağ Balans")
                                .font(design.font(12.5, weight: .semibold))
                            Spacer()
                            Text(abs(audioEngine.stereoBalance) < 0.04 ? "Merkez" : (audioEngine.stereoBalance < 0 ? String(format: "L %.0f%%", abs(audioEngine.stereoBalance) * 100) : String(format: "R %.0f%%", audioEngine.stereoBalance * 100)))
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                .foregroundColor(design.cyan)
                            if abs(audioEngine.stereoBalance) >= 0.04 {
                                Button("Ortala") { audioEngine.setStereoBalance(0) }
                                    .font(design.font(11, weight: .bold))
                                    .foregroundColor(design.accent)
                            }
                        }
                        Slider(value: Binding(
                            get: { Double(audioEngine.stereoBalance) },
                            set: { audioEngine.setStereoBalance(Float($0)) }
                        ), in: -1...1)
                        .tint(design.cyan)

                        Toggle("Mono Çıkış (Stüdyo Faz Kontrolü)", isOn: Binding(
                            get: { audioEngine.monoOutputEnabled },
                            set: { audioEngine.setMonoOutputEnabled($0) }
                        ))
                        .font(design.font(13, weight: .semibold))
                        .tint(design.accent)

                        Divider()

                        Toggle("Gerçek Gapless Geçiş (Sıfır Boşluk)", isOn: $audioEngine.gaplessEnabled)
                            .font(design.font(13, weight: .semibold))
                            .tint(design.studio)

                        Toggle("Akıllı Sessizlik Atlama (Skip Silence)", isOn: $audioEngine.skipSilenceEnabled)
                            .font(design.font(13, weight: .semibold))
                            .tint(design.cyan)

                        Divider()

                        HStack {
                            Text("ReplayGain Etiket Modu")
                                .font(design.font(12.5, weight: .semibold))
                            Spacer()
                            Picker("ReplayGain", selection: Binding(
                                get: { audioEngine.replayGainMode },
                                set: { audioEngine.setReplayGainMode($0) }
                            )) {
                                ForEach(ReplayGainMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.menu)
                        }
                        if let rgText = audioEngine.activeReplayGainInfo {
                            Text("Aktif parça etiketi: \(rgText)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(design.cyan)
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                    // 4. AutoEQ / Equalizer APO Kulaklık Profilleri & .txt İçe Aktar
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("AutoEQ Kulaklık Düzeltme & APO İçe Aktar")
                                .font(design.font(12.5, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            Spacer()
                            Button {
                                showAPOImporter = true
                            } label: {
                                Label(".txt Yükle", systemImage: "doc.badge.plus")
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(design.studio)
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(AutoEQParser.builtInAutoEQProfiles) { prof in
                                    Button {
                                        audioEngine.applyAutoEQ10BandGains(prof.gains10, label: prof.name)
                                        importFeedback = "\(prof.name) 10-bant EQ'ya uygulandı ✓"
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(prof.name)
                                                .font(design.font(12, weight: .bold))
                                                .foregroundColor(design.textPrimary)
                                            Text(prof.subtitle)
                                                .font(design.font(10))
                                                .foregroundColor(design.textSecondary)
                                        }
                                        .padding(10)
                                        .background(design.elevated, in: RoundedRectangle(cornerRadius: 12))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        TextField("AutoEQ / Equalizer APO satırlarını buraya yapıştır...", text: $apoPasteText, axis: .vertical)
                            .lineLimit(2...4)
                            .font(.system(size: 11, design: .monospaced))
                            .padding(8)
                            .background(design.elevated, in: RoundedRectangle(cornerRadius: 10))

                        Button {
                            if let parsed = AutoEQParser.shared.parseAPOTo10BandGains(apoPasteText) {
                                audioEngine.applyAutoEQ10BandGains(parsed, label: "Özel AutoEQ")
                                importFeedback = "Özel AutoEQ profili 10-bant EQ'ya aktarıldı ✓"
                            } else {
                                importFeedback = "Geçerli AutoEQ/APO 'Filter ... Fc ... Gain ...' satırı bulunamadı."
                            }
                        } label: {
                            Text("Yapıştırılan AutoEQ Profilini Uygula")
                                .font(design.font(12, weight: .bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(design.cyan.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
                                .foregroundColor(design.cyan)
                        }

                        if !importFeedback.isEmpty {
                            Text(importFeedback)
                                .font(design.font(11.5, weight: .semibold))
                                .foregroundColor(.green)
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                }
                .padding(14)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("Odyofil Hi-Fi DSP")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .fileImporter(isPresented: $showAPOImporter, allowedContentTypes: [.plainText]) { result in
                if case .success(let url) = result {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    if let content = try? String(contentsOf: url, encoding: .utf8),
                       let parsed = AutoEQParser.shared.parseAPOTo10BandGains(content) {
                        audioEngine.applyAutoEQ10BandGains(parsed, label: url.deletingPathExtension().lastPathComponent)
                        importFeedback = "\(url.lastPathComponent) 10-bant EQ'ya uygulandı ✓"
                    } else {
                        importFeedback = "Dosya geçerli bir AutoEQ/APO profili içermiyor."
                    }
                }
            }
        }
    }
}
