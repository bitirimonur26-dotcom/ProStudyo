import SwiftUI

// MARK: - 10-Bant Parametrik EQ + Kulaklık Profilleri & Canlı FFT Spektrum

enum HeadphoneEQPreset: String, CaseIterable, Identifiable {
    case flat = "Düz (Flat)"
    case airpodsPro = "AirPods Pro"
    case carAudio = "Araç Hoparlörü"
    case studioHeadphones = "Stüdyo Kulaklığı"
    case deepBass = "Derin 808 Bas"
    case vocalClarity = "Vokal Netliği"
    case nightMode = "Gece Dinleme"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .flat: return "slider.horizontal.3"
        case .airpodsPro: return "airpodspro"
        case .carAudio: return "car.fill"
        case .studioHeadphones: return "headphones"
        case .deepBass: return "speaker.wave.3.fill"
        case .vocalClarity: return "mic.fill"
        case .nightMode: return "moon.stars.fill"
        }
    }

    // 10 bant: 31, 62, 125, 250, 500, 1K, 2K, 4K, 8K, 16K Hz
    var gains: [Float] {
        switch self {
        case .flat:             return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        case .airpodsPro:       return [2.5, 2.0, 0.5, -1.0, -0.5, 0.5, 1.5, 2.0, 1.5, 1.0]
        case .carAudio:         return [3.5, 2.5, 1.0, -1.5, -1.0, 0.5, 1.5, 2.5, 2.0, 1.0]
        case .studioHeadphones: return [0.5, 0.5, 0.0, 0.0, 0.0, 0.5, 0.5, 1.0, 0.5, 0.5]
        case .deepBass:         return [5.5, 4.5, 2.5, 0.5, -1.0, -0.5, 0.5, 1.0, 1.0, 0.5]
        case .vocalClarity:     return [-2.0, -1.5, -0.5, 0.5, 1.5, 2.5, 3.5, 3.0, 1.5, 0.5]
        case .nightMode:        return [-3.0, -2.0, -1.0, 0.5, 1.0, 1.0, 0.5, -1.0, -2.0, -3.0]
        }
    }
}

struct LiveSpectrumBarsView: View {
    let bands: [CGFloat]
    let accentColor: Color
    let secondaryColor: Color

    var body: some View {
        GeometryReader { geo in
            let count = max(1, bands.count)
            let spacing: CGFloat = 4
            let barW = max(3, (geo.size.width - CGFloat(count - 1) * spacing) / CGFloat(count))
            HStack(alignment: .bottom, spacing: spacing) {
                ForEach(0..<count, id: \.self) { i in
                    let val = max(0.06, min(1.0, bands[i]))
                    RoundedRectangle(cornerRadius: barW * 0.45, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [secondaryColor, accentColor],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                        )
                        .frame(width: barW, height: max(6, geo.size.height * val))
                        .animation(.linear(duration: 0.08), value: val)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }
}

struct ParametricEQSheet: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @Environment(\.dismiss) private var dismiss

    private let labels = ["31", "62", "125", "250", "500", "1K", "2K", "4K", "8K", "16K"]
    @State private var showAudiophileDSP: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Odyofil Hi-Fi DSP & USB DAC Hızlı Erişim
                    Button {
                        showAudiophileDSP = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "hifispeaker.2.fill")
                                .foregroundColor(design.cyan)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Odyofil Hi-Fi DSP (Crossfeed · ALC · AutoEQ)")
                                    .font(design.font(12, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                Text(AudioOutputPathInfo.current().badgeText)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(design.studio)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundColor(design.textSecondary)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                    }
                    .buttonStyle(.plain)

                    // Canlı FFT Spektrum Analizörü
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("Canlı FFT Spektrum Analizörü", systemImage: "waveform.path.ecg")
                                .font(design.font(12.5, weight: .bold))
                                .foregroundColor(design.cyan)
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { audioEngine.parametric10BandEnabled },
                                set: { audioEngine.setParametric10BandEnabled($0) }
                            ))
                            .labelsHidden()
                            .tint(design.studio)
                        }

                        LiveSpectrumBarsView(
                            bands: audioEngine.spectrumBands,
                            accentColor: design.studio,
                            secondaryColor: design.cyan
                        )
                        .frame(height: 86)
                        .padding(.top, 4)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                    // Kulaklık & Hoparlör Profilleri
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Kulaklık & Ortam Profilleri")
                            .font(design.font(12.5, weight: .bold))
                            .foregroundColor(design.textSecondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(HeadphoneEQPreset.allCases) { preset in
                                    let active = audioEngine.selectedHeadphonePreset == preset
                                    Button {
                                        audioEngine.applyHeadphonePreset(preset)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: preset.icon)
                                                .font(.system(size: 12, weight: .bold))
                                            Text(preset.rawValue)
                                                .font(design.font(11.5, weight: .bold))
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(active ? design.studio : design.elevated, in: Capsule())
                                        .foregroundColor(active ? .black : design.textPrimary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))

                    // 10-Bant Parametrik EQ Kaydırıcıları
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            HStack(spacing: 4) {
                                Text("10-Bant Parametrik EQ (±12 dB)")
                                FeatureInfoButton(
                                    title: "10-Bant Parametrik EQ",
                                    detail: "Frekans bantlarını hassas ayarlamanı sağlar. Bluetooth hoparlörlerde (ses bombası) birden fazla bandı +6 dB üstüne çıkarmak kırpılma/bozulma yapabilir; temiz ses için ±3 dB aralığında kalın veya EQ'yu kapatın."
                                )
                            }
                                .font(design.font(12.5, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            Spacer()
                            Button("Sıfırla") {
                                audioEngine.applyHeadphonePreset(.flat)
                            }
                            .font(design.font(11.5, weight: .bold))
                            .foregroundColor(design.accent)
                        }

                        ForEach(0..<10, id: \.self) { idx in
                            let val = idx < audioEngine.eq10BandGains.count ? audioEngine.eq10BandGains[idx] : 0
                            HStack(spacing: 10) {
                                Text("\(labels[idx]) Hz")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(design.textSecondary)
                                    .frame(width: 52, alignment: .leading)

                                Slider(
                                    value: Binding(
                                        get: { Double(val) },
                                        set: { audioEngine.set10BandGain(index: idx, gain: Float($0)) }
                                    ),
                                    in: -12...12,
                                    step: 0.5
                                )
                                .tint(val >= 0 ? design.cyan : design.accent)

                                Text(String(format: "%+.1f", val))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(design.textPrimary)
                                    .frame(width: 42, alignment: .trailing)
                            }
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                }
                .padding(14)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("10-Bant EQ & Spektrum")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .sheet(isPresented: $showAudiophileDSP) {
                AudiophileDSPSheet()
            }
            .onAppear { audioEngine.setSpectrumMonitoringActive(true) }
            .onDisappear { audioEngine.setSpectrumMonitoringActive(false) }
        }
    }
}
