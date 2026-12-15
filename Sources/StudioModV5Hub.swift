import SwiftUI

// MARK: - Sütun 5: StüdyoMod v5.0 4 Sekmeli Odaklı DAW Arayüzü + Tam Ekran Kayıt Teleprompter Modu

struct StudioTeleprompterView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @ObservedObject private var mt = StudioMultitrackEngine.shared
    @Environment(\.dismiss) private var dismiss

    let songTitle: String
    let lyricsText: String
    let bpm: Int

    @State private var scrollOffset: CGFloat = 0
    @State private var beatPulse: Bool = false
    @State private var pulseTimer: Timer? = nil

    private var lines: [String] {
        lyricsText.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 14) {
                // Üst Bar: Başlık + BPM Vuruş Işığı + Kapat
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(songTitle)
                            .font(.headline.weight(.bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text("TELEPROMPTER KAYIT MODU • \(bpm) BPM")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundColor(AppColors.studioAccent)
                    }
                    Spacer()

                    Circle()
                        .fill(beatPulse ? AppColors.studioAccent : Color.white.opacity(0.18))
                        .frame(width: 14, height: 14)
                        .scaleEffect(beatPulse ? 1.25 : 1.0)
                        .animation(.easeOut(duration: 0.12), value: beatPulse)

                    Button("Kapat") {
                        mt.stopAll()
                        dismiss()
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.leading, 10)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                // Büyük, Dikkat Dağıtmayan Akan Sözler
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if lines.isEmpty {
                            Text("Henüz söz eklenmedi.\nStüdyoMod editörüne söz yazarak teleprompter'ı doldurabilirsin.")
                                .font(.title2.weight(.bold))
                                .foregroundColor(.white.opacity(0.55))
                        } else {
                            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                                let isSection = line.hasPrefix("[") && line.hasSuffix("]")
                                Text(line)
                                    .font(.system(size: isSection ? 17 : 28, weight: isSection ? .heavy : .bold))
                                    .foregroundColor(isSection ? AppColors.studioAccent : .white)
                                    .lineSpacing(6)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 28)
                }

                // Alt Büyük Kayıt / Durdur / Tekrar Al Kontrol Barı
                VStack(spacing: 8) {
                    if !mt.statusMessage.isEmpty {
                        Text(mt.statusMessage)
                            .font(.caption.weight(.bold))
                            .foregroundColor(.cyan)
                    }

                    HStack(spacing: 14) {
                        Button {
                            mt.stopAll()
                            mt.startPunchOrDirectRecording(bpm: bpm)
                        } label: {
                            Label("Tekrar Al", systemImage: "arrow.counterclockwise")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .background(Color.white.opacity(0.14), in: Capsule())
                                .foregroundColor(.white)
                        }

                        Button {
                            if mt.isRecording {
                                mt.stopAll()
                            } else {
                                if let cur = audioEngine.currentSong {
                                    mt.loadBeat(from: cur)
                                }
                                mt.startPunchOrDirectRecording(bpm: bpm)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: mt.isRecording ? "stop.fill" : "record.circle.fill")
                                    .font(.title3)
                                Text(mt.countdownBeatsLeft > 0 ? "HAZIRLAN: \(mt.countdownBeatsLeft)" : (mt.isRecording ? "KAYDI DURDUR" : "KAYDA BAŞLA"))
                                    .font(.headline.weight(.heavy))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(mt.isRecording ? Color.red : AppColors.studioAccent, in: Capsule())
                            .foregroundColor(mt.isRecording ? .white : .black)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 22)
            }
        }
        .onAppear {
            ScreenAwakeManager.shared.acquire(reason: "teleprompter")
            let interval = 60.0 / Double(max(60, min(180, bpm)))
            let t = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
                beatPulse = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    beatPulse = false
                }
            }
            t.tolerance = 0.03
            pulseTimer = t
        }
        .onDisappear {
            ScreenAwakeManager.shared.release(reason: "teleprompter")
            pulseTimer?.invalidate()
            pulseTimer = nil
        }
    }
}

struct StudioModV5CommandHub: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @Binding var lyricsText: String
    let songTitle: String
    let bpm: Int
    let musicalKey: String

    let onOpenPromptSheet: () -> Void
    let onOpenReelsSheet: () -> Void
    let onOpenVocalFXMaster: () -> Void
    let onOpenABCompare: () -> Void

    @State private var selectedTab: Int = 0
    @State private var showTeleprompter: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 4 Odaklı DAW Sekmesi
            Picker("StüdyoMod v5", selection: $selectedTab) {
                Text("1. Yaz & Akış").tag(0)
                Text("2. Kaydet").tag(1)
                Text("3. Miks & Stem").tag(2)
                Text("4. Yayınla").tag(3)
            }
            .pickerStyle(.segmented)

            if selectedTab == 0 {
                TurkishFlowWorkshopView(lyricsText: $lyricsText, bpm: bpm)
                StudioAIProductionCockpitView(bpm: bpm, musicalKey: musicalKey)
            } else if selectedTab == 1 {
                Button {
                    showTeleprompter = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "text.viewfinder")
                        Text("Tam Ekran Kayıt / Teleprompter Modunu Aç")
                            .font(.subheadline.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(colors: [Color.red.opacity(0.85), Color.orange.opacity(0.85)], startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
                    .foregroundColor(.white)
                }

                StudioMultitrackRecorderView(targetBPM: bpm)
            } else if selectedTab == 2 {
                HStack(spacing: 8) {
                    Button {
                        onOpenVocalFXMaster()
                    } label: {
                        Label("Vokal FX & Master", systemImage: "mic.and.signal.meter")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.green.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundColor(.green)
                    }
                    Button {
                        onOpenABCompare()
                    } label: {
                        Label("A/B LUFS Kıyasla", systemImage: "waveform.path.ecg")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.cyan.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundColor(.cyan)
                    }
                }
                StudioProMixAndMasterView()
            } else {
                VStack(spacing: 10) {
                    publishTile(
                        title: "9:16 LRC Reels / TikTok / Shorts Videosu",
                        subtitle: "Kapak + canlı dalga formu + senkronize akan sözlerle dikey video",
                        icon: "film.stack",
                        color: .pink,
                        action: onOpenReelsSheet
                    )
                    publishTile(
                        title: "Prompt + Şarkı Kartı Paylaş (1080×1350)",
                        subtitle: "BPM, tonalite, LUFS ve Style Prompt görsel kartı oluştur",
                        icon: "wand.and.stars",
                        color: .cyan,
                        action: onOpenPromptSheet
                    )
                    publishTile(
                        title: "Tek Tıkla Akıllı Mastering (.m4a)",
                        subtitle: "Spotify -14 LUFS / Club -9 LUFS yayın master çıktısı",
                        icon: "sparkles",
                        color: AppColors.studioAccent,
                        action: onOpenVocalFXMaster
                    )
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.04)))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppColors.studioAccent.opacity(0.26), lineWidth: 1)
        )
        .fullScreenCover(isPresented: $showTeleprompter) {
            StudioTeleprompterView(
                songTitle: songTitle,
                lyricsText: lyricsText,
                bpm: bpm
            )
        }
    }

    private func publishTile(title: String, subtitle: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3.weight(.bold))
                    .foregroundColor(color)
                    .frame(width: 40, height: 40)
                    .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.68))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundColor(.white.opacity(0.45))
            }
            .padding(12)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
        }
    }
}
