import SwiftUI
import UIKit

// ============================================================================
// ProStüdyo Reusable UI Kit — Module: StudioLoungeScreensaverView
// Bağımsız, yeniden kullanılabilir Hi-Fi Lounge & Tam Ekran VU Ekran Koruyucu.
// - Gerçek Stereo Sol/Sağ (L/R) PCM RMS -> Analog VU dB (-20 ... +3 dB)
// - Yavaş dönen vinil plak + canlı ses dalgası ilerleme çubuğu
// - Tek dokunuşla Dikey & Yatay Tam Ekran Aksesuar / Ekran Koruyucu Modu
// - OLED yanma koruması (mikro piksel kaydırma) + Gece Parlaklık Kısma
// - 4 Tema tam uyumlu (Mat Obsidyen, Sıcak Krem, Saf Minimal, Gece Mavisi)
// ============================================================================

// MARK: - 1. Reusable Component: Authentic Analog VU Meter Dial (-20 ... +3 dB)
struct StudioAnalogVUMeterDial: View {
    let channelLabel: String          // "L" veya "R"
    let dbValue: Float                // -20.0 ... +3.0
    let accentColor: Color            // Sol: Kehribar (#FAAE3D), Sağ: Buz Mavisi (#38CCEB)
    let isDark: Bool
    let isCompact: Bool

    private let tickMarks: [(label: String, db: Float)] = [
        ("-20", -20),
        ("-10", -10),
        ("-5", -5),
        ("-3", -3),
        ("0", 0),
        ("+3", 3)
    ]

    /// -20 dB -> 0.0, +3 dB -> 1.0 (gerçek logaritmik VU yay dağılımı)
    private func normalizedPosition(for db: Float) -> Double {
        let clamped = min(3.0, max(-20.0, Double(db)))
        // Klasik VU ölçeği: üst bölge (-5..+3 dB) görsel olarak daha geniş açılır
        let linear = (clamped + 20.0) / 23.0
        return pow(linear, 1.32)
    }

    /// Yay açısı: sol -44° ... sağ +44°
    private func needleAngleDegrees(for db: Float) -> Double {
        let t = normalizedPosition(for: db)
        return -44.0 + t * 88.0
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let pivotX = w * 0.5
            let pivotY = h * 1.06
            let arcRadius = min(w * 0.68, h * 0.86)
            let clampedDB = min(3.0, max(-20.0, dbValue))
            let intensity = normalizedPosition(for: clampedDB)
            let isHot = clampedDB >= 0.0

            ZStack {
                // Cam Gövde + İnce Izgara
                RoundedRectangle(cornerRadius: isCompact ? 12 : 16, style: .continuous)
                    .fill(
                        isDark
                            ? Color(red: 0.06, green: 0.075, blue: 0.10)
                            : Color(red: 0.94, green: 0.95, blue: 0.97)
                    )

                // Sinyalle Nefes Alan İç Arka Işık Halesi
                RadialGradient(
                    colors: [
                        (isHot ? Color(hex: "#F55C73") : accentColor).opacity(isDark ? (0.14 + intensity * 0.24) : (0.10 + intensity * 0.18)),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.5, y: 0.82),
                    startRadius: 4,
                    endRadius: max(w * 0.65, 60)
                )
                .clipShape(RoundedRectangle(cornerRadius: isCompact ? 12 : 16, style: .continuous))

                // Hassas Analog Ölçek & Çizgiler (Canvas: 60 FPS GPU-dostu vektör çizim)
                Canvas { context, size in
                    let c = CGPoint(x: pivotX, y: pivotY)

                    // İnce arka plan ızgarası
                    let gridColor = isDark ? Color.white.opacity(0.035) : Color.black.opacity(0.04)
                    let step: CGFloat = max(14, size.width / 10)
                    var gx: CGFloat = step
                    while gx < size.width {
                        var path = Path()
                        path.move(to: CGPoint(x: gx, y: 0))
                        path.addLine(to: CGPoint(x: gx, y: size.height))
                        context.stroke(path, with: .color(gridColor), lineWidth: 0.6)
                        gx += step
                    }
                    var gy: CGFloat = step
                    while gy < size.height {
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: gy))
                        path.addLine(to: CGPoint(x: size.width, y: gy))
                        context.stroke(path, with: .color(gridColor), lineWidth: 0.6)
                        gy += step
                    }

                    // Normal Bölge Yayı (-20 dB .. 0 dB)
                    let startRad = Angle(degrees: -90 - 44).radians
                    let zeroAngleDeg = -90 + needleAngleDegrees(for: 0)
                    let zeroRad = Angle(degrees: zeroAngleDeg).radians
                    let endRad = Angle(degrees: -90 + 44).radians

                    var safeArc = Path()
                    safeArc.addArc(center: c, radius: arcRadius, startAngle: .radians(startRad), endAngle: .radians(zeroRad), clockwise: false)
                    context.stroke(
                        safeArc,
                        with: .color(accentColor.opacity(isDark ? 0.78 : 0.88)),
                        style: StrokeStyle(lineWidth: isCompact ? 3.2 : 4.5, lineCap: .round)
                    )

                    // Kırmızı Pik Bölge Yayı (0 dB .. +3 dB)
                    var redArc = Path()
                    redArc.addArc(center: c, radius: arcRadius, startAngle: .radians(zeroRad), endAngle: .radians(endRad), clockwise: false)
                    context.stroke(
                        redArc,
                        with: .color(Color(hex: "#F55C73")),
                        style: StrokeStyle(lineWidth: isCompact ? 3.6 : 5.0, lineCap: .round)
                    )

                    // Alt İnce Bölme Çizgileri
                    for dbInt in stride(from: -20, through: 3, by: 1) {
                        let isMajor = [-20, -10, -5, -3, 0, 3].contains(dbInt)
                        let rad = Angle(degrees: -90 + needleAngleDegrees(for: Float(dbInt))).radians
                        let innerR = arcRadius - (isMajor ? (isCompact ? 4 : 6) : (isCompact ? 2 : 3))
                        let outerR = arcRadius + (isMajor ? (isCompact ? 7 : 10) : (isCompact ? 4 : 6))
                        var tick = Path()
                        tick.move(to: CGPoint(x: c.x + CGFloat(cos(rad)) * innerR, y: c.y + CGFloat(sin(rad)) * innerR))
                        tick.addLine(to: CGPoint(x: c.x + CGFloat(cos(rad)) * outerR, y: c.y + CGFloat(sin(rad)) * outerR))
                        let col: Color = dbInt > 0
                            ? Color(hex: "#F55C73")
                            : (isDark ? Color.white.opacity(isMajor ? 0.75 : 0.30) : Color.black.opacity(isMajor ? 0.68 : 0.25))
                        context.stroke(tick, with: .color(col), lineWidth: isMajor ? 1.4 : 0.8)
                    }
                }

                // Sayısal dB Etiketleri (-20, -10, -5, -3, 0, +3)
                ForEach(tickMarks, id: \.label) { mark in
                    let rad = Angle(degrees: -90 + needleAngleDegrees(for: mark.db)).radians
                    let labelR = arcRadius + (isCompact ? 15 : 21)
                    let lx = pivotX + CGFloat(cos(rad)) * labelR
                    let ly = pivotY + CGFloat(sin(rad)) * labelR
                    Text(mark.label)
                        .font(.system(size: isCompact ? 9 : 11.5, weight: .bold, design: .monospaced))
                        .foregroundColor(
                            mark.db > 0
                                ? Color(hex: "#F55C73")
                                : (isDark ? Color.white.opacity(0.75) : Color.black.opacity(0.68))
                        )
                        .position(x: lx, y: ly)
                }

                // Orta "dB" Etiketi
                Text("dB")
                    .font(.system(size: isCompact ? 10 : 12.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(isDark ? Color.white.opacity(0.55) : Color.black.opacity(0.52))
                    .position(x: w * 0.5, y: h * 0.64)

                // Canlı Analog İbre (Gerçek Stereo dB Verisine Kilitli)
                let needleLength = arcRadius + (isCompact ? 8 : 12)
                Capsule()
                    .fill(isHot ? Color(hex: "#F55C73") : accentColor)
                    .frame(width: isCompact ? 2.4 : 3.2, height: needleLength)
                    .shadow(color: (isHot ? Color(hex: "#F55C73") : accentColor).opacity(0.85), radius: 5)
                    .offset(y: -needleLength * 0.5)
                    .rotationEffect(.degrees(needleAngleDegrees(for: clampedDB)), anchor: .center)
                    .position(x: pivotX, y: pivotY)
                    .animation(.interpolatingSpring(stiffness: 260, damping: 22), value: clampedDB)

                // Alt Yarım Daire İbre Yuvası
                Circle()
                    .fill(isDark ? Color(red: 0.09, green: 0.11, blue: 0.15) : Color(red: 0.85, green: 0.87, blue: 0.91))
                    .frame(width: isCompact ? 26 : 36, height: isCompact ? 26 : 36)
                    .overlay(
                        Circle().stroke(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.12), lineWidth: 1)
                    )
                    .position(x: pivotX, y: h + (isCompact ? 3 : 5))

                // Sol Alt Kanal Harfi ("L" / "R") + Sağ Alt Canlı Sayısal dB
                VStack {
                    Spacer()
                    HStack {
                        Text(channelLabel)
                            .font(.system(size: isCompact ? 12 : 15, weight: .heavy, design: .monospaced))
                            .foregroundColor(isDark ? Color.white.opacity(0.75) : Color.black.opacity(0.72))
                        Spacer()
                        Text(String(format: "%+.1f", clampedDB))
                            .font(.system(size: isCompact ? 9 : 11, weight: .bold, design: .monospaced))
                            .foregroundColor(isHot ? Color(hex: "#F55C73") : accentColor.opacity(0.88))
                    }
                    .padding(.horizontal, isCompact ? 9 : 13)
                    .padding(.bottom, isCompact ? 6 : 9)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: isCompact ? 12 : 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: isCompact ? 12 : 16, style: .continuous)
                    .stroke(
                        isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.10),
                        lineWidth: 1
                    )
            )
        }
    }
}

// MARK: - 2. Reusable Component: Spinning Vinyl Artwork (Yavaş Dönen Plak + Kapak)
struct StudioSpinningVinylArtwork: View {
    let artwork: UIImage?
    let isPlaying: Bool
    let accentColor: Color
    let studioColor: Color
    let size: CGFloat

    @State private var rotationDegrees: Double = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isPlaying)) { timeline in
            let spinAngle = isPlaying
                ? (timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 12.0) / 12.0) * 360.0
                : rotationDegrees

            ZStack(alignment: .leading) {
                // Sağdan Hafifçe Taşan Dönen Vinil Plak
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 0.14, green: 0.15, blue: 0.18),
                                    Color(red: 0.04, green: 0.04, blue: 0.05),
                                    Color(red: 0.10, green: 0.11, blue: 0.13),
                                    Color.black
                                ],
                                center: .center,
                                startRadius: size * 0.12,
                                endRadius: size * 0.48
                            )
                        )
                        .frame(width: size * 0.90, height: size * 0.90)

                    // Plak Oluk Halkaları + Işık Yansıması
                    Circle()
                        .stroke(Color.white.opacity(0.10), lineWidth: 0.7)
                        .frame(width: size * 0.76, height: size * 0.76)
                    Circle()
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.7)
                        .frame(width: size * 0.60, height: size * 0.60)
                    Circle()
                        .trim(from: 0.05, to: 0.22)
                        .stroke(Color.white.opacity(0.24), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: size * 0.72, height: size * 0.72)

                    // Plak Orta Etiketi
                    Circle()
                        .fill(accentColor)
                        .frame(width: size * 0.30, height: size * 0.30)
                    Circle()
                        .fill(Color.black)
                        .frame(width: size * 0.08, height: size * 0.08)
                }
                .rotationEffect(.degrees(spinAngle))
                .offset(x: size * 0.36)
                .shadow(color: Color.black.opacity(0.45), radius: 8, x: 2, y: 4)

                // Kare Kapak Kılıfı
                Group {
                    if let img = artwork {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ZStack {
                            LinearGradient(
                                colors: [Color(hex: "#38CCEB"), accentColor, studioColor],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            Circle()
                                .fill(Color.white.opacity(0.22))
                                .frame(width: size * 0.46, height: size * 0.46)
                                .blur(radius: 2)
                        }
                    }
                }
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.16, style: .continuous)
                        .stroke(Color.white.opacity(0.22), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.40), radius: 10, x: 0, y: 5)
            }
            .frame(width: size * 1.28, height: size, alignment: .leading)
            .onChange(of: isPlaying) { playing in
                if !playing {
                    rotationDegrees = spinAngle
                }
            }
        }
    }
}

// MARK: - 3. Reusable Component: Live Waveform Progress Scrubber
struct StudioLiveWaveformScrubber: View {
    let waveform: [Float]
    let currentTime: TimeInterval
    let duration: TimeInterval
    let isPlaying: Bool
    let accentColor: Color
    let isDark: Bool
    let height: CGFloat
    let onSeek: (TimeInterval) -> Void

    private var samples: [Float] {
        if waveform.count >= 24 {
            let target = 56
            let step = max(1, waveform.count / target)
            var out: [Float] = []
            var idx = 0
            while idx < waveform.count && out.count < target {
                out.append(max(0.12, min(1.0, waveform[idx])))
                idx += step
            }
            return out
        }
        // Dalga formu henüz yüklenmediyse dengeli stüdyo önizleme profili
        return (0..<56).map { i in
            let x = Double(i) / 56.0
            let env = sin(x * .pi)
            let v = 0.25 + 0.55 * abs(sin(Double(i) * 0.58)) * (0.45 + 0.55 * env)
            return Float(min(1.0, max(0.14, v)))
        }
    }

    var body: some View {
        let progress = duration > 0 ? min(1.0, max(0.0, currentTime / duration)) : 0.0
        let remaining = max(0, duration - currentTime)

        VStack(spacing: 6) {
            GeometryReader { geo in
                let bars = samples
                let totalW = geo.size.width
                let playX = totalW * CGFloat(progress)

                ZStack(alignment: .leading) {
                    HStack(alignment: .center, spacing: 2.2) {
                        ForEach(Array(bars.enumerated()), id: \.offset) { idx, amp in
                            let barProgress = Double(idx) / Double(max(1, bars.count - 1))
                            let isPlayed = barProgress <= progress
                            let nearPlayhead = abs(barProgress - progress) < 0.06
                            let dynamicBoost: CGFloat = (isPlaying && nearPlayhead) ? 1.15 : 1.0
                            let barH = max(4, height * CGFloat(amp) * dynamicBoost)

                            Capsule()
                                .fill(
                                    isPlayed
                                        ? (nearPlayhead ? accentColor : (isDark ? Color.white.opacity(0.72) : Color.black.opacity(0.68)))
                                        : (isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.16))
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: min(height, barH))
                        }
                    }

                    // Parlayan Çalma İmleci (Playhead)
                    ZStack {
                        Capsule()
                            .fill(accentColor)
                            .frame(width: 2.5, height: height + 4)
                        Circle()
                            .fill(accentColor)
                            .frame(width: 11, height: 11)
                            .shadow(color: accentColor.opacity(0.85), radius: 6)
                    }
                    .position(x: max(6, min(totalW - 6, playX)), y: height * 0.5)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard duration > 0 else { return }
                            let frac = max(0, min(1, value.location.x / max(1, totalW)))
                            onSeek(Double(frac) * duration)
                        }
                )
            }
            .frame(height: height)

            HStack {
                Text(AudioEngine.formatTime(currentTime))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(isDark ? Color.white.opacity(0.68) : Color.black.opacity(0.62))
                Spacer()
                Text("-\(AudioEngine.formatTime(remaining))")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(isDark ? Color.white.opacity(0.68) : Color.black.opacity(0.62))
            }
        }
    }
}

// MARK: - 4. Core Hi-Fi Console Card (Birebir Kırpılan Referans Tasarım — Dikey & Yatay Uyumlu)
struct StudioLoungeConsoleCard: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore

    let isFullScreen: Bool
    let isLandscape: Bool
    var onToggleFullScreen: (() -> Void)? = nil

    private var trackTitle: String {
        audioEngine.currentSong?.title ?? "Parça Seçilmedi"
    }

    private var trackMetaLine: String {
        let artist = audioEngine.currentSong?.artist ?? "ProStüdyo"
        let bpmText = "\(audioEngine.metronomeBPM) BPM"
        let fmt = audioEngine.formatBadge.isEmpty ? "24-bit" : audioEngine.formatBadge
        return "\(artist) · \(bpmText) · \(fmt)"
    }

    var body: some View {
        let isDark = design.config.preset.isDark
        let artSize: CGFloat = isFullScreen ? (isLandscape ? 88 : 96) : 74
        let vuHeight: CGFloat = isFullScreen ? (isLandscape ? 148 : 164) : 112
        let waveHeight: CGFloat = isFullScreen ? 36 : 26

        VStack(spacing: isFullScreen ? (isLandscape ? 14 : 20) : 14) {
            // Üst Satır: Dönen Plaklı Kapak + Parça Başlığı + Hi-Res / STUDIO Rozetleri + Tam Ekran Tuşu
            HStack(alignment: .center, spacing: isFullScreen ? 18 : 14) {
                StudioSpinningVinylArtwork(
                    artwork: audioEngine.currentArtwork,
                    isPlaying: audioEngine.isPlaying,
                    accentColor: design.accent,
                    studioColor: design.studio,
                    size: artSize
                )

                VStack(alignment: .leading, spacing: 5) {
                    Text(trackTitle.uppercased(with: Locale(identifier: "tr_TR")))
                        .font(design.font(isFullScreen ? (isLandscape ? 24 : 22) : 17, weight: .black))
                        .foregroundColor(design.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)

                    Text(trackMetaLine)
                        .font(design.font(isFullScreen ? 14 : 12, weight: .medium))
                        .foregroundColor(design.textSecondary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text("Hi-Res")
                            .font(.system(size: isFullScreen ? 11 : 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(design.studio)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(design.studio.opacity(0.16), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(design.studio.opacity(0.55), lineWidth: 1))

                        Text("STUDIO")
                            .font(.system(size: isFullScreen ? 11 : 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(design.cyan)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(design.cyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(design.cyan.opacity(0.55), lineWidth: 1))
                    }
                    .padding(.top, 2)
                }

                Spacer(minLength: 4)

                if let toggle = onToggleFullScreen {
                    Button(action: toggle) {
                        Image(systemName: isFullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(design.cyan)
                            .frame(width: 34, height: 34)
                            .background(design.cyan.opacity(0.14), in: Circle())
                            .overlay(Circle().stroke(design.cyan.opacity(0.45), lineWidth: 1))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                    .accessibilityLabel(isFullScreen ? "Tam ekrandan çık" : "Tam ekran koruyucuya geç")
                }
            }

            Divider()
                .background(design.border)

            // Orta Satır: Gerçek Zamanlı Stereo Sol (L) & Sağ (R) Analog VU dB Göstergeleri
            HStack(spacing: isFullScreen ? 14 : 10) {
                StudioAnalogVUMeterDial(
                    channelLabel: "L",
                    dbValue: audioEngine.isPlaying ? audioEngine.vuLeftDB : -20.0,
                    accentColor: design.studio,
                    isDark: isDark,
                    isCompact: !isFullScreen
                )
                .frame(height: vuHeight)

                StudioAnalogVUMeterDial(
                    channelLabel: "R",
                    dbValue: audioEngine.isPlaying ? audioEngine.vuRightDB : -20.0,
                    accentColor: design.cyan,
                    isDark: isDark,
                    isCompact: !isFullScreen
                )
                .frame(height: vuHeight)
            }

            // Alt Satır: Canlı Dalga Formu İlerleme Çubuğu + Süreler
            StudioLiveWaveformScrubber(
                waveform: audioEngine.currentWaveform,
                currentTime: audioEngine.currentTime,
                duration: audioEngine.duration,
                isPlaying: audioEngine.isPlaying,
                accentColor: design.accent,
                isDark: isDark,
                height: waveHeight,
                onSeek: { sec in audioEngine.seek(to: sec) }
            )
        }
        .padding(isFullScreen ? (isLandscape ? 20 : 22) : 16)
        .background(
            RoundedRectangle(cornerRadius: isFullScreen ? 26 : 22, style: .continuous)
                .fill(design.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: isFullScreen ? 26 : 22, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [design.cyan.opacity(0.68), design.cyan.opacity(0.22), design.studio.opacity(0.38)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: isFullScreen ? 1.6 : 1.25
                )
        )
        .shadow(color: design.cyan.opacity(isDark ? 0.20 : 0.12), radius: isFullScreen ? 26 : 16, y: 6)
    }
}

// MARK: - 5. Full Lounge Mode View (Kenara Çekilip Dinleme Ekranı + Tek Tık Tam Ekran Koruyucu)
struct StudioLoungeView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    var onOpenStudioMod: (() -> Void)? = nil

    @State private var isFullScreenScreensaver: Bool = false
    @State private var keepScreenAwake: Bool = true
    @State private var nightDimMode: Bool = false
    @State private var showScreensaverHUD: Bool = false
    @State private var showQueueSheet: Bool = false
    @State private var showPlaylistsSheet: Bool = false
    @State private var showDSPSheet: Bool = false
    @State private var toastMessage: String? = nil
    @State private var oledDriftOffset: CGSize = .zero

    private let clockTimer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()
    @State private var nowDate: Date = Date()

    private var activeLyricPair: (current: String, next: String?) {
        let lines = audioEngine.lyrics
        guard !lines.isEmpty else { return ("", nil) }
        let t = audioEngine.currentTime
        var activeIdx = 0
        for (i, line) in lines.enumerated() {
            if line.time <= t + 0.15 {
                activeIdx = i
            } else {
                break
            }
        }
        let cur = lines[activeIdx].text
        let nxt = activeIdx + 1 < lines.count ? lines[activeIdx + 1].text : nil
        return (cur, nxt)
    }

    private var clockString: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: nowDate)
    }

    private var sleepChipTitle: String {
        if let rem = audioEngine.sleepTimerRemaining, rem > 0 {
            let mins = max(1, Int(ceil(rem / 60.0)))
            return "Uyku \(mins)dk"
        }
        return "Uyku"
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                design.bg.ignoresSafeArea()

                // Hafif Ortam Işığı Halesi
                RadialGradient(
                    colors: [
                        Color(hex: audioEngine.ambientColorHex).opacity(design.config.preset.isDark ? 0.20 : 0.10),
                        design.cyan.opacity(design.config.preset.isDark ? 0.08 : 0.04),
                        Color.clear
                    ],
                    center: .top,
                    startRadius: 20,
                    endRadius: max(geo.size.width, geo.size.height) * 0.72
                )
                .ignoresSafeArea()

                if isFullScreenScreensaver {
                    fullScreenAccessoryStage(isLandscape: isLandscape, size: geo.size)
                } else {
                    standardLoungeStage(isLandscape: isLandscape)
                }

                // Gece Parlaklık Kısma Filtresi (OLED Dostu)
                if nightDimMode {
                    Color.black.opacity(0.46)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                // Kısa Bilgilendirme Mesajı
                if let msg = toastMessage {
                    VStack {
                        Spacer()
                        Text(msg)
                            .font(design.font(12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(Color.black.opacity(0.84)))
                            .padding(.bottom, 86)
                    }
                    .transition(.opacity)
                }
            }
        }
        .preferredColorScheme(design.preferredColorScheme)
        .onAppear {
            audioEngine.setSpectrumMonitoringActive(true)
            UIApplication.shared.isIdleTimerDisabled = keepScreenAwake
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            audioEngine.setSpectrumMonitoringActive(false)
        }
        .onChange(of: keepScreenAwake) { awake in
            UIApplication.shared.isIdleTimerDisabled = awake
        }
        .onReceive(clockTimer) { date in
            nowDate = date
            // OLED Yanma Koruması: Tam ekranda 45 saniyede bir 2-3 pt görünmez kaydırma
            if isFullScreenScreensaver {
                let dx = CGFloat.random(in: -3.0...3.0)
                let dy = CGFloat.random(in: -3.0...3.0)
                withAnimation(.easeInOut(duration: 2.0)) {
                    oledDriftOffset = CGSize(width: dx, height: dy)
                }
            } else {
                oledDriftOffset = .zero
            }
        }
        .sheet(isPresented: $showQueueSheet) {
            PlaybackQueueSheet()
                .preferredColorScheme(design.preferredColorScheme)
        }
        .sheet(isPresented: $showPlaylistsSheet) {
            NowPlayingPlaylistsSheet()
                .preferredColorScheme(design.preferredColorScheme)
        }
        .sheet(isPresented: $showDSPSheet) {
            AudiophileDSPSheet()
                .preferredColorScheme(design.preferredColorScheme)
        }
    }

    // MARK: - Standart Lounge Ekranı (Dikey & Yatay Uyumlu)
    private func standardLoungeStage(isLandscape: Bool) -> some View {
        VStack(spacing: 12) {
            // Üst Bar: Saat · LOUNGE MODU · Gece Kısma · Tam Ekran · Kapat
            HStack(spacing: 10) {
                Text(clockString)
                    .font(.system(size: 20, weight: .heavy, design: .monospaced))
                    .foregroundColor(design.textPrimary)

                Spacer()

                HStack(spacing: 6) {
                    Circle()
                        .fill(design.studio)
                        .frame(width: 7, height: 7)
                    Text("LOUNGE MODU")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundColor(design.studio)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(design.studio.opacity(0.14), in: Capsule())
                .overlay(Capsule().stroke(design.studio.opacity(0.40), lineWidth: 1))

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { nightDimMode.toggle() }
                } label: {
                    Image(systemName: nightDimMode ? "moon.fill" : "sun.min.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(nightDimMode ? design.studio : design.textPrimary)
                        .frame(width: 34, height: 34)
                        .background(design.surface, in: Circle())
                        .overlay(Circle().stroke(design.border, lineWidth: 1))
                }
                .buttonStyle(TactilePlainButtonStyle())

                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(design.textPrimary)
                        .frame(width: 34, height: 34)
                        .background(design.surface, in: Circle())
                        .overlay(Circle().stroke(design.border, lineWidth: 1))
                }
                .buttonStyle(TactilePlainButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    // Ana Hi-Fi VU Konsol Kartı (Sağ üstte 1-tık Tam Ekran Ekran Koruyucu tuşu)
                    StudioLoungeConsoleCard(
                        isFullScreen: false,
                        isLandscape: isLandscape,
                        onToggleFullScreen: {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                                isFullScreenScreensaver = true
                                showScreensaverHUD = false
                            }
                        }
                    )

                    // 2 Satırlık Canlı Söz Penceresi
                    let pair = activeLyricPair
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Image(systemName: "waveform")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(design.cyan)
                            Text("ŞARKI SÖZLERİ")
                                .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                                .foregroundColor(design.textSecondary)
                            Spacer()
                            if pair.current.isEmpty {
                                Text("Söz eklenmemiş")
                                    .font(design.font(10))
                                    .foregroundColor(design.textSecondary)
                            }
                        }
                        if !pair.current.isEmpty {
                            Text(pair.current)
                                .font(design.font(14.5, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .lineLimit(2)
                            if let nxt = pair.next, !nxt.isEmpty {
                                Text(nxt)
                                    .font(design.font(12.5, weight: .medium))
                                    .foregroundColor(design.textSecondary)
                                    .lineLimit(1)
                            }
                        } else {
                            Text("StüdyoMod'da söz eklediğinde burada şarkıyla senkronlu akar.")
                                .font(design.font(12))
                                .foregroundColor(design.textSecondary)
                        }
                    }
                    .padding(13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(design.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))

                    // "SIRADA" — Sıradaki 2 Parça Önizlemesi
                    upNextPreviewCard

                    // 4 Tek Dokunuşluk Rahatlık Çipi
                    HStack(spacing: 7) {
                        loungeChip(
                            title: sleepChipTitle,
                            icon: "moon.zzz.fill",
                            active: audioEngine.sleepTimerRemaining != nil,
                            tint: design.studio
                        ) {
                            cycleSleepTimer()
                        }

                        loungeChip(
                            title: "Ekran Açık",
                            icon: "sun.max.fill",
                            active: keepScreenAwake,
                            tint: design.studio
                        ) {
                            keepScreenAwake.toggle()
                            showToast(keepScreenAwake ? "Ekran kilitlenmeyecek" : "Otomatik kilit açık")
                        }

                        loungeChip(
                            title: "İğne Bırak",
                            icon: "mappin.and.ellipse",
                            active: false,
                            tint: design.accent
                        ) {
                            let sec = audioEngine.currentTime
                            _ = studioManager.addWaveformPin(for: audioEngine.currentSong, at: sec, alsoInsertInLyrics: true)
                            showToast("İğne bırakıldı: \(AudioEngine.formatTime(sec))")
                        }

                        loungeChip(
                            title: "Saf Ses",
                            icon: "waveform.badge.checkmark",
                            active: !audioEngine.eqEnabled && !audioEngine.crossfeedEnabled && !audioEngine.alcEnabled,
                            tint: design.cyan
                        ) {
                            audioEngine.resetToPureStudioAudio()
                            showToast("Saf Stüdyo Sesi aktif (DSP kapatıldı)")
                        }
                    }

                    // Büyük Rahat Oynatma Kontrolleri
                    HStack(spacing: 24) {
                        Button { audioEngine.previousTrack() } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .frame(width: 48, height: 48)
                                .background(design.surface, in: Circle())
                                .overlay(Circle().stroke(design.border, lineWidth: 1))
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button { audioEngine.togglePlayPause() } label: {
                            Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 64, height: 64)
                                .background(design.accent, in: Circle())
                                .shadow(color: design.accent.opacity(0.45), radius: 14, y: 5)
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button { audioEngine.nextTrack() } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .frame(width: 48, height: 48)
                                .background(design.surface, in: Circle())
                                .overlay(Circle().stroke(design.border, lineWidth: 1))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                    .padding(.vertical, 4)
                }
                .padding(.horizontal, 16)
            }

            // Alt 4'lü Hızlı Sekme Şeridi (Her Sekmeye Tek Dokunuş)
            HStack(spacing: 4) {
                dockNavButton(
                    title: "Kuyruk",
                    icon: "list.bullet",
                    badge: audioEngine.upNextQueue.count,
                    tint: design.cyan
                ) { showQueueSheet = true }

                dockNavButton(
                    title: "Listeler",
                    icon: "music.note.list",
                    badge: 0,
                    tint: design.accent
                ) { showPlaylistsSheet = true }

                dockNavButton(
                    title: "Stüdyo",
                    icon: "slider.vertical.3",
                    badge: 0,
                    tint: design.studio
                ) {
                    dismiss()
                    onOpenStudioMod?()
                }

                dockNavButton(
                    title: "DSP",
                    icon: "waveform.path.ecg",
                    badge: 0,
                    tint: design.cyan
                ) { showDSPSheet = true }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(design.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(design.border, lineWidth: 1))
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    // MARK: - Tek Tıkla Tam Ekran Aksesuar / Ekran Koruyucu Modu (Dikey + Yatay)
    private func fullScreenAccessoryStage(isLandscape: Bool, size: CGSize) -> some View {
        ZStack {
            VStack(spacing: 0) {
                Spacer(minLength: isLandscape ? 8 : 16)
                StudioLoungeConsoleCard(
                    isFullScreen: true,
                    isLandscape: isLandscape,
                    onToggleFullScreen: {
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                            isFullScreenScreensaver = false
                        }
                    }
                )
                .frame(maxWidth: isLandscape ? min(size.width - 36, 780) : size.width - 24)
                .offset(oledDriftOffset)
                Spacer(minLength: isLandscape ? 8 : 16)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.22)) {
                    showScreensaverHUD.toggle()
                }
            }

            // Dokununca Açılan Minimal Kontrol Katmanı
            if showScreensaverHUD {
                VStack {
                    HStack {
                        Text(clockString)
                            .font(.system(size: 16, weight: .heavy, design: .monospaced))
                            .foregroundColor(design.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(design.surface.opacity(0.92), in: Capsule())

                        Spacer()

                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { nightDimMode.toggle() }
                        } label: {
                            Label(nightDimMode ? "Normal" : "Gece", systemImage: nightDimMode ? "sun.max.fill" : "moon.fill")
                                .font(design.font(11.5, weight: .bold))
                                .foregroundColor(design.studio)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(design.surface.opacity(0.92), in: Capsule())
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                isFullScreenScreensaver = false
                            }
                        } label: {
                            Label("Lounge'a Dön", systemImage: "arrow.down.right.and.arrow.up.left")
                                .font(design.font(11.5, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(design.surface.opacity(0.92), in: Capsule())
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)

                    Spacer()

                    HStack(spacing: 22) {
                        Button { audioEngine.previousTrack() } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .frame(width: 44, height: 44)
                                .background(design.surface.opacity(0.92), in: Circle())
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button { audioEngine.togglePlayPause() } label: {
                            Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 54, height: 54)
                                .background(design.accent, in: Circle())
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        Button { audioEngine.nextTrack() } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .frame(width: 44, height: 44)
                                .background(design.surface.opacity(0.92), in: Circle())
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                    .padding(.bottom, 16)
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: - Subviews & Helpers
    private var upNextPreviewCard: some View {
        let previewSongs = Array(audioEngine.upNextQueue.prefix(2))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("SIRADA")
                    .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(design.textSecondary)
                Spacer()
                Button { showQueueSheet = true } label: {
                    Text(audioEngine.upNextQueue.isEmpty ? "Kuyruk Ekle" : "Tümünü Gör (\(audioEngine.upNextQueue.count))")
                        .font(design.font(10.5, weight: .bold))
                        .foregroundColor(design.cyan)
                }
                .buttonStyle(TactilePlainButtonStyle())
            }

            if previewSongs.isEmpty {
                Text("Kuyrukta bekleyen parça yok — aşağıdan Kuyruk veya Listeler'e dokunup ekleyebilirsin.")
                    .font(design.font(11.5))
                    .foregroundColor(design.textSecondary)
            } else {
                HStack(spacing: 10) {
                    ForEach(previewSongs) { song in
                        Button {
                            audioEngine.playSong(song)
                        } label: {
                            HStack(spacing: 8) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(design.elevated)
                                        .frame(width: 34, height: 34)
                                    Image(systemName: "music.note")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(design.cyan)
                                }
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(song.title)
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(design.textPrimary)
                                        .lineLimit(1)
                                    Text("\(song.artist) · \(AudioEngine.formatTime(song.duration))")
                                        .font(design.font(10))
                                        .foregroundColor(design.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 2)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity)
                            .background(design.elevated.opacity(0.65), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                }
            }
        }
        .padding(12)
        .background(design.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))
    }

    private func loungeChip(title: String, icon: String, active: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(active ? tint : design.textSecondary)
                Text(title)
                    .font(design.font(10.5, weight: .bold))
                    .foregroundColor(active ? design.textPrimary : design.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .padding(.horizontal, 6)
            .background(
                Capsule()
                    .fill(active ? tint.opacity(0.16) : design.surface)
            )
            .overlay(
                Capsule()
                    .stroke(active ? tint.opacity(0.55) : design.border, lineWidth: 1)
            )
        }
        .buttonStyle(TactilePlainButtonStyle())
    }

    private func dockNavButton(title: String, icon: String, badge: Int, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(tint)
                        .frame(width: 28, height: 22)
                    if badge > 0 {
                        Text("\(min(badge, 99))")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(design.accent, in: Capsule())
                            .offset(x: 6, y: -4)
                    }
                }
                Text(title)
                    .font(design.font(10.5, weight: .semibold))
                    .foregroundColor(design.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(TactilePlainButtonStyle())
    }

    private func cycleSleepTimer() {
        let cur = audioEngine.sleepTimerRemaining ?? 0
        if cur <= 0 {
            audioEngine.startSleepTimer(minutes: 15)
            showToast("Uyku zamanlayıcısı: 15 dk")
        } else if cur <= 16 * 60 {
            audioEngine.startSleepTimer(minutes: 30)
            showToast("Uyku zamanlayıcısı: 30 dk")
        } else if cur <= 31 * 60 {
            audioEngine.startSleepTimer(minutes: 60)
            showToast("Uyku zamanlayıcısı: 60 dk")
        } else {
            audioEngine.cancelSleepTimer()
            showToast("Uyku zamanlayıcısı kapatıldı")
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.easeInOut(duration: 0.18)) { toastMessage = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.1) {
            withAnimation(.easeInOut(duration: 0.25)) {
                if toastMessage == text { toastMessage = nil }
            }
        }
    }
}
