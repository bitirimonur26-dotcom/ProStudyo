import Foundation
import AVFoundation
import WebKit
import UIKit

struct ResolvedLinkAudio {
    let localTempURL: URL
    let title: String
    let artist: String
    let artwork: UIImage?
    let extractedLyrics: String?
    let sourceURLString: String
}

/// Evrensel Ses Linki & Web Paylaşım Sayfası Çözücü
/// - Doğrudan ses akışlarını (.mp3, .m4a, .wav, .flac, .aac, .ogg, .opus, .mp4, .caf, .aiff) MIME + magic-byte ile tanır.
/// - musiccreator.ai/song/..., Suno, Udio vb. HTML/SPA paylaşım linklerinden <meta og:audio>, JSON payload ve
///   gizli WKWebView ağ/DOM yakalayıcısı ile gerçek ses akışını otomatik çözer.
/// - İndirilen dosyayı yalnızca geçici önbelleğe (tmp/ProStudyoLinkCache) yazar; kalıcı kopya oluşturmaz.
@MainActor
final class SmartAudioLinkResolver: NSObject, ObservableObject {
    static let shared = SmartAudioLinkResolver()

    @Published var isResolving: Bool = false
    @Published var progressText: String = ""

    private var snifferWebView: WKWebView?
    private var snifferPageURL: URL?
    private var snifferContinuation: CheckedContinuation<URL?, Never>?
    private var snifferTimeoutWork: DispatchWorkItem?

    static var tempCacheDir: URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyoLinkCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }


    // MARK: - Resmi YouTube Video ID & oEmbed Metadata Çözücü (Telif / App Store Uyumlu)

    static func extractYouTubeVideoID(from urlString: String) -> String? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let host = url.host?.lowercased() else { return nil }

        let validHosts = ["youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com", "youtu.be", "www.youtu.be"]
        guard validHosts.contains(host) else { return nil }

        if host.contains("youtu.be") {
            let id = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return id.count == 11 ? id : nil
        }

        if let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let v = comps.queryItems?.first(where: { $0.name == "v" })?.value,
           v.count == 11 {
            return v
        }

        let parts = url.pathComponents.filter { $0 != "/" }
        if parts.count >= 2, ["shorts", "embed", "live"].contains(parts[0].lowercased()) {
            let id = parts[1]
            return id.count == 11 ? id : nil
        }
        return nil
    }

    static func fetchYouTubeOEmbedInfo(videoID: String) async -> (title: String, author: String)? {
        guard let encoded = "https://www.youtube.com/watch?v=\(videoID)".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let oembedURL = URL(string: "https://www.youtube.com/oembed?url=\(encoded)&format=json") else {
            return nil
        }
        do {
            let (data, resp) = try await URLSession.shared.data(from: oembedURL)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return nil
            }
            let title = (json["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "YouTube Parçası"
            let author = (json["author_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "YouTube"
            return (title, author)
        } catch {
            return nil
        }
    }

    static func purgeTempCache() {
        try? FileManager.default.removeItem(at: tempCacheDir)
    }

    func resolveAndPrepare(urlString: String) async throws -> ResolvedLinkAudio {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              (scheme == "https" || scheme == "http") else {
            throw NSError(domain: "ProStudyoLink", code: 400, userInfo: [NSLocalizedDescriptionKey: "Geçerli bir http/https bağlantısı girin."])
        }

        isResolving = true
        progressText = "Bağlantı inceleniyor..."
        defer {
            isResolving = false
            progressText = ""
        }

        var req = URLRequest(url: url, timeoutInterval: 25)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), !data.isEmpty else {
            throw NSError(domain: "ProStudyoLink", code: 404, userInfo: [NSLocalizedDescriptionKey: "Bağlantıdan yanıt alınamadı."])
        }

        let mime = (http.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
        let detectedAudioExt = detectAudioExtension(data: data, mime: mime, url: url)

        if let ext = detectedAudioExt, !mime.contains("text/html") {
            progressText = "Ses dosyası hazırlanıyor..."
            let playableURL = try await writeAndNormalizeToTemp(data: data, ext: ext, baseName: url.deletingPathExtension().lastPathComponent)
            return ResolvedLinkAudio(
                localTempURL: playableURL,
                title: cleanTitle(url.deletingPathExtension().lastPathComponent),
                artist: url.host ?? "Web Bağlantısı",
                artwork: nil,
                extractedLyrics: nil,
                sourceURLString: trimmed
            )
        }

        // HTML / SPA sayfası (ör. musiccreator.ai/song/...): Meta + JSON + WKWebView ile ses URL'sini çıkar
        guard let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii) else {
            throw NSError(domain: "ProStudyoLink", code: 415, userInfo: [NSLocalizedDescriptionKey: "Sayfa içeriği okunamadı."])
        }

        let metaTitle = extractMeta(html: html, keys: ["og:title", "twitter:title"]) ?? extractHTMLTitle(html)
        let metaImageURL = extractMeta(html: html, keys: ["og:image", "twitter:image"])
        let extractedLyrics = extractLyricsFromHTML(html)

        progressText = "Sayfa içindeki ses akışı aranıyor..."
        var mediaURL: URL? = extractDirectAudioURLFromHTML(html, baseURL: url)

        if mediaURL == nil {
            progressText = "Dinamik medya akışı yakalanıyor..."
            mediaURL = await sniffMediaURLWithWebView(pageURL: url)
        }

        guard let foundMediaURL = mediaURL else {
            throw NSError(domain: "ProStudyoLink", code: 404, userInfo: [NSLocalizedDescriptionKey: "Bu sayfada oynatılabilir ses akışı bulunamadı. Sayfa giriş gerektiriyor veya DRM korumalı olabilir."])
        }

        progressText = "Ses indiriliyor (geçici önbellek)..."
        var mediaReq = URLRequest(url: foundMediaURL, timeoutInterval: 45)
        mediaReq.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        mediaReq.setValue(trimmed, forHTTPHeaderField: "Referer")

        let (mediaData, mediaResp) = try await URLSession.shared.data(for: mediaReq)
        guard let mHttp = mediaResp as? HTTPURLResponse, (200...299).contains(mHttp.statusCode), !mediaData.isEmpty else {
            throw NSError(domain: "ProStudyoLink", code: 502, userInfo: [NSLocalizedDescriptionKey: "Ses akışı indirilemedi."])
        }

        let mMime = (mHttp.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
        let mExt = detectAudioExtension(data: mediaData, mime: mMime, url: foundMediaURL) ?? "mp3"
        let playableURL = try await writeAndNormalizeToTemp(data: mediaData, ext: mExt, baseName: metaTitle ?? "Web_Sarki")

        var artImg: UIImage? = nil
        if let imgStr = metaImageURL, let imgURL = URL(string: imgStr, relativeTo: url) {
            if let (imgData, _) = try? await URLSession.shared.data(from: imgURL) {
                artImg = UIImage(data: imgData)
            }
        }

        return ResolvedLinkAudio(
            localTempURL: playableURL,
            title: cleanTitle(metaTitle ?? "Web Parçası"),
            artist: url.host?.replacingOccurrences(of: "www.", with: "") ?? "Web AI",
            artwork: artImg,
            extractedLyrics: extractedLyrics,
            sourceURLString: trimmed
        )
    }

    // MARK: - Format & Magic-Byte Tanıma

    private func detectAudioExtension(data: Data, mime: String, url: URL) -> String? {
        let supported = Set(["mp3", "m4a", "wav", "flac", "aac", "aiff", "aif", "caf", "ogg", "opus", "mp4", "webm"])
        let pathExt = url.pathExtension.lowercased()
        if supported.contains(pathExt) { return pathExt == "aif" ? "aiff" : pathExt }

        if mime.contains("mpeg") || mime.contains("mp3") { return "mp3" }
        if mime.contains("mp4") || mime.contains("m4a") { return "m4a" }
        if mime.contains("wav") || mime.contains("wave") { return "wav" }
        if mime.contains("flac") { return "flac" }
        if mime.contains("aac") { return "aac" }
        if mime.contains("aiff") { return "aiff" }
        if mime.contains("ogg") || mime.contains("opus") { return "ogg" }
        if mime.contains("webm") { return "webm" }
        if mime.hasPrefix("audio/") { return "mp3" }

        // Magic bytes kontrolü
        if data.count >= 12 {
            let bytes = [UInt8](data.prefix(12))
            if bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33 { return "mp3" } // ID3
            if bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0 { return "mp3" } // MP3 / ADTS sync
            if bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46 { return "wav" } // RIFF
            if bytes[0] == 0x66 && bytes[1] == 0x4C && bytes[2] == 0x61 && bytes[3] == 0x43 { return "flac" } // fLaC
            if bytes[0] == 0x4F && bytes[1] == 0x67 && bytes[2] == 0x67 && bytes[3] == 0x53 { return "ogg" } // OggS
            if bytes[4] == 0x66 && bytes[5] == 0x74 && bytes[6] == 0x79 && bytes[7] == 0x70 { return "m4a" } // ftyp
        }
        return nil
    }

    private func writeAndNormalizeToTemp(data: Data, ext: String, baseName: String) async throws -> URL {
        let safeBase = cleanTitle(baseName)
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        let rawURL = Self.tempCacheDir.appendingPathComponent("\(safeBase)_\(UUID().uuidString.prefix(6)).\(ext)")
        try data.write(to: rawURL, options: .atomic)

        // AVAudioFile doğrudan açabiliyorsa ekstra dönüştürme yapma
        if (try? AVAudioFile(forReading: rawURL)) != nil {
            return rawURL
        }

        // .mp4 / .aac / .ogg vb. durumlarda AVAssetExportSession ile .m4a'ya normalize et
        let outURL = Self.tempCacheDir.appendingPathComponent("\(safeBase)_\(UUID().uuidString.prefix(6)).m4a")
        let asset = AVURLAsset(url: rawURL)
        guard let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            return rawURL
        }
        exporter.outputURL = outURL
        exporter.outputFileType = .m4a
        await exporter.export()
        if exporter.status == .completed, FileManager.default.fileExists(atPath: outURL.path) {
            try? FileManager.default.removeItem(at: rawURL)
            return outURL
        }
        return rawURL
    }

    // MARK: - HTML / JSON / WKWebView Çıkarıcılar

    private func extractDirectAudioURLFromHTML(_ html: String, baseURL: URL) -> URL? {
        // 1. OpenGraph & Twitter audio meta etiketleri
        if let og = extractMeta(html: html, keys: ["og:audio", "og:audio:secure_url", "twitter:player:stream"]),
           let u = URL(string: og.replacingOccurrences(of: "&amp;", with: "&"), relativeTo: baseURL) {
            return u
        }

        // 2. HTML5 <audio src="..."> veya <source src="...">
        let tagPatterns = [
            #"<audio[^>]+src=["']([^"']+)["']"#,
            #"<source[^>]+src=["']([^"']+)["']"#,
            #""(?:audio_url|audioUrl|song_url|songUrl|stream_url|streamUrl|mp3_url|mp3Url|wav_url|music_url)"\s*:\s*"(https?:[^"\\]+(?:\.mp3|\.wav|\.m4a|\.aac|\.flac|\.ogg|\.opus)[^"\\]*)"#
        ]
        for pat in tagPatterns {
            if let rx = try? NSRegularExpression(pattern: pat, options: [.caseInsensitive]),
               let m = rx.firstMatch(in: html, range: NSRange(location: 0, length: (html as NSString).length)),
               m.numberOfRanges > 1 {
                let raw = (html as NSString).substring(with: m.range(at: 1))
                    .replacingOccurrences(of: "\\u0026", with: "&")
                    .replacingOccurrences(of: "\\/", with: "/")
                if let u = URL(string: raw, relativeTo: baseURL) {
                    return u
                }
            }
        }

        // 3. Sayfa JSON / script içinde geçen doğrudan ses CDN linkleri (.mp3, .wav, .m4a, .flac, .aac, .ogg, .opus)
        let cdnPattern = #"https?:\\?/\\?/[A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+\.(?:mp3|wav|m4a|flac|aac|ogg|opus)(?:\?[A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]*)?"#
        if let rx = try? NSRegularExpression(pattern: cdnPattern, options: [.caseInsensitive]) {
            let matches = rx.matches(in: html, range: NSRange(location: 0, length: (html as NSString).length))
            for m in matches {
                let raw = (html as NSString).substring(with: m.range)
                    .replacingOccurrences(of: "\\/", with: "/")
                    .replacingOccurrences(of: "\\u0026", with: "&")
                if let u = URL(string: raw) {
                    return u
                }
            }
        }
        return nil
    }

    private func extractMeta(html: String, keys: [String]) -> String? {
        let ns = html as NSString
        for key in keys {
            let p1 = #"<meta[^>]+(?:property|name)=["']\#(key)["'][^>]+content=["']([^"']+)["']"#
            let p2 = #"<meta[^>]+content=["']([^"']+)["'][^>]+(?:property|name)=["']\#(key)["']"#
            for p in [p1, p2] {
                if let rx = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]),
                   let m = rx.firstMatch(in: html, range: NSRange(location: 0, length: ns.length)),
                   m.numberOfRanges > 1 {
                    let val = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !val.isEmpty { return val }
                }
            }
        }
        return nil
    }

    private func extractHTMLTitle(_ html: String) -> String? {
        if let rx = try? NSRegularExpression(pattern: #"<title[^>]*>([^<]+)</title>"#, options: [.caseInsensitive]),
           let m = rx.firstMatch(in: html, range: NSRange(location: 0, length: (html as NSString).length)),
           m.numberOfRanges > 1 {
            return (html as NSString).substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }

    private func extractLyricsFromHTML(_ html: String) -> String? {
        let pat = #""(?:lyrics|lyric|prompt_lyrics)"\s*:\s*"((?:[^"\\]|\\.)+)""#
        if let rx = try? NSRegularExpression(pattern: pat, options: [.caseInsensitive]),
           let m = rx.firstMatch(in: html, range: NSRange(location: 0, length: (html as NSString).length)),
           m.numberOfRanges > 1 {
            let raw = (html as NSString).substring(with: m.range(at: 1))
            let unescaped = raw
                .replacingOccurrences(of: "\\n", with: "\n")
                .replacingOccurrences(of: "\\\"", with: "\"")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return unescaped.count >= 12 ? unescaped : nil
        }
        return nil
    }

    private func cleanTitle(_ raw: String) -> String {
        let s = raw
            .replacingOccurrences(of: " - MusicCreator", with: "")
            .replacingOccurrences(of: " | Suno", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? "Web Parçası" : s
    }

    // MARK: - Gizli WKWebView JS/DOM Medya Yakalayıcısı (SPA Siteler İçin)

    private func sniffMediaURLWithWebView(pageURL: URL) async -> URL? {
        await withCheckedContinuation { continuation in
            self.snifferPageURL = pageURL
            self.snifferContinuation = continuation

            let cfg = WKWebViewConfiguration()
            cfg.allowsInlineMediaPlayback = true
            cfg.mediaTypesRequiringUserActionForPlayback = []

            let js = """
            (function() {
                function report(u) {
                    if (!u || typeof u !== 'string') return;
                    if (/\\.(js|css|png|jpe?g|webp|svg|woff2?|json|html)(\\?|$)/i.test(u)) return;
                    if (/\\.(mp3|wav|m4a|aac|flac|ogg|opus|mp4)(\\?|$)/i.test(u) || /\\/(audio|stream|media|song|cdn)\\//i.test(u)) {
                        window.webkit.messageHandlers.mediaSniff.postMessage(u);
                    }
                }
                const origFetch = window.fetch;
                window.fetch = function() {
                    try { report(typeof arguments[0] === 'string' ? arguments[0] : arguments[0]?.url); } catch(e){}
                    return origFetch.apply(this, arguments);
                };
                const origOpen = XMLHttpRequest.prototype.open;
                XMLHttpRequest.prototype.open = function(m, u) {
                    try { report(u); } catch(e){}
                    return origOpen.apply(this, arguments);
                };
                setInterval(function() {
                    document.querySelectorAll('audio, audio source, video').forEach(function(el) {
                        if (el.src) report(el.src);
                        if (el.currentSrc) report(el.currentSrc);
                    });
                }, 700);
            })();
            """
            let ucc = WKUserContentController()
            ucc.add(self, name: "mediaSniff")
            ucc.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: false))
            cfg.userContentController = ucc

            let wv = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 240), configuration: cfg)
            self.snifferWebView = wv
            wv.load(URLRequest(url: pageURL))

            let work = DispatchWorkItem { [weak self] in
                self?.finishSniff(with: nil)
            }
            self.snifferTimeoutWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 9.0, execute: work)
        }
    }

    private func finishSniff(with url: URL?) {
        snifferTimeoutWork?.cancel()
        snifferTimeoutWork = nil
        snifferWebView?.stopLoading()
        snifferWebView?.configuration.userContentController.removeScriptMessageHandler(forName: "mediaSniff")
        snifferWebView = nil
        let cont = snifferContinuation
        snifferContinuation = nil
        cont?.resume(returning: url)
    }
}

extension SmartAudioLinkResolver: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "mediaSniff", let str = message.body as? String else { return }
        let resolved = URL(string: str, relativeTo: self.snifferPageURL)?.absoluteURL
        guard let url = resolved, url.scheme?.hasPrefix("http") == true else { return }
        if self.snifferContinuation != nil {
            self.finishSniff(with: url)
        }
    }
}
