import Foundation
import AVFoundation
import UIKit
import SwiftUI

// MARK: - 4. 9:16 LRC Reels / TikTok / Shorts Video Exporter (AVAssetWriter + Audio Mux)

final class ReelsVideoExporter {
    static let shared = ReelsVideoExporter()

    func exportReelsVideo(
        audioURL: URL,
        isExternalInPlace: Bool,
        songTitle: String,
        artist: String,
        artwork: UIImage?,
        lrcText: String,
        startTime: TimeInterval,
        clipDuration: TimeInterval,
        onProgress: @escaping (Double) -> Void,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            let accessed = isExternalInPlace ? audioURL.startAccessingSecurityScopedResource() : false
            defer { if accessed { audioURL.stopAccessingSecurityScopedResource() } }

            let width = 720
            let height = 1280
            let fps: Int32 = 24
            let safeDur = max(5.0, min(60.0, clipDuration))
            let totalFrames = Int(safeDur * Double(fps))

            // Parse LRC lines
            let parsedLines = self.parseLRCForVideo(lrcText)
            // Compute envelope peaks per frame for animated waveform
            let frameEnergies = self.computeFrameEnergies(url: audioURL, startTime: startTime, duration: safeDur, frameCount: totalFrames)

            let videoOnlyURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("prostudyo_reels_vid_\(UUID().uuidString.prefix(6)).mp4")
            let finalURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("ProStudyo_Reels_\(UUID().uuidString.prefix(6)).mp4")

            try? FileManager.default.removeItem(at: videoOnlyURL)
            try? FileManager.default.removeItem(at: finalURL)

            do {
                let writer = try AVAssetWriter(outputURL: videoOnlyURL, fileType: .mp4)
                let settings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: width,
                    AVVideoHeightKey: height,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: 3_200_000,
                        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
                    ]
                ]
                let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
                input.expectsMediaDataInRealTime = false

                let attrs: [String: Any] = [
                    kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32ARGB),
                    kCVPixelBufferWidthKey as String: width,
                    kCVPixelBufferHeightKey as String: height
                ]
                let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attrs)
                guard writer.canAdd(input) else {
                    throw NSError(domain: "ProStudyoReels", code: 500, userInfo: [NSLocalizedDescriptionKey: "Video kodlayıcı başlatılamadı."])
                }
                writer.add(input)
                writer.startWriting()
                writer.startSession(atSourceTime: .zero)

                let cover = artwork ?? AppIconArtworkLoader.appIconImage
                let size = CGSize(width: width, height: height)

                for frameIdx in 0..<totalFrames {
                    while !input.isReadyForMoreMediaData {
                        Thread.sleep(forTimeInterval: 0.005)
                    }
                    let tLocal = Double(frameIdx) / Double(fps)
                    let tSong = startTime + tLocal
                    let energy = frameIdx < frameEnergies.count ? frameEnergies[frameIdx] : 0.35

                    let activeLyric = self.lyricAt(time: tSong, lines: parsedLines)
                    if let pb = self.renderFramePixelBuffer(
                        pool: adaptor.pixelBufferPool,
                        size: size,
                        cover: cover,
                        title: songTitle,
                        artist: artist,
                        activeLyric: activeLyric.current,
                        nextLyric: activeLyric.next,
                        energy: energy,
                        progress: Double(frameIdx) / Double(max(1, totalFrames - 1)),
                        frameIndex: frameIdx
                    ) {
                        let pts = CMTime(value: CMTimeValue(frameIdx), timescale: fps)
                        adaptor.append(pb, withPresentationTime: pts)
                    }

                    if frameIdx % 12 == 0 {
                        let p = Double(frameIdx) / Double(max(1, totalFrames)) * 0.80
                        DispatchQueue.main.async { onProgress(p) }
                    }
                }

                input.markAsFinished()
                let finishSem = DispatchSemaphore(value: 0)
                writer.finishWriting { finishSem.signal() }
                finishSem.wait()

                if writer.status != .completed {
                    throw writer.error ?? NSError(domain: "ProStudyoReels", code: 501, userInfo: [NSLocalizedDescriptionKey: "Video yazma tamamlanamadı."])
                }

                // Mux audio segment onto rendered 9:16 video
                DispatchQueue.main.async { onProgress(0.88) }
                self.muxVideo(videoURL: videoOnlyURL, audioURL: audioURL, startTime: startTime, duration: safeDur, outputURL: finalURL) { muxRes in
                    try? FileManager.default.removeItem(at: videoOnlyURL)
                    DispatchQueue.main.async {
                        onProgress(1.0)
                        completion(muxRes)
                    }
                }
            } catch {
                try? FileManager.default.removeItem(at: videoOnlyURL)
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    private func muxVideo(
        videoURL: URL,
        audioURL: URL,
        startTime: TimeInterval,
        duration: TimeInterval,
        outputURL: URL,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        let comp = AVMutableComposition()
        let vAsset = AVURLAsset(url: videoURL)
        let aAsset = AVURLAsset(url: audioURL)

        let vDur = CMTime(seconds: duration, preferredTimescale: 600)
        let aStart = CMTime(seconds: max(0, startTime), preferredTimescale: 600)

        if let vTrack = vAsset.tracks(withMediaType: .video).first,
           let compV = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) {
            try? compV.insertTimeRange(CMTimeRange(start: .zero, duration: min(vAsset.duration, vDur)), of: vTrack, at: .zero)
        }

        if let aTrack = aAsset.tracks(withMediaType: .audio).first,
           let compA = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
            let avail = CMTimeSubtract(aAsset.duration, aStart)
            let useDur = CMTimeMinimum(avail, vDur)
            if CMTimeGetSeconds(useDur) > 0.2 {
                try? compA.insertTimeRange(CMTimeRange(start: aStart, duration: useDur), of: aTrack, at: .zero)
            }
        }

        guard let exporter = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
            completion(.failure(NSError(domain: "ProStudyoReels", code: 502, userInfo: [NSLocalizedDescriptionKey: "Ses birleştirme başlatılamadı."])))
            return
        }
        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        exporter.shouldOptimizeForNetworkUse = true
        exporter.exportAsynchronously {
            if exporter.status == .completed {
                completion(.success(outputURL))
            } else {
                completion(.failure(exporter.error ?? NSError(domain: "ProStudyoReels", code: 503, userInfo: [NSLocalizedDescriptionKey: "Video dışa aktarılamadı."])))
            }
        }
    }

    private func computeFrameEnergies(url: URL, startTime: TimeInterval, duration: TimeInterval, frameCount: Int) -> [Float] {
        guard frameCount > 0, let file = try? AVAudioFile(forReading: url) else {
            return Array(repeating: 0.35, count: max(1, frameCount))
        }
        let sr = file.processingFormat.sampleRate
        let startFrame = AVAudioFramePosition(max(0, startTime) * sr)
        guard startFrame < file.length else { return Array(repeating: 0.35, count: frameCount) }

        let totalSamples = min(file.length - startFrame, AVAudioFramePosition(sr * duration))
        let samplesPerFrame = max(256, Int(totalSamples) / frameCount)
        guard let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(samplesPerFrame)) else {
            return Array(repeating: 0.35, count: frameCount)
        }

        file.framePosition = startFrame
        var out: [Float] = []
        out.reserveCapacity(frameCount)

        for _ in 0..<frameCount {
            buf.frameLength = 0
            if (try? file.read(into: buf, frameCount: AVAudioFrameCount(samplesPerFrame))) != nil,
               buf.frameLength > 0,
               let ch0 = buf.floatChannelData?[0] {
                var sum: Float = 0
                let n = Int(buf.frameLength)
                for i in stride(from: 0, to: n, by: 4) {
                    sum += abs(ch0[i])
                }
                let avg = sum / Float(max(1, n / 4))
                out.append(min(1.0, max(0.08, avg * 3.2)))
            } else {
                out.append(0.25)
            }
        }
        return out
    }

    private func parseLRCForVideo(_ raw: String) -> [(TimeInterval, String)] {
        let pattern = #"^\[(\d{1,2}):(\d{2})(?:\.(\d{1,2}))?\]\s*(.*)$"#
        guard let rx = try? NSRegularExpression(pattern: pattern) else { return [] }
        var res: [(TimeInterval, String)] = []
        for line in raw.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let ns = trimmed as NSString
            if let m = rx.firstMatch(in: trimmed, range: NSRange(location: 0, length: ns.length)) {
                let mm = Double(ns.substring(with: m.range(at: 1))) ?? 0
                let ss = Double(ns.substring(with: m.range(at: 2))) ?? 0
                var cc = 0.0
                if m.range(at: 3).location != NSNotFound {
                    let s = ns.substring(with: m.range(at: 3))
                    cc = (Double(s) ?? 0) / (s.count == 1 ? 10.0 : 100.0)
                }
                let txt = ns.substring(with: m.range(at: 4))
                if !txt.isEmpty { res.append((mm * 60 + ss + cc, txt)) }
            }
        }
        return res.sorted { $0.0 < $1.0 }
    }

    private func lyricAt(time: TimeInterval, lines: [(TimeInterval, String)]) -> (current: String, next: String) {
        guard !lines.isEmpty else { return ("", "") }
        var idx = -1
        for (i, item) in lines.enumerated() {
            if item.0 <= time + 0.12 { idx = i } else { break }
        }
        if idx < 0 { return ("", lines.first?.1 ?? "") }
        let cur = lines[idx].1
        let nxt = (idx + 1 < lines.count) ? lines[idx + 1].1 : ""
        return (cur, nxt)
    }

    private func renderFramePixelBuffer(
        pool: CVPixelBufferPool?,
        size: CGSize,
        cover: UIImage?,
        title: String,
        artist: String,
        activeLyric: String,
        nextLyric: String,
        energy: Float,
        progress: Double,
        frameIndex: Int
    ) -> CVPixelBuffer? {
        var pbOpt: CVPixelBuffer?
        if let pool = pool {
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pbOpt)
        }
        guard let pb = pbOpt else { return nil }

        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(pb),
            width: Int(size.width),
            height: Int(size.height),
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ) else { return nil }

        UIGraphicsPushContext(ctx)
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: 1, y: -1)

        // Background Gradient
        let bgColors = [UIColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 1).cgColor,
                        UIColor(red: 0.09, green: 0.05, blue: 0.18, alpha: 1).cgColor,
                        UIColor(red: 0.02, green: 0.03, blue: 0.06, alpha: 1).cgColor] as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0, 0.5, 1]) {
            ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
        }

        // Cover Artwork
        let artSide: CGFloat = 420
        let artRect = CGRect(x: (size.width - artSide) / 2, y: 150, width: artSide, height: artSide)
        let artPath = UIBezierPath(roundedRect: artRect, cornerRadius: 34)
        ctx.saveGState()
        artPath.addClip()
        if let img = cover {
            img.draw(in: artRect)
        } else {
            UIColor.darkGray.setFill()
            ctx.fill(artRect)
        }
        ctx.restoreGState()
        UIColor(white: 1, alpha: 0.22).setStroke()
        artPath.lineWidth = 3
        artPath.stroke()

        // Title & Artist
        let centerPara = NSMutableParagraphStyle()
        centerPara.alignment = .center
        centerPara.lineBreakMode = .byTruncatingTail

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 38, weight: .heavy),
            .foregroundColor: UIColor.white,
            .paragraphStyle: centerPara
        ]
        (title as NSString).draw(in: CGRect(x: 40, y: 605, width: size.width - 80, height: 50), withAttributes: titleAttrs)

        let artistAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 24, weight: .semibold),
            .foregroundColor: UIColor(white: 0.75, alpha: 1),
            .paragraphStyle: centerPara
        ]
        (artist as NSString).draw(in: CGRect(x: 40, y: 658, width: size.width - 80, height: 36), withAttributes: artistAttrs)

        // Animated Cyan Waveform Bars
        let barCount = 34
        let totalW: CGFloat = 560
        let barW: CGFloat = 9
        let spacing = (totalW - CGFloat(barCount) * barW) / CGFloat(barCount - 1)
        let startX = (size.width - totalW) / 2
        let centerY: CGFloat = 760

        for b in 0..<barCount {
            let phase = sin(Double(b) * 0.55 + Double(frameIndex) * 0.28)
            let amp = CGFloat(energy) * CGFloat(0.45 + 0.55 * abs(phase))
            let barH = max(12, amp * 105)
            let rect = CGRect(x: startX + CGFloat(b) * (barW + spacing), y: centerY - barH / 2, width: barW, height: barH)
            let barPath = UIBezierPath(roundedRect: rect, cornerRadius: barW / 2)
            UIColor(red: 0.0, green: 0.85, blue: 1.0, alpha: 0.92).setFill()
            barPath.fill()
        }

        // Synchronized LRC Lyrics
        let lyricPara = NSMutableParagraphStyle()
        lyricPara.alignment = .center
        lyricPara.lineBreakMode = .byWordWrapping

        if !activeLyric.isEmpty {
            let activeAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 34, weight: .bold),
                .foregroundColor: UIColor(red: 0.0, green: 0.90, blue: 1.0, alpha: 1),
                .paragraphStyle: lyricPara
            ]
            (activeLyric as NSString).draw(in: CGRect(x: 48, y: 855, width: size.width - 96, height: 140), withAttributes: activeAttrs)
        }
        if !nextLyric.isEmpty {
            let nextAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 24, weight: .medium),
                .foregroundColor: UIColor(white: 0.72, alpha: 0.75),
                .paragraphStyle: lyricPara
            ]
            (nextLyric as NSString).draw(in: CGRect(x: 56, y: 1005, width: size.width - 112, height: 90), withAttributes: nextAttrs)
        }

        // Progress Bar + ProStüdyo Watermark
        let progRect = CGRect(x: 80, y: 1150, width: size.width - 160, height: 6)
        UIColor(white: 1, alpha: 0.16).setFill()
        UIBezierPath(roundedRect: progRect, cornerRadius: 3).fill()
        let fillRect = CGRect(x: 80, y: 1150, width: (size.width - 160) * CGFloat(progress), height: 6)
        UIColor(red: 0.0, green: 0.85, blue: 1.0, alpha: 1).setFill()
        UIBezierPath(roundedRect: fillRect, cornerRadius: 3).fill()

        let wmAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 20, weight: .bold),
            .foregroundColor: UIColor(white: 1, alpha: 0.55),
            .paragraphStyle: centerPara
        ]
        ("ProStüdyo v4.1 · StüdyoMod" as NSString).draw(in: CGRect(x: 40, y: 1188, width: size.width - 80, height: 34), withAttributes: wmAttrs)

        UIGraphicsPopContext()
        return pb
    }
}

// MARK: - 5. 1080x1350 Prompt + Şarkı Paylaşım Kartı Üretici

final class PromptCardRenderer {
    static func renderCardImage(
        songTitle: String,
        artist: String,
        bpm: Int,
        key: String,
        lufsText: String,
        stylePrompt: String,
        excludePrompt: String,
        artwork: UIImage?
    ) -> UIImage {
        let size = CGSize(width: 1080, height: 1350)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let cs = CGColorSpaceCreateDeviceRGB()
            let colors = [UIColor(red: 0.05, green: 0.07, blue: 0.13, alpha: 1).cgColor,
                          UIColor(red: 0.11, green: 0.06, blue: 0.22, alpha: 1).cgColor,
                          UIColor(red: 0.03, green: 0.04, blue: 0.08, alpha: 1).cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 0.5, 1]) {
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }

            // Header Card
            let artRect = CGRect(x: 72, y: 76, width: 220, height: 220)
            let artPath = UIBezierPath(roundedRect: artRect, cornerRadius: 30)
            cg.saveGState()
            artPath.addClip()
            if let img = artwork ?? AppIconArtworkLoader.appIconImage {
                img.draw(in: artRect)
            } else {
                UIColor.systemIndigo.setFill()
                cg.fill(artRect)
            }
            cg.restoreGState()

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 44, weight: .heavy),
                .foregroundColor: UIColor.white
            ]
            (songTitle as NSString).draw(in: CGRect(x: 325, y: 92, width: 680, height: 60), withAttributes: titleAttrs)

            let artistAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 28, weight: .semibold),
                .foregroundColor: UIColor(white: 0.78, alpha: 1)
            ]
            (artist as NSString).draw(in: CGRect(x: 325, y: 158, width: 680, height: 42), withAttributes: artistAttrs)

            // Tech Pills
            let pills = ["\(bpm) BPM", key.isEmpty ? "A minör" : key, lufsText]
            var px: CGFloat = 325
            for p in pills {
                let pRect = CGRect(x: px, y: 226, width: 200, height: 54)
                UIColor(red: 0, green: 0.84, blue: 1, alpha: 0.20).setFill()
                UIBezierPath(roundedRect: pRect, cornerRadius: 27).fill()
                let para = NSMutableParagraphStyle(); para.alignment = .center
                (p as NSString).draw(in: CGRect(x: px, y: 238, width: 200, height: 34), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 22, weight: .bold),
                    .foregroundColor: UIColor(red: 0.35, green: 0.94, blue: 1, alpha: 1),
                    .paragraphStyle: para
                ])
                px += 216
            }

            // Style Prompt Box
            let styleBox = CGRect(x: 72, y: 350, width: size.width - 144, height: 470)
            UIColor(white: 1, alpha: 0.07).setFill()
            UIBezierPath(roundedRect: styleBox, cornerRadius: 28).fill()
            ("STYLE PROMPT" as NSString).draw(in: CGRect(x: 108, y: 382, width: 500, height: 36), withAttributes: [
                .font: UIFont.systemFont(ofSize: 22, weight: .heavy),
                .foregroundColor: UIColor(red: 0, green: 0.85, blue: 1, alpha: 1)
            ])
            (stylePrompt as NSString).draw(in: CGRect(x: 108, y: 432, width: size.width - 216, height: 360), withAttributes: [
                .font: UIFont.systemFont(ofSize: 28, weight: .medium),
                .foregroundColor: UIColor.white
            ])

            // Exclude Prompt Box
            let exBox = CGRect(x: 72, y: 856, width: size.width - 144, height: 320)
            UIColor(white: 1, alpha: 0.06).setFill()
            UIBezierPath(roundedRect: exBox, cornerRadius: 28).fill()
            ("EXCLUDE STYLES" as NSString).draw(in: CGRect(x: 108, y: 888, width: 500, height: 36), withAttributes: [
                .font: UIFont.systemFont(ofSize: 22, weight: .heavy),
                .foregroundColor: UIColor.systemOrange
            ])
            (excludePrompt as NSString).draw(in: CGRect(x: 108, y: 938, width: size.width - 216, height: 215), withAttributes: [
                .font: UIFont.systemFont(ofSize: 25, weight: .medium),
                .foregroundColor: UIColor(white: 0.86, alpha: 1)
            ])

            // Footer
            let footPara = NSMutableParagraphStyle(); footPara.alignment = .center
            ("ProStüdyo v4.1 · AI Prodüksiyon Kartı" as NSString).draw(in: CGRect(x: 72, y: 1245, width: size.width - 144, height: 42), withAttributes: [
                .font: UIFont.systemFont(ofSize: 24, weight: .bold),
                .foregroundColor: UIColor(white: 1, alpha: 0.65),
                .paragraphStyle: footPara
            ])
        }
    }
}

// MARK: - Reels Export SwiftUI Sheet

struct ReelsExportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var audioEngine: AudioEngine
    let lyricsText: String

    @State private var clipDuration: Double = 20
    @State private var startTime: Double = 0
    @State private var isExporting: Bool = false
    @State private var progress: Double = 0
    @State private var errorMsg: String? = nil
    @State private var shareURL: ExportURLItem? = nil

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("9:16 Dikey LRC Video (Reels / TikTok / Shorts)")
                    .font(.headline)
                    .foregroundColor(.white)

                if let song = audioEngine.currentSong {
                    Text("Parça: \(song.title)")
                        .font(.subheadline)
                        .foregroundColor(.cyan)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Başlangıç: \(AudioEngine.formatTime(startTime))")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.gray)
                        Slider(value: $startTime, in: 0...max(5, song.duration - 10), step: 1)
                            .tint(.cyan)
                    }

                    Picker("Video Süresi", selection: $clipDuration) {
                        Text("15 sn").tag(15.0)
                        Text("20 sn").tag(20.0)
                        Text("30 sn").tag(30.0)
                    }
                    .pickerStyle(.segmented)

                    if isExporting {
                        VStack(spacing: 8) {
                            ProgressView(value: progress)
                                .tint(.cyan)
                            Text("Video işleniyor... %\(Int(progress * 100))")
                                .font(.caption.monospacedDigit())
                                .foregroundColor(.cyan)
                        }
                    }

                    if let err = errorMsg {
                        Text(err).font(.caption).foregroundColor(.red)
                    }

                    Button {
                        startExport(song: song)
                    } label: {
                        HStack {
                            Image(systemName: "film.stack.fill")
                            Text(isExporting ? "Oluşturuluyor..." : "9:16 LRC Videosu Oluştur & Paylaş")
                                .font(.subheadline.weight(.bold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.cyan)
                        .foregroundColor(.black)
                        .cornerRadius(14)
                    }
                    .disabled(isExporting)
                } else {
                    Text("Video oluşturmak için önce bir şarkı seç.")
                        .foregroundColor(.gray)
                }

                Spacer()
            }
            .padding()
            .background(Color(red: 0.06, green: 0.07, blue: 0.10).ignoresSafeArea())
            .navigationTitle("Reels / Shorts İhraç")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onAppear {
                startTime = min(audioEngine.currentTime, max(0, (audioEngine.currentSong?.duration ?? 30) - 15))
            }
            .sheet(item: $shareURL) { item in
                ShareSheet(items: [item.url])
            }
        }
        .preferredColorScheme(.dark)
    }

    private func startExport(song: Song) {
        isExporting = true
        errorMsg = nil
        progress = 0.02
        ReelsVideoExporter.shared.exportReelsVideo(
            audioURL: song.fileURL,
            isExternalInPlace: song.isExternalInPlace,
            songTitle: song.title,
            artist: song.artist,
            artwork: audioEngine.currentArtwork,
            lrcText: lyricsText,
            startTime: startTime,
            clipDuration: clipDuration,
            onProgress: { p in progress = p },
            completion: { res in
                isExporting = false
                switch res {
                case .success(let url):
                    shareURL = ExportURLItem(url: url)
                case .failure(let err):
                    errorMsg = err.localizedDescription
                }
            }
        )
    }
}
