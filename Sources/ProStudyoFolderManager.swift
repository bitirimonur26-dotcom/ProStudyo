import Foundation
import AVFoundation

// MARK: - ProStudyoMod Folder Architecture & Dual Lyrics Export Engine (v3.0)
/// Manages iPhone'umda / ProStudyoMod/:
///   - Şarkılar/    (Original incoming songs)
///   - Düzenleme/   (Per-song dated workspace: <slug>-<ddMMyy>/ containing .mp3/.m4a + .txt + .lrc)
///   - Sözler/      (Original incoming lyrics .txt / .lrc)
///   - Beat/        (Original incoming beats)
///   - AIModeller/  (Optional downloadable offline CoreML models: Whisper / Demucs)
final class ProStudyoFolderManager {
    static let shared = ProStudyoFolderManager()
    private init() {}

    var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var rootFolderURL: URL {
        documentsURL.appendingPathComponent("ProStudyoMod", isDirectory: true)
    }

    var songsFolderURL: URL {
        rootFolderURL.appendingPathComponent("Şarkılar", isDirectory: true)
    }

    var editsFolderURL: URL {
        rootFolderURL.appendingPathComponent("Düzenleme", isDirectory: true)
    }

    var lyricsFolderURL: URL {
        rootFolderURL.appendingPathComponent("Sözler", isDirectory: true)
    }

    var beatsFolderURL: URL {
        rootFolderURL.appendingPathComponent("Beat", isDirectory: true)
    }

    var aiModelsFolderURL: URL {
        rootFolderURL.appendingPathComponent("AIModeller", isDirectory: true)
    }

    func ensureFolderStructure() {
        let fm = FileManager.default
        for url in [rootFolderURL, songsFolderURL, editsFolderURL, lyricsFolderURL, beatsFolderURL, aiModelsFolderURL] {
            if !fm.fileExists(atPath: url.path) {
                try? fm.createDirectory(at: url, withIntermediateDirectories: true)
            }
        }
    }

    func slugify(_ raw: String) -> String {
        let map: [Character: String] = [
            "ç": "c", "Ç": "c", "ğ": "g", "Ğ": "g", "ı": "i", "İ": "i",
            "ö": "o", "Ö": "o", "ş": "s", "Ş": "s", "ü": "u", "Ü": "u"
        ]
        var out = ""
        for ch in raw.lowercased(with: Locale(identifier: "tr_TR")) {
            if let rep = map[ch] {
                out.append(rep)
            } else if ch.isLetter || ch.isNumber {
                out.append(ch)
            }
        }
        return out.isEmpty ? "sarki" : String(out.prefix(32))
    }

    /// Extracts canonical base group key so "HayatiGec_beat.mp3", "HayatiGec-demo.wav", "hayatigec-091226.m4a" group cleanly.
    func versionGroupKey(for rawTitleOrFileName: String) -> String {
        var base = URL(fileURLWithPath: rawTitleOrFileName).deletingPathExtension().lastPathComponent
        // Strip trailing date stamps like -091226 or _20261209 and common version suffixes
        let patterns = [
            #"[-_\s]+(v\d+(\.\d+)?|demo\d*|beat\d*|mix\d*|master\d*|final\d*|vokal\d*|taslak\d*|remix|\d{6,8})$"#
        ]
        for pat in patterns {
            while let range = base.range(of: pat, options: [.regularExpression, .caseInsensitive]) {
                base.removeSubrange(range)
            }
        }
        return slugify(base)
    }

    func todayStamp() -> String {
        let df = DateFormatter()
        df.dateFormat = "ddMMyy"
        return df.string(from: Date())
    }

    /// Lists external lyrics files (.txt, .lrc) stored in ProStudyoMod/Sözler/
    func availableExternalLyrics() -> [URL] {
        ensureFolderStructure()
        let items = (try? FileManager.default.contentsOfDirectory(at: lyricsFolderURL, includingPropertiesForKeys: nil)) ?? []
        return items.filter { ["txt", "lrc"].contains($0.pathExtension.lowercased()) }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Lists original beats stored in ProStudyoMod/Beat/
    func availableBeats() -> [URL] {
        ensureFolderStructure()
        let exts = Set(["mp3", "m4a", "wav", "flac", "aac", "aiff"])
        let items = (try? FileManager.default.contentsOfDirectory(at: beatsFolderURL, includingPropertiesForKeys: nil)) ?? []
        return items.filter { exts.contains($0.pathExtension.lowercased()) }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Finds matching .lrc or .txt file in Sözler/, Düzenleme/, or alongside the audio file
    func findLyricsFile(for audioURL: URL) -> URL? {
        ensureFolderStructure()
        let fm = FileManager.default
        let base = audioURL.deletingPathExtension().lastPathComponent
        let slug = slugify(base)

        let directCandidates = [
            audioURL.deletingPathExtension().appendingPathExtension("lrc"),
            lyricsFolderURL.appendingPathComponent("\(base).lrc"),
            lyricsFolderURL.appendingPathComponent("\(base).txt"),
            AudioEngine.musicDirectory.appendingPathComponent("\(base).lrc")
        ]
        for url in directCandidates where fm.fileExists(atPath: url.path) {
            return url
        }

        // Check ProStudyoMod/Düzenleme/<slug>-*/<slug>-*.lrc
        if let editDirs = try? fm.contentsOfDirectory(at: editsFolderURL, includingPropertiesForKeys: nil) {
            for dir in editDirs where dir.lastPathComponent.hasPrefix("\(slug)-") {
                let candidate = dir.appendingPathComponent("\(dir.lastPathComponent).lrc")
                if fm.fileExists(atPath: candidate.path) { return candidate }
            }
        }
        return nil
    }

    /// Saves or updates the single dated edit bundle under ProStudyoMod/Düzenleme/<slug>-<ddMMyy>/
    /// Keeps originals untouched, replaces prior dated folder for the same slug so only 1 clean set exists.
    /// Writes:
    ///  1. Audio with EMBEDDED lyrics (ID3v2.3 USLT preserving existing cover/artist tags for .mp3, or ©lyr for .m4a mixdown)
    ///  2. Matching <slug>-<ddMMyy>.txt
    ///  3. Matching <slug>-<ddMMyy>.lrc
    func saveEditedSongBundle(
        songTitle: String,
        sourceAudioURL: URL?,
        lyricsText: String,
        warnings: [String],
        voiceTakes: [(url: URL, startOffset: TimeInterval)],
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            self.ensureFolderStructure()
            let fm = FileManager.default
            let slug = self.slugify(songTitle)
            let stamp = self.todayStamp()
            let baseName = "\(slug)-\(stamp)"
            let targetDir = self.editsFolderURL.appendingPathComponent(baseName, isDirectory: true)

            // Clean any older dated folder for the exact same song slug so only 1 updated bundle remains
            if let existingDirs = try? fm.contentsOfDirectory(at: self.editsFolderURL, includingPropertiesForKeys: nil) {
                for dir in existingDirs {
                    let name = dir.lastPathComponent
                    if name.hasPrefix("\(slug)-") && dir.path != targetDir.path {
                        try? fm.removeItem(at: dir)
                    }
                }
            }

            do {
                if !fm.fileExists(atPath: targetDir.path) {
                    try fm.createDirectory(at: targetDir, withIntermediateDirectories: true)
                }

                // 1. Write .txt (Plain Lyrics + Studio Warnings)
                let txtURL = targetDir.appendingPathComponent("\(baseName).txt")
                var fullTxt = "\(songTitle)\nTarih: \(stamp)\n\n\(lyricsText)"
                if !warnings.isEmpty {
                    fullTxt += "\n\n--- Stüdyo Uyarıları ---\n" + warnings.map { "• \($0)" }.joined(separator: "\n")
                }
                try fullTxt.write(to: txtURL, atomically: true, encoding: .utf8)

                // 2. Write .lrc (Timed Karaoke Lyrics for Samsung Music, Poweramp, VLC, Musicolet)
                let lrcURL = targetDir.appendingPathComponent("\(baseName).lrc")
                let lrcContent = self.buildLRCContent(title: songTitle, rawLyrics: lyricsText)
                try lrcContent.write(to: lrcURL, atomically: true, encoding: .utf8)

                // 3. Write Audio with Embedded Lyrics (ID3 USLT for MP3 or ©lyr for M4A)
                guard let srcAudio = sourceAudioURL, fm.fileExists(atPath: srcAudio.path) else {
                    DispatchQueue.main.async { completion(.success(targetDir)) }
                    return
                }

                let ext = srcAudio.pathExtension.lowercased()
                let validTakes = voiceTakes.filter { fm.fileExists(atPath: $0.url.path) }

                if ext == "mp3" && validTakes.isEmpty {
                    let outMP3 = targetDir.appendingPathComponent("\(baseName).mp3")
                    try self.writeMP3WithEmbeddedUSLT(sourceURL: srcAudio, destinationURL: outMP3, lyrics: lyricsText)
                    DispatchQueue.main.async { completion(.success(outMP3)) }
                } else {
                    let outM4A = targetDir.appendingPathComponent("\(baseName).m4a")
                    self.exportM4AWithEmbeddedLyrics(
                        sourceURL: srcAudio,
                        voiceTakes: validTakes,
                        destinationURL: outM4A,
                        title: songTitle,
                        lyrics: lyricsText
                    ) { result in
                        DispatchQueue.main.async { completion(result) }
                    }
                }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    func buildLRCContent(title: String, rawLyrics: String) -> String {
        var lines: [String] = ["[ti:\(title)]", "[by:Pro Stüdyo v3.0]"]
        var fallbackSec = 0
        for raw in rawLyrics.components(separatedBy: .newlines) {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            if trimmed.range(of: #"^\[\d{2}:\d{2}"#, options: .regularExpression) != nil {
                lines.append(trimmed)
            } else if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
                // Keep section header comment softly timed
                let mm = fallbackSec / 60
                let ss = fallbackSec % 60
                lines.append(String(format: "[%02d:%02d.00]%@", mm, ss, trimmed))
            } else {
                let mm = fallbackSec / 60
                let ss = fallbackSec % 60
                lines.append(String(format: "[%02d:%02d.00]%@", mm, ss, trimmed))
                fallbackSec += 4
            }
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Pure Swift ID3v2.3 USLT Injector (v3.0: Preserves Existing Cover Art, Artist & Title Frames!)
    func writeMP3WithEmbeddedUSLT(sourceURL: URL, destinationURL: URL, lyrics: String) throws {
        let originalData = try Data(contentsOf: sourceURL)
        var audioPayload = originalData
        var preservedFrames = Data()

        // Parse existing ID3v2.3 header if present and preserve non-USLT frames (APIC, TIT2, TPE1, TALB...)
        if originalData.count >= 10,
           originalData[0] == 0x49, originalData[1] == 0x44, originalData[2] == 0x33 {
            let majorVer = originalData[3]
            let tagSize = (Int(originalData[6] & 0x7F) << 21)
                        | (Int(originalData[7] & 0x7F) << 14)
                        | (Int(originalData[8] & 0x7F) << 7)
                        | Int(originalData[9] & 0x7F)
            let headerEnd = min(originalData.count, 10 + tagSize)
            audioPayload = originalData.subdata(in: headerEnd..<originalData.count)

            if majorVer == 3 || majorVer == 4 {
                var offset = 10
                while offset + 10 <= headerEnd {
                    let b0 = originalData[offset]
                    if b0 == 0x00 { break } // padding reached
                    let frameIDData = originalData.subdata(in: offset..<(offset + 4))
                    let frameID = String(data: frameIDData, encoding: .ascii) ?? ""
                    let frameSize: Int
                    if majorVer == 4 {
                        frameSize = (Int(originalData[offset + 4] & 0x7F) << 21)
                                  | (Int(originalData[offset + 5] & 0x7F) << 14)
                                  | (Int(originalData[offset + 6] & 0x7F) << 7)
                                  | Int(originalData[offset + 7] & 0x7F)
                    } else {
                        frameSize = (Int(originalData[offset + 4]) << 24)
                                  | (Int(originalData[offset + 5]) << 16)
                                  | (Int(originalData[offset + 6]) << 8)
                                  | Int(originalData[offset + 7])
                    }
                    guard frameSize > 0, offset + 10 + frameSize <= headerEnd else { break }
                    if frameID != "USLT" {
                        // Re-emit frame using ID3v2.3 standard 32-bit size header
                        preservedFrames.append(frameIDData)
                        let f32 = UInt32(frameSize)
                        preservedFrames.append(UInt8((f32 >> 24) & 0xFF))
                        preservedFrames.append(UInt8((f32 >> 16) & 0xFF))
                        preservedFrames.append(UInt8((f32 >> 8) & 0xFF))
                        preservedFrames.append(UInt8(f32 & 0xFF))
                        preservedFrames.append(originalData[offset + 8])
                        preservedFrames.append(originalData[offset + 9])
                        preservedFrames.append(originalData.subdata(in: (offset + 10)..<(offset + 10 + frameSize)))
                    }
                    offset += 10 + frameSize
                }
            }
        }

        // Build USLT frame body:
        // [0x01 UTF-16 w/ BOM] + "tur" + [0xFF, 0xFE, 0x00, 0x00 empty desc] + [UTF-16LE lyrics with BOM]
        var frameBody = Data()
        frameBody.append(0x01)
        frameBody.append(contentsOf: "tur".utf8)
        frameBody.append(contentsOf: [0xFF, 0xFE, 0x00, 0x00])
        frameBody.append(contentsOf: [0xFF, 0xFE])
        if let utf16 = lyrics.data(using: .utf16LittleEndian) {
            frameBody.append(utf16)
        }

        var usltFrame = Data()
        usltFrame.append(contentsOf: "USLT".utf8)
        let fSize = UInt32(frameBody.count)
        usltFrame.append(UInt8((fSize >> 24) & 0xFF))
        usltFrame.append(UInt8((fSize >> 16) & 0xFF))
        usltFrame.append(UInt8((fSize >> 8) & 0xFF))
        usltFrame.append(UInt8(fSize & 0xFF))
        usltFrame.append(contentsOf: [0x00, 0x00])
        usltFrame.append(frameBody)

        let combinedFramesSize = preservedFrames.count + usltFrame.count
        var header = Data()
        header.append(contentsOf: [0x49, 0x44, 0x33, 0x03, 0x00, 0x00])
        header.append(UInt8((combinedFramesSize >> 21) & 0x7F))
        header.append(UInt8((combinedFramesSize >> 14) & 0x7F))
        header.append(UInt8((combinedFramesSize >> 7) & 0x7F))
        header.append(UInt8(combinedFramesSize & 0x7F))

        var outData = Data(capacity: header.count + combinedFramesSize + audioPayload.count)
        outData.append(header)
        outData.append(preservedFrames)
        outData.append(usltFrame)
        outData.append(audioPayload)

        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try outData.write(to: destinationURL, options: .atomic)
    }

    // MARK: - M4A Mixdown (Respects Take Timestamps!) + Embedded ©lyr Lyrics
    func exportM4AWithEmbeddedLyrics(
        sourceURL: URL,
        voiceTakes: [(url: URL, startOffset: TimeInterval)],
        destinationURL: URL,
        title: String,
        lyrics: String,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        let composition = AVMutableComposition()
        let baseAsset = AVURLAsset(url: sourceURL)

        guard let baseTrack = baseAsset.tracks(withMediaType: .audio).first,
              let compBaseTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            completion(.failure(NSError(domain: "ProStudyo", code: 1, userInfo: [NSLocalizedDescriptionKey: "Ses kanalı okunamadı"])))
            return
        }

        let baseDurationSec = max(0.1, CMTimeGetSeconds(baseAsset.duration))

        do {
            try compBaseTrack.insertTimeRange(CMTimeRange(start: .zero, duration: baseAsset.duration), of: baseTrack, at: .zero)
            for item in voiceTakes where FileManager.default.fileExists(atPath: item.url.path) {
                let takeAsset = AVURLAsset(url: item.url)
                if let takeAudio = takeAsset.tracks(withMediaType: .audio).first,
                   let compTake = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    let clampedOffset = max(0, min(item.startOffset, baseDurationSec - 0.1))
                    let insertTime = CMTime(seconds: clampedOffset, preferredTimescale: 600)
                    let maxAllowedSec = max(0.1, baseDurationSec - clampedOffset)
                    let takeDurSec = min(CMTimeGetSeconds(takeAsset.duration), maxAllowedSec)
                    if takeDurSec > 0.05 {
                        let dur = CMTime(seconds: takeDurSec, preferredTimescale: 600)
                        try? compTake.insertTimeRange(CMTimeRange(start: .zero, duration: dur), of: takeAudio, at: insertTime)
                    }
                }
            }
        } catch {
            completion(.failure(error))
            return
        }

        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try? FileManager.default.removeItem(at: destinationURL)
        }

        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetAppleM4A) else {
            completion(.failure(NSError(domain: "ProStudyo", code: 2, userInfo: [NSLocalizedDescriptionKey: "Dışa aktarma oturumu açılamadı"])))
            return
        }

        let titleItem = AVMutableMetadataItem()
        titleItem.identifier = .commonIdentifierTitle
        titleItem.value = title as NSString

        let lyricsItem = AVMutableMetadataItem()
        lyricsItem.identifier = .iTunesMetadataLyrics
        lyricsItem.value = lyrics as NSString

        exporter.outputURL = destinationURL
        exporter.outputFileType = .m4a
        exporter.metadata = [titleItem, lyricsItem]

        exporter.exportAsynchronously {
            switch exporter.status {
            case .completed:
                completion(.success(destinationURL))
            default:
                completion(.failure(exporter.error ?? NSError(domain: "ProStudyo", code: 3, userInfo: [NSLocalizedDescriptionKey: "Dışa aktarma başarısız"])))
            }
        }
    }

    /// Exports a FINISHED song (embedded ID3 USLT/©lyr + .lrc + .txt) directly into ProStudyoMod/Şarkılar/
    func exportFinalSongToSarkilar(
        songTitle: String,
        sourceAudioURL: URL?,
        lyricsText: String,
        warnings: [String],
        voiceTakes: [(url: URL, startOffset: TimeInterval)],
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            self.ensureFolderStructure()
            let fm = FileManager.default
            let slug = self.slugify(songTitle)
            let baseName = slug
            let targetDir = self.songsFolderURL

            do {
                // Write .txt & .lrc alongside final song in ProStudyoMod/Sözler/ + Şarkılar/
                let lrcContent = self.buildLRCContent(title: songTitle, rawLyrics: lyricsText)
                try lrcContent.write(to: targetDir.appendingPathComponent("\(baseName).lrc"), atomically: true, encoding: .utf8)
                try lrcContent.write(to: self.lyricsFolderURL.appendingPathComponent("\(baseName).lrc"), atomically: true, encoding: .utf8)

                var fullTxt = "\(songTitle)\nDurum: Tamamlandı\n\n\(lyricsText)"
                if !warnings.isEmpty {
                    fullTxt += "\n\n--- Stüdyo Notları ---\n" + warnings.map { "• \($0)" }.joined(separator: "\n")
                }
                try fullTxt.write(to: self.lyricsFolderURL.appendingPathComponent("\(baseName).txt"), atomically: true, encoding: .utf8)

                guard let srcAudio = sourceAudioURL, fm.fileExists(atPath: srcAudio.path) else {
                    DispatchQueue.main.async { completion(.success(targetDir)) }
                    return
                }

                let ext = srcAudio.pathExtension.lowercased()
                let validTakes = voiceTakes.filter { fm.fileExists(atPath: $0.url.path) }

                if ext == "mp3" && validTakes.isEmpty {
                    let outMP3 = targetDir.appendingPathComponent("\(baseName).mp3")
                    try self.writeMP3WithEmbeddedUSLT(sourceURL: srcAudio, destinationURL: outMP3, lyrics: lyricsText)
                    DispatchQueue.main.async { completion(.success(outMP3)) }
                } else {
                    let outM4A = targetDir.appendingPathComponent("\(baseName).m4a")
                    self.exportM4AWithEmbeddedLyrics(
                        sourceURL: srcAudio,
                        voiceTakes: validTakes,
                        destinationURL: outM4A,
                        title: songTitle,
                        lyrics: lyricsText
                    ) { result in
                        DispatchQueue.main.async { completion(result) }
                    }
                }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }
}
