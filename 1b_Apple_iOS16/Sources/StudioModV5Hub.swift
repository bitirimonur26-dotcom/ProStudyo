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
    @EnvironmentObject var design: DesignStore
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
            // 4 Odaklı DAW Sekmesi — Tema Uyumlu Belirgin İkonlu Sekme Şeridi
            HStack(spacing: 6) {
                dawTabButton(index: 0, title: "Yaz & Akış", icon: "text.alignleft", tint: Color(red: 0.22, green: 0.80, blue: 0.92))
                dawTabButton(index: 1, title: "Kaydet", icon: "mic.fill", tint: Color(red: 0.96, green: 0.36, blue: 0.45))
                dawTabButton(index: 2, title: "Miks & Stem", icon: "slider.horizontal.3", tint: Color(red: 0.97, green: 0.68, blue: 0.22))
                dawTabButton(index: 3, title: "Yayınla", icon: "paperplane.fill", tint: Color(red: 0.24, green: 0.86, blue: 0.68))
            }
            .padding(5)
            .background(design.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(design.border, lineWidth: 1))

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
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))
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
                        .foregroundColor(design.textPrimary)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundColor(design.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundColor(design.textSecondary)
            }
            .padding(12)
            .background(design.elevated, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(design.border, lineWidth: 1))
        }
    }

    private func dawTabButton(index: Int, title: String, icon: String, tint: Color) -> some View {
        let isSelected = selectedTab == index
        return Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                selectedTab = index
            }
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSelected ? tint : tint.opacity(0.16))
                        .frame(width: 26, height: 22)
                        .shadow(color: isSelected ? tint.opacity(0.45) : .clear, radius: 4, y: 1)
                    Image(systemName: icon)
                        .font(.system(size: 11.5, weight: .heavy))
                        .foregroundColor(isSelected ? .black : tint)
                }
                Text(title)
                    .font(.system(size: 10, weight: isSelected ? .heavy : .semibold))
                    .foregroundColor(isSelected ? design.textPrimary : design.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Capsule()
                    .fill(isSelected ? tint : Color.clear)
                    .frame(width: isSelected ? 16 : 0, height: 2.5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isSelected ? tint.opacity(0.14) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(isSelected ? tint.opacity(0.48) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
