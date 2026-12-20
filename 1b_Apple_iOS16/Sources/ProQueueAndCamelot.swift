import SwiftUI
import PhotosUI
import UIKit

// MARK: - 1. Camelot Çarkı & Harmonik Uyumlu Parça Motoru

struct CamelotKey: Equatable {
    let number: Int      // 1...12
    let letter: String   // "A" (minor) or "B" (major)
    var code: String { "\(number)\(letter)" }

    func isCompatible(with other: CamelotKey) -> Bool {
        if self == other { return true }
        if self.number == other.number && self.letter != other.letter { return true }
        let prev = number == 1 ? 12 : number - 1
        let next = number == 12 ? 1 : number + 1
        return self.letter == other.letter && (other.number == prev || other.number == next)
    }
}

final class CamelotHarmonicEngine {
    static let shared = CamelotHarmonicEngine()

    private let keyMap: [String: CamelotKey] = [
        "ab minor": CamelotKey(number: 1, letter: "A"), "g# minor": CamelotKey(number: 1, letter: "A"), "g#m": CamelotKey(number: 1, letter: "A"),
        "eb minor": CamelotKey(number: 2, letter: "A"), "d# minor": CamelotKey(number: 2, letter: "A"), "d#m": CamelotKey(number: 2, letter: "A"),
        "bb minor": CamelotKey(number: 3, letter: "A"), "a# minor": CamelotKey(number: 3, letter: "A"), "bbm": CamelotKey(number: 3, letter: "A"),
        "f minor":  CamelotKey(number: 4, letter: "A"), "fm":  CamelotKey(number: 4, letter: "A"),
        "c minor":  CamelotKey(number: 5, letter: "A"), "cm":  CamelotKey(number: 5, letter: "A"),
        "g minor":  CamelotKey(number: 6, letter: "A"), "gm":  CamelotKey(number: 6, letter: "A"),
        "d minor":  CamelotKey(number: 7, letter: "A"), "dm":  CamelotKey(number: 7, letter: "A"),
        "a minor":  CamelotKey(number: 8, letter: "A"), "am":  CamelotKey(number: 8, letter: "A"),
        "e minor":  CamelotKey(number: 9, letter: "A"), "em":  CamelotKey(number: 9, letter: "A"),
        "b minor":  CamelotKey(number: 10, letter: "A"), "bm": CamelotKey(number: 10, letter: "A"),
        "f# minor": CamelotKey(number: 11, letter: "A"), "gb minor": CamelotKey(number: 11, letter: "A"), "f#m": CamelotKey(number: 11, letter: "A"),
        "c# minor": CamelotKey(number: 12, letter: "A"), "db minor": CamelotKey(number: 12, letter: "A"), "c#m": CamelotKey(number: 12, letter: "A"),

        "b major":  CamelotKey(number: 1, letter: "B"), "b":  CamelotKey(number: 1, letter: "B"),
        "f# major": CamelotKey(number: 2, letter: "B"), "gb major": CamelotKey(number: 2, letter: "B"),
        "db major": CamelotKey(number: 3, letter: "B"), "c# major": CamelotKey(number: 3, letter: "B"),
        "ab major": CamelotKey(number: 4, letter: "B"), "g# major": CamelotKey(number: 4, letter: "B"),
        "eb major": CamelotKey(number: 5, letter: "B"), "d# major": CamelotKey(number: 5, letter: "B"),
        "bb major": CamelotKey(number: 6, letter: "B"), "a# major": CamelotKey(number: 6, letter: "B"),
        "f major":  CamelotKey(number: 7, letter: "B"), "f":  CamelotKey(number: 7, letter: "B"),
        "c major":  CamelotKey(number: 8, letter: "B"), "c":  CamelotKey(number: 8, letter: "B"),
        "g major":  CamelotKey(number: 9, letter: "B"), "g":  CamelotKey(number: 9, letter: "B"),
        "d major":  CamelotKey(number: 10, letter: "B"), "d": CamelotKey(number: 10, letter: "B"),
        "a major":  CamelotKey(number: 11, letter: "B"), "a": CamelotKey(number: 11, letter: "B"),
        "e major":  CamelotKey(number: 12, letter: "B"), "e": CamelotKey(number: 12, letter: "B")
    ]

    func camelot(for keyName: String) -> CamelotKey? {
        let norm = keyName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of: "minör", with: "minor")
            .replacingOccurrences(of: "majör", with: "major")
        return keyMap[norm]
    }

    struct HarmonicSuggestion: Identifiable {
        let id: UUID
        let song: Song
        let reasonBadge: String
        let bpm: Int?
        let camelotCode: String?
    }

    func compatibleSuggestions(
        for currentSong: Song?,
        allSongs: [Song],
        notes: [StudioNote],
        limit: Int = 6
    ) -> [HarmonicSuggestion] {
        guard let current = currentSong else { return [] }
        var noteByFile: [String: StudioNote] = [:]
        for n in notes {
            if let fn = n.linkedSongFileName, !fn.isEmpty {
                noteByFile[fn] = n
            }
        }

        let currentNote = noteByFile[current.fileName]
        let currentBPM = currentNote?.bpm
        let currentCam = currentNote.flatMap { camelot(for: $0.musicalKey) }

        var scored: [(score: Int, suggestion: HarmonicSuggestion)] = []
        for song in allSongs where song.id != current.id {
            let note = noteByFile[song.fileName]
            let bpm = note?.bpm
            let cam = note.flatMap { camelot(for: $0.musicalKey) }

            var score = 0
            var reasons: [String] = []

            if let c1 = currentCam, let c2 = cam, c1.isCompatible(with: c2) {
                score += (c1 == c2) ? 60 : 45
                reasons.append("Harmonik \(c2.code)")
            }
            if let b1 = currentBPM, let b2 = bpm {
                let diff = abs(b1 - b2)
                if diff <= 4 {
                    score += 40
                    reasons.append("\(b2) BPM (Tam Uyum)")
                } else if diff <= 10 {
                    score += 22
                    reasons.append("\(b2) BPM")
                }
            }
            if song.folderCategory == current.folderCategory {
                score += 10
            }
            if !song.artist.isEmpty && song.artist == current.artist {
                score += 12
                if reasons.isEmpty { reasons.append("Aynı Sanatçı") }
            }

            if score > 0 {
                let badge = reasons.isEmpty ? "Akış Uyumlu" : reasons.joined(separator: " · ")
                scored.append((
                    score,
                    HarmonicSuggestion(
                        id: song.id,
                        song: song,
                        reasonBadge: badge,
                        bpm: bpm,
                        camelotCode: cam?.code
                    )
                ))
            }
        }

        return scored
            .sorted { $0.score > $1.score }
            .prefix(limit)
            .map { $0.suggestion }
    }
}

// MARK: - 2. YouTube Music Tarzı Çalma Listesi & Kuyruk Konsolu (Sıradaki · Sözler · Benzerler)

enum QueueConsoleTab: String, CaseIterable, Identifiable {
    case upNext = "SIRADAKİ"
    case lyrics = "SÖZLER"
    case related = "BENZERLER"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .upNext: return "list.bullet.indent"
        case .lyrics: return "quote.bubble.fill"
        case .related: return "sparkles"
        }
    }
}

enum RelatedFilterChip: String, CaseIterable, Identifiable {
    case harmonic = "Harmonik"
    case all = "Tümü"
    case favorites = "Favoriler"
    case playlists = "Listelerim"

    var id: String { rawValue }
}

struct PlaybackQueueSheet: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: QueueConsoleTab = .upNext
    @State private var relatedFilter: RelatedFilterChip = .harmonic
    @State private var searchQuery: String = ""
    @State private var showSaveQueueAlert: Bool = false
    @State private var newQueuePlaylistName: String = ""
    @State private var autoFillSuggestions: Bool = true
    @State private var toastMessage: String? = nil

    private var queuedIDs: Set<UUID> {
        Set(audioEngine.upNextQueue.map { $0.id })
    }

    private var harmonicSuggestions: [CamelotHarmonicEngine.HarmonicSuggestion] {
        CamelotHarmonicEngine.shared.compatibleSuggestions(
            for: audioEngine.currentSong,
            allSongs: audioEngine.songs,
            notes: studioManager.notes,
            limit: 12
        ).filter { !queuedIDs.contains($0.song.id) }
    }

    private var filteredLibrarySongs: [Song] {
        let base: [Song]
        switch relatedFilter {
        case .favorites:
            base = audioEngine.songs.filter { audioEngine.isFavorite($0) }
        case .all, .harmonic, .playlists:
            base = audioEngine.songs
        }
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.title.lowercased().contains(q) || $0.artist.lowercased().contains(q)
        }
    }

    private var currentSongLyrics: String? {
        guard let cur = audioEngine.currentSong else { return nil }
        if let linked = studioManager.notes.first(where: { $0.linkedSongFileName == cur.fileName }),
           !linked.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return linked.content
        }
        return nil
    }

    private var repeatIcon: String {
        switch audioEngine.repeatMode {
        case .off: return "repeat"
        case .one: return "repeat.1"
        case .all: return "repeat"
        }
    }

    private func cycleRepeatMode() {
        switch audioEngine.repeatMode {
        case .off: audioEngine.repeatMode = .all
        case .all: audioEngine.repeatMode = .one
        case .one: audioEngine.repeatMode = .off
        }
        SystemHaptics.lightTap()
    }

    private func showToast(_ msg: String) {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            toastMessage = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(.easeOut(duration: 0.25)) {
                if toastMessage == msg { toastMessage = nil }
            }
        }
    }

    var body: some View {
        ZStack {
            design.bg.ignoresSafeArea()
            RadialGradient(
                colors: [design.cyan.opacity(0.14), design.studio.opacity(0.08), Color.clear],
                center: .top,
                startRadius: 10,
                endRadius: 340
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // 1. YouTube Music Tarzı Sabit "Şu An Çalıyor" Mini Üst Şerit
                miniNowPlayingHeader

                // 2. Belirgin 3'lü YouTube Music Sekme Çubuğu (SIRADAKİ · SÖZLER · BENZERLER)
                ytmTabBar

                if let toast = toastMessage {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(design.cyan)
                        Text(toast)
                            .font(design.font(12, weight: .bold))
                            .foregroundColor(design.textPrimary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(design.elevated, in: Capsule())
                    .overlay(Capsule().stroke(design.cyan.opacity(0.45), lineWidth: 1))
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                // 3. Aktif Sekme İçeriği
                switch selectedTab {
                case .upNext:
                    upNextTabContent
                case .lyrics:
                    lyricsTabContent
                case .related:
                    relatedTabContent
                }
            }
        }
        .alert("Kuyruğu Çalma Listesine Kaydet", isPresented: $showSaveQueueAlert) {
            TextField("Liste adı (örn: Gece Modu)", text: $newQueuePlaylistName)
            Button("Kaydet") {
                saveCurrentQueueAsPlaylist()
            }
            Button("İptal", role: .cancel) {}
        } message: {
            Text("Şu an çalan parça ve sıradaki tüm şarkılar yeni bir çalma listesi olarak kaydedilecek.")
        }
    }

    // MARK: - Mini Now Playing Header

    private var miniNowPlayingHeader: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                if let song = audioEngine.currentSong {
                    SongArtworkThumbnailView(
                        song: song,
                        isCurrent: true,
                        isPlaying: audioEngine.isPlaying,
                        cornerRadius: 9
                    )
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(song.title)
                            .font(design.font(14, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .lineLimit(1)
                        Text(song.artist.isEmpty ? "ProStüdyo Kütüphanesi" : song.artist)
                            .font(design.font(11.5, weight: .medium))
                            .foregroundColor(design.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        audioEngine.togglePlayPause()
                        SystemHaptics.lightTap()
                    } label: {
                        Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(design.cyan))
                    }
                    .buttonStyle(.plain)

                    Button {
                        audioEngine.nextTrack()
                        SystemHaptics.lightTap()
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(design.elevated))
                    }
                    .buttonStyle(.plain)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Çalma Listesi & Kuyruk")
                            .font(design.font(15, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        Text("\(audioEngine.songs.count) parça hazır")
                            .font(design.font(11, weight: .medium))
                            .foregroundColor(design.textSecondary)
                    }
                    Spacer()
                }

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(design.textPrimary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(design.elevated))
                        .overlay(Circle().stroke(design.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            // İnce canlı ilerleme çizgisi
            if audioEngine.duration > 0 {
                GeometryReader { geo in
                    let frac = min(1, max(0, audioEngine.currentTime / max(1, audioEngine.duration)))
                    ZStack(alignment: .leading) {
                        Rectangle().fill(design.border.opacity(0.6))
                        Rectangle()
                            .fill(LinearGradient(colors: [design.cyan, design.accent], startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * CGFloat(frac))
                    }
                }
                .frame(height: 2.5)
            }
        }
        .background(design.surface)
    }

    // MARK: - 3-Tab YouTube Music Header (Belirgin İkonlu)

    private var ytmTabBar: some View {
        HStack(spacing: 6) {
            ForEach(QueueConsoleTab.allCases) { tab in
                let isSelected = selectedTab == tab
                let tint: Color = tab == .upNext ? design.cyan : (tab == .lyrics ? design.studio : design.accent)
                Button {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 5) {
                        HStack(spacing: 5) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 11.5, weight: .heavy))
                                .foregroundColor(isSelected ? .black : tint)
                                .frame(width: 22, height: 20)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(isSelected ? tint : tint.opacity(0.16))
                                )
                            Text(tab.rawValue)
                                .font(design.font(11, weight: isSelected ? .heavy : .semibold))
                                .foregroundColor(isSelected ? design.textPrimary : design.textSecondary)
                            if tab == .upNext && !audioEngine.upNextQueue.isEmpty {
                                Text("\(audioEngine.upNextQueue.count)")
                                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(design.cyan, in: Capsule())
                            }
                        }
                        Capsule()
                            .fill(isSelected ? tint : Color.clear)
                            .frame(height: 2.5)
                            .padding(.horizontal, 10)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 9)
                    .padding(.bottom, 4)
                    .background(isSelected ? tint.opacity(0.08) : Color.clear)
                }
                .buttonStyle(.plain)
            }
        }
        .background(design.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(design.border).frame(height: 1)
        }
    }

    // MARK: - TAB 1: SIRADAKİ (Up Next)

    private var upNextTabContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // YouTube Music Hızlı Kuyruk Kontrol Çubuğu
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ytmActionPill(
                            title: "Listeye Kaydet",
                            icon: "text.badge.plus",
                            tint: design.cyan,
                            isActive: false
                        ) {
                            newQueuePlaylistName = "Sıram (\(audioEngine.upNextQueue.count + (audioEngine.currentSong == nil ? 0 : 1)))"
                            showSaveQueueAlert = true
                        }

                        ytmActionPill(
                            title: "Karıştır",
                            icon: "shuffle",
                            tint: design.studio,
                            isActive: audioEngine.isShuffle
                        ) {
                            audioEngine.isShuffle.toggle()
                            if !audioEngine.upNextQueue.isEmpty { audioEngine.shuffleQueue() }
                            showToast(audioEngine.isShuffle ? "Karışık çalma açıldı" : "Karışık çalma kapatıldı")
                        }

                        ytmActionPill(
                            title: audioEngine.repeatMode == .one ? "Tek Parça" : (audioEngine.repeatMode == .all ? "Tümü" : "Tekrar"),
                            icon: repeatIcon,
                            tint: design.accent,
                            isActive: audioEngine.repeatMode != .off
                        ) {
                            cycleRepeatMode()
                        }

                        ytmActionPill(
                            title: "Akıllı Doldur",
                            icon: "sparkles",
                            tint: Color(red: 0.24, green: 0.86, blue: 0.68),
                            isActive: false
                        ) {
                            smartFillQueue()
                        }

                        if !audioEngine.upNextQueue.isEmpty {
                            ytmActionPill(
                                title: "Temizle",
                                icon: "trash",
                                tint: .red,
                                isActive: false
                            ) {
                                withAnimation { audioEngine.clearQueue() }
                                showToast("Sıradaki kuyruğu temizlendi")
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 12)

                // Sıradaki Parçalar Listesi
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("SIRADAKİ PARÇALAR")
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .foregroundColor(design.textSecondary)
                        Spacer()
                        Text("\(audioEngine.upNextQueue.count) şarkı")
                            .font(design.font(11, weight: .semibold))
                            .foregroundColor(design.cyan)
                    }
                    .padding(.horizontal, 16)

                    if audioEngine.upNextQueue.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "music.note.list")
                                .font(.system(size: 26))
                                .foregroundColor(design.textSecondary.opacity(0.6))
                            Text("Sırada bekleyen parça yok")
                                .font(design.font(13.5, weight: .bold))
                                .foregroundColor(design.textPrimary)
                            Text("Yukarıdaki 'Akıllı Doldur' tuşuyla uyumlu şarkıları tek tıkla ekleyebilir veya 'Benzerler' sekmesinden parça seçebilirsin.")
                                .font(design.font(12, weight: .regular))
                                .foregroundColor(design.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(22)
                        .background(design.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))
                        .padding(.horizontal, 16)
                    } else {
                        VStack(spacing: 7) {
                            ForEach(Array(audioEngine.upNextQueue.enumerated()), id: \.element.id) { idx, song in
                                queueTrackRow(song: song, index: idx)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                // YouTube Music Otomatik Çalma / Hızlı Harmonik Öneriler Alt Bölümü
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Otomatik Benzer Öneriler")
                                .font(design.font(13.5, weight: .bold))
                                .foregroundColor(design.textPrimary)
                            Text("Sıra bitince harmonik uyumlu parçalar hazır bekler")
                                .font(design.font(11, weight: .regular))
                                .foregroundColor(design.textSecondary)
                        }
                        Spacer()
                        Toggle("", isOn: $autoFillSuggestions)
                            .labelsHidden()
                            .tint(design.cyan)
                    }
                    .padding(13)
                    .background(design.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(design.border, lineWidth: 1))

                    if autoFillSuggestions && !harmonicSuggestions.isEmpty {
                        ForEach(harmonicSuggestions.prefix(5)) { sug in
                            suggestionRow(sug)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 26)
            }
        }
    }

    private func queueTrackRow(song: Song, index: Int) -> some View {
        HStack(spacing: 10) {
            Text("\(index + 1)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(design.textSecondary)
                .frame(width: 18)

            SongArtworkThumbnailView(
                song: song,
                isCurrent: false,
                isPlaying: false,
                cornerRadius: 8
            )
            .frame(width: 42, height: 42)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(song.title)
                    .font(design.font(13.5, weight: .semibold))
                    .foregroundColor(design.textPrimary)
                    .lineLimit(1)
                Text(song.artist.isEmpty ? "Bilinmeyen Sanatçı" : song.artist)
                    .font(design.font(11, weight: .regular))
                    .foregroundColor(design.textSecondary)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                audioEngine.removeFromQueue(songId: song.id)
                audioEngine.playSong(song)
                SystemHaptics.lightTap()
            }

            Spacer()

            // Hızlı yukarı taşıma (YouTube Music hızlı sıralama)
            if index > 0 {
                Button {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                        audioEngine.moveInQueue(from: IndexSet(integer: index), to: index - 1)
                    }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(design.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(design.elevated, in: Circle())
                }
                .buttonStyle(.plain)
            }

            // Hızlı kaldır
            Button {
                withAnimation(.easeOut(duration: 0.2)) {
                    audioEngine.removeFromQueue(songId: song.id)
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(design.textSecondary)
                    .frame(width: 28, height: 28)
                    .background(design.elevated, in: Circle())
            }
            .buttonStyle(.plain)

            trackContextMenu(song: song, isInQueue: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(design.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(design.border, lineWidth: 1))
    }

    // MARK: - TAB 2: SÖZLER (Lyrics)

    private var lyricsTabContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let lyrics = currentSongLyrics {
                    HStack {
                        Text("BAĞLI STÜDYO SÖZLERİ")
                            .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                            .foregroundColor(design.studio)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = lyrics
                            showToast("Sözler panoya kopyalandı")
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "doc.on.doc")
                                Text("Kopyala")
                            }
                            .font(design.font(11.5, weight: .bold))
                            .foregroundColor(design.cyan)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(design.cyan.opacity(0.14), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    Text(lyrics)
                        .font(design.font(15, weight: .medium))
                        .foregroundColor(design.textPrimary)
                        .lineSpacing(6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(design.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "quote.bubble")
                            .font(.system(size: 30))
                            .foregroundColor(design.textSecondary.opacity(0.55))
                        Text("Bu parça için kayıtlı söz bulunamadı")
                            .font(design.font(14, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        Text("Stüdyo Not sekmesinden bu şarkıya söz bağladığında doğrudan burada YouTube Music gibi okuyabilirsin.")
                            .font(design.font(12, weight: .regular))
                            .foregroundColor(design.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(28)
                    .background(design.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))
                }
            }
            .padding(16)
        }
    }

    // MARK: - TAB 3: BENZERLER & LİSTELER (Related / Playlists)

    private var relatedTabContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Filtre Çipleri
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(RelatedFilterChip.allCases) { chip in
                            let active = relatedFilter == chip
                            Button {
                                withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                                    relatedFilter = chip
                                }
                            } label: {
                                Text(chip.rawValue)
                                    .font(design.font(12, weight: .bold))
                                    .foregroundColor(active ? .black : design.textPrimary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule().fill(active ? design.cyan : design.surface)
                                    )
                                    .overlay(
                                        Capsule().stroke(active ? Color.clear : design.border, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 12)

                if relatedFilter == .playlists {
                    playlistsQuickSection
                } else {
                    if relatedFilter != .harmonic {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(design.textSecondary)
                            TextField("Şarkı veya sanatçı ara...", text: $searchQuery)
                                .font(design.font(13, weight: .medium))
                                .foregroundColor(design.textPrimary)
                            if !searchQuery.isEmpty {
                                Button { searchQuery = "" } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(design.textSecondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(design.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(design.border, lineWidth: 1))
                        .padding(.horizontal, 16)
                    }

                    if relatedFilter == .harmonic {
                        if harmonicSuggestions.isEmpty {
                            Text("Şu anki parçaya ek harmonik öneri kalmadı; 'Tümü' veya 'Favoriler' çipinden parça ekleyebilirsin.")
                                .font(design.font(12.5, weight: .medium))
                                .foregroundColor(design.textSecondary)
                                .padding(16)
                        } else {
                            VStack(spacing: 8) {
                                ForEach(harmonicSuggestions) { sug in
                                    suggestionRow(sug)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    } else {
                        VStack(spacing: 8) {
                            ForEach(filteredLibrarySongs) { song in
                                libraryDiscoveryRow(song)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
            .padding(.bottom, 26)
        }
    }

    private var playlistsQuickSection: some View {
        VStack(spacing: 9) {
            if audioEngine.playlists.isEmpty {
                Text("Henüz çalma listen yok. 'Sıradaki' sekmesindeki 'Listeye Kaydet' ile hemen oluşturabilirsin.")
                    .font(design.font(12.5, weight: .medium))
                    .foregroundColor(design.textSecondary)
                    .padding(18)
            } else {
                ForEach(audioEngine.playlists) { pl in
                    let plSongs = audioEngine.songsInPlaylist(pl)
                    HStack(spacing: 12) {
                        Image(systemName: pl.icon.isEmpty ? "music.note.list" : pl.icon)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 42, height: 42)
                            .background(design.cyan, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(pl.name)
                                .font(design.font(14, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .lineLimit(1)
                            Text("\(plSongs.count) şarkı")
                                .font(design.font(11.5, weight: .medium))
                                .foregroundColor(design.textSecondary)
                        }

                        Spacer()

                        Button {
                            guard !plSongs.isEmpty else { return }
                            audioEngine.playSong(plSongs[0])
                            for s in plSongs.dropFirst() {
                                audioEngine.addToQueue(s)
                            }
                            showToast(""\(pl.name)" kuyruğa yüklendi")
                        } label: {
                            Label("Çal", systemImage: "play.fill")
                                .font(design.font(11.5, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(design.cyan, in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            for s in plSongs where !queuedIDs.contains(s.id) {
                                audioEngine.addToQueue(s)
                            }
                            showToast("\(plSongs.count) parça sıraya eklendi")
                        } label: {
                            Image(systemName: "text.append")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .frame(width: 32, height: 32)
                                .background(design.elevated, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(11)
                    .background(design.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(design.border, lineWidth: 1))
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func suggestionRow(_ sug: CamelotHarmonicEngine.HarmonicSuggestion) -> some View {
        HStack(spacing: 10) {
            SongArtworkThumbnailView(
                song: sug.song,
                isCurrent: false,
                isPlaying: false,
                cornerRadius: 8
            )
            .frame(width: 42, height: 42)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(sug.song.title)
                    .font(design.font(13, weight: .semibold))
                    .foregroundColor(design.textPrimary)
                    .lineLimit(1)
                Text(sug.reasonBadge)
                    .font(design.font(10.5, weight: .bold))
                    .foregroundColor(design.cyan)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    audioEngine.playNext(sug.song)
                }
                SystemHaptics.lightTap()
                showToast("Bundan sonra çalacak: \(sug.song.title)")
            } label: {
                Text("+ Sıradaki")
                    .font(design.font(11, weight: .bold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(design.cyan, in: Capsule())
            }
            .buttonStyle(.plain)

            trackContextMenu(song: sug.song, isInQueue: false)
        }
        .padding(10)
        .background(design.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(design.border, lineWidth: 1))
    }

    private func libraryDiscoveryRow(_ song: Song) -> some View {
        let alreadyQueued = queuedIDs.contains(song.id)
        return HStack(spacing: 10) {
            SongArtworkThumbnailView(
                song: song,
                isCurrent: audioEngine.currentSong?.id == song.id,
                isPlaying: audioEngine.isPlaying && audioEngine.currentSong?.id == song.id,
                cornerRadius: 8
            )
            .frame(width: 42, height: 42)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(song.title)
                    .font(design.font(13, weight: .semibold))
                    .foregroundColor(design.textPrimary)
                    .lineLimit(1)
                Text(song.artist.isEmpty ? "Bilinmeyen Sanatçı" : song.artist)
                    .font(design.font(11, weight: .regular))
                    .foregroundColor(design.textSecondary)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                audioEngine.playSong(song)
            }

            Spacer()

            Button {
                if !alreadyQueued {
                    withAnimation { audioEngine.addToQueue(song) }
                    SystemHaptics.lightTap()
                    showToast("Sıraya eklendi: \(song.title)")
                }
            } label: {
                Image(systemName: alreadyQueued ? "checkmark.circle.fill" : "plus.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(alreadyQueued ? .mint : design.cyan)
            }
            .buttonStyle(.plain)

            trackContextMenu(song: song, isInQueue: alreadyQueued)
        }
        .padding(10)
        .background(design.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(design.border, lineWidth: 1))
    }

    private func trackContextMenu(song: Song, isInQueue: Bool) -> some View {
        Menu {
            Button {
                audioEngine.playNext(song)
                showToast("Bundan sonra çalacak")
            } label: {
                Label("Bundan Sonra Çal", systemImage: "text.insert")
            }

            Button {
                audioEngine.addToQueue(song)
                showToast("Kuyruğun sonuna eklendi")
            } label: {
                Label("Kuyruğun Sonuna Ekle", systemImage: "text.append")
            }

            if !audioEngine.playlists.isEmpty {
                Menu("Çalma Listesine Ekle") {
                    ForEach(audioEngine.playlists) { pl in
                        Button(pl.name) {
                            audioEngine.addSong(song, to: pl.id)
                            showToast(""\(pl.name)" listesine eklendi")
                        }
                    }
                }
            }

            Button {
                audioEngine.toggleFavorite(song)
            } label: {
                Label(
                    audioEngine.isFavorite(song) ? "Favorilerden Çıkar" : "Favorilere Ekle",
                    systemImage: audioEngine.isFavorite(song) ? "heart.slash" : "heart"
                )
            }

            if isInQueue {
                Divider()
                Button(role: .destructive) {
                    audioEngine.removeFromQueue(songId: song.id)
                } label: {
                    Label("Sıradan Çıkar", systemImage: "trash")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(design.textSecondary)
                .frame(width: 28, height: 28)
        }
    }

    private func ytmActionPill(title: String, icon: String, tint: Color, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .bold))
                Text(title)
                    .font(design.font(11.5, weight: .bold))
            }
            .foregroundColor(isActive ? .black : tint)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(isActive ? tint : tint.opacity(0.14))
            )
            .overlay(
                Capsule().stroke(isActive ? Color.clear : tint.opacity(0.36), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func smartFillQueue() {
        let picks = harmonicSuggestions.prefix(5).map { $0.song }
        let fallback = audioEngine.songs.filter { $0.id != audioEngine.currentSong?.id && !queuedIDs.contains($0.id) }.shuffled().prefix(5)
        let toAdd = picks.isEmpty ? Array(fallback) : picks
        for s in toAdd {
            audioEngine.addToQueue(s)
        }
        SystemHaptics.lightTap()
        showToast(toAdd.isEmpty ? "Eklenecek yeni parça kalmadı" : "\(toAdd.count) uyumlu parça sıraya eklendi")
    }

    private func saveCurrentQueueAsPlaylist() {
        let name = newQueuePlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        audioEngine.createPlaylist(name: name)
        if let created = audioEngine.playlists.last {
            var allSongs: [Song] = []
            if let cur = audioEngine.currentSong { allSongs.append(cur) }
            allSongs.append(contentsOf: audioEngine.upNextQueue)
            audioEngine.addSongs(allSongs, to: created.id)
            showToast(""\(name)" listesi kaydedildi (\(allSongs.count) şarkı)")
        }
    }
}

// MARK: - 3. Tam Ekran Etkileşimli Şarkı Sözü + Instagram Story Söz Kartı

struct FullScreenLyricsSheet: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @Environment(\.dismiss) private var dismiss

    @State private var selectedLineIDs: Set<UUID> = []
    @State private var isSelectionMode: Bool = false
    @State private var quoteCardImage: UIImage? = nil
    @State private var showShareCard: Bool = false

    private var activeIndex: Int? {
        let t = audioEngine.currentTime
        return audioEngine.lyrics.lastIndex(where: { $0.time <= t + 0.12 })
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(hex: audioEngine.ambientColorHex).opacity(0.65),
                        Color(red: 0.05, green: 0.06, blue: 0.10)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                if audioEngine.lyrics.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "quote.bubble")
                            .font(.system(size: 46))
                            .foregroundColor(.white.opacity(0.45))
                        Text("Bu parça için senkronize şarkı sözü bulunamadı.")
                            .font(.headline)
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                        Text("StüdyoMod'da söz ekleyip LRC zamanlamasını kilitleyebilirsin.")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.65))
                            .multilineTextAlignment(.center)
                    }
                    .padding(30)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 18) {
                                ForEach(Array(audioEngine.lyrics.enumerated()), id: \.element.id) { idx, line in
                                    let isActive = (idx == activeIndex)
                                    let isSelected = selectedLineIDs.contains(line.id)

                                    HStack(alignment: .top, spacing: 10) {
                                        if isSelectionMode {
                                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                .foregroundColor(isSelected ? AppColors.studioAccent : .white.opacity(0.45))
                                                .font(.system(size: 20))
                                                .padding(.top, 4)
                                        }

                                        Text(line.text)
                                            .font(.system(size: isActive ? 25 : 20, weight: isActive ? .heavy : .semibold))
                                            .foregroundColor(isActive ? .white : (isSelected ? AppColors.studioAccent : .white.opacity(0.48)))
                                            .multilineTextAlignment(.leading)
                                            .animation(.easeOut(duration: 0.2), value: isActive)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, isSelected ? 10 : 0)
                                    .background(
                                        isSelected
                                            ? RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.12))
                                            : RoundedRectangle(cornerRadius: 12).fill(Color.clear)
                                    )
                                    .id(line.id)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        if isSelectionMode {
                                            if isSelected {
                                                selectedLineIDs.remove(line.id)
                                            } else if selectedLineIDs.count < 4 {
                                                selectedLineIDs.insert(line.id)
                                            }
                                        } else {
                                            audioEngine.seek(to: line.time)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 22)
                            .padding(.vertical, 28)
                        }
                        .onChange(of: activeIndex) { newIdx in
                            guard !isSelectionMode,
                                  let i = newIdx,
                                  i < audioEngine.lyrics.count else { return }
                            withAnimation(.easeInOut(duration: 0.35)) {
                                proxy.scrollTo(audioEngine.lyrics[i].id, anchor: .center)
                            }
                        }
                    }
                }
            }
            .navigationTitle(audioEngine.currentSong?.title ?? "Şarkı Sözleri")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { ScreenAwakeManager.shared.acquire(reason: "fullscreen_lyrics") }
            .onDisappear { ScreenAwakeManager.shared.release(reason: "fullscreen_lyrics") }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !audioEngine.lyrics.isEmpty {
                        Button(isSelectionMode ? "İptal" : "Söz Kartı") {
                            withAnimation {
                                isSelectionMode.toggle()
                                if !isSelectionMode { selectedLineIDs.removeAll() }
                            }
                        }
                        .foregroundColor(AppColors.studioAccent)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if isSelectionMode && !selectedLineIDs.isEmpty {
                        Button("Paylaş (\(selectedLineIDs.count))") {
                            let picked = audioEngine.lyrics
                                .filter { selectedLineIDs.contains($0.id) }
                                .map { $0.text }
                            quoteCardImage = renderLyricQuoteCard(
                                lines: picked,
                                title: audioEngine.currentSong?.title ?? "ProStüdyo",
                                artist: audioEngine.currentSong?.artist ?? "",
                                artwork: audioEngine.currentArtwork
                            )
                            showShareCard = true
                        }
                        .fontWeight(.bold)
                        .foregroundColor(.cyan)
                    } else {
                        Button("Kapat") { dismiss() }
                            .foregroundColor(.white)
                    }
                }
            }
            .sheet(isPresented: $showShareCard) {
                if let img = quoteCardImage {
                    ShareSheet(items: [img])
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func renderLyricQuoteCard(lines: [String], title: String, artist: String, artwork: UIImage?) -> UIImage {
        let size = CGSize(width: 1080, height: 1350)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let cs = CGColorSpaceCreateDeviceRGB()
            let colors = [
                UIColor(red: 0.08, green: 0.06, blue: 0.16, alpha: 1).cgColor,
                UIColor(red: 0.04, green: 0.05, blue: 0.09, alpha: 1).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }

            // Kapak
            let cover = artwork ?? AppIconArtworkLoader.appIconImage
            if let img = cover {
                let rect = CGRect(x: 90, y: 110, width: 140, height: 140)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 24)
                cg.saveGState()
                path.addClip()
                img.draw(in: rect)
                cg.restoreGState()
            }

            let titleAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 40, weight: .bold),
                .foregroundColor: UIColor.white
            ]
            (title as NSString).draw(in: CGRect(x: 260, y: 128, width: 730, height: 55), withAttributes: titleAttr)

            let artistAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 28, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.70)
            ]
            (artist as NSString).draw(in: CGRect(x: 260, y: 186, width: 730, height: 42), withAttributes: artistAttr)

            let quoteText = lines.joined(separator: "\n\n")
            let quoteAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 56, weight: .heavy),
                .foregroundColor: UIColor.white
            ]
            (quoteText as NSString).draw(in: CGRect(x: 90, y: 340, width: 900, height: 780), withAttributes: quoteAttr)

            let footAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 24, weight: .bold),
                .foregroundColor: UIColor(red: 0.98, green: 0.68, blue: 0.24, alpha: 1)
            ]
            ("PRO STÜDYO • SÖZ KARTI" as NSString).draw(in: CGRect(x: 90, y: 1220, width: 900, height: 40), withAttributes: footAttr)
        }
    }
}

// MARK: - 4. ID3 Etiket & Kapak Düzenleyici (Sıfır-Kopya Güvenli)

struct SongMetadataEditorSheet: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @Environment(\.dismiss) private var dismiss

    let song: Song

    @State private var titleText: String = ""
    @State private var artistText: String = ""
    @State private var categoryText: String = "Şarkılar"
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var customImage: UIImage? = nil

    private let categories = ["Şarkılar", "Beat", "Demo", "Web Akışı"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Kapak Görseli") {
                    HStack(spacing: 16) {
                        Group {
                            if let img = customImage ?? audioEngine.loadCustomArtwork(for: song) ?? AppIconArtworkLoader.appIconImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            } else {
                                Color.gray.opacity(0.25)
                            }
                        }
                        .frame(width: 78, height: 78)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        VStack(alignment: .leading, spacing: 8) {
                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                Label("Galeriden Kapak Seç", systemImage: "photo.on.rectangle")
                                    .font(.subheadline.weight(.bold))
                            }
                            Text("Orijinal ses dosyası kopyalanmaz; kapak güvenli önbellekte eşleştirilir.")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section("Şarkı Bilgileri") {
                    TextField("Şarkı Adı", text: $titleText)
                    TextField("Sanatçı", text: $artistText)
                    Picker("Kategori", selection: $categoryText) {
                        ForEach(categories, id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }
                }
            }
            .navigationTitle("Etiket & Kapak Düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        audioEngine.updateSongMetadata(
                            songId: song.id,
                            title: titleText,
                            artist: artistText,
                            category: categoryText,
                            customArtwork: customImage
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear {
                titleText = song.title
                artistText = song.artist
                categoryText = categories.contains(song.folderCategory) ? song.folderCategory : "Şarkılar"
            }
            .onChange(of: selectedPhotoItem) { newItem in
                guard let newItem = newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        await MainActor.run {
                            self.customImage = img
                        }
                    }
                }
            }
        }
    }
}


// MARK: - 5. Şimdi Çalıyor Ekranından Hızlı Çalma Listeleri Erişimi

struct NowPlayingPlaylistsSheet: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @Environment(\.dismiss) private var dismiss

    @State private var expandedPlaylistID: UUID? = nil
    @State private var newPlaylistName: String = ""
    @State private var showCreateBar: Bool = false

    private var favoriteSongs: [Song] {
        audioEngine.songs.filter { audioEngine.isFavorite($0) }
    }

    private func playTrackList(_ list: [Song]) {
        guard let first = list.first else { return }
        audioEngine.clearQueue()
        audioEngine.playSong(first)
        for nextSong in list.dropFirst() {
            audioEngine.addToQueue(nextSong)
        }
        dismiss()
    }

    var body: some View {
        ZStack {
            design.bg.ignoresSafeArea()
            RadialGradient(
                colors: [design.accent.opacity(0.16), design.cyan.opacity(0.05), Color.clear],
                center: .top,
                startRadius: 10,
                endRadius: 340
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Üst Başlık Çubuğu
                HStack(spacing: 12) {
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            showCreateBar.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: showCreateBar ? "minus" : "plus")
                                .font(.system(size: 11, weight: .bold))
                            Text("Yeni Liste")
                                .font(design.font(12, weight: .bold))
                        }
                        .foregroundColor(.black)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(design.studio, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    VStack(spacing: 1) {
                        Text("Çalma Listeleri")
                            .font(design.font(15, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        Text("\(audioEngine.playlists.count) liste · \(favoriteSongs.count) favori")
                            .font(design.font(10.5))
                            .foregroundColor(design.textSecondary)
                    }

                    Spacer()

                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(design.elevated))
                            .overlay(Circle().stroke(design.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)

                if showCreateBar {
                    HStack(spacing: 8) {
                        TextField("Yeni çalma listesi adı...", text: $newPlaylistName)
                            .font(design.font(13))
                            .foregroundColor(design.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(design.elevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                        Button {
                            let clean = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !clean.isEmpty else { return }
                            audioEngine.createPlaylist(name: clean)
                            if let cur = audioEngine.currentSong,
                               let created = audioEngine.playlists.last(where: { $0.name == clean }) {
                                audioEngine.addSong(cur, to: created.id)
                            }
                            newPlaylistName = ""
                            withAnimation { showCreateBar = false }
                        } label: {
                            Text("Oluştur")
                                .font(design.font(12, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(design.cyan, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        // Favoriler Hızlı Kartı
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(LinearGradient(colors: [Color.pink, Color.orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 46, height: 46)
                                Image(systemName: "heart.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.white)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Favorilerim")
                                    .font(design.font(14, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                Text("\(favoriteSongs.count) parça")
                                    .font(design.font(11.5))
                                    .foregroundColor(design.textSecondary)
                            }

                            Spacer()

                            if let cur = audioEngine.currentSong {
                                let fav = audioEngine.isFavorite(cur)
                                Button {
                                    audioEngine.toggleFavorite(cur)
                                } label: {
                                    Image(systemName: fav ? "heart.fill" : "heart")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(fav ? .pink : design.textSecondary)
                                        .frame(width: 34, height: 34)
                                        .background(design.elevated, in: Circle())
                                }
                                .buttonStyle(.plain)
                            }

                            if !favoriteSongs.isEmpty {
                                Button {
                                    playTrackList(favoriteSongs)
                                } label: {
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(.black)
                                        .frame(width: 34, height: 34)
                                        .background(design.studio, in: Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(13)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(design.surface)
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.pink.opacity(0.28), lineWidth: 1))
                        )

                        // Kullanıcı Çalma Listeleri
                        if audioEngine.playlists.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "music.note.list")
                                    .font(.system(size: 28))
                                    .foregroundColor(design.textSecondary)
                                Text("Henüz özel çalma listen yok")
                                    .font(design.font(13.5, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                Text("Yukarıdaki 'Yeni Liste' butonundan hemen oluşturup çalan şarkıyı ekleyebilirsin.")
                                    .font(design.font(11.5))
                                    .foregroundColor(design.textSecondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(24)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                        } else {
                            ForEach(audioEngine.playlists) { playlist in
                                let tracks = audioEngine.songsInPlaylist(playlist)
                                let isExpanded = expandedPlaylistID == playlist.id
                                let containsCurrent = audioEngine.currentSong.map { playlist.songFileNames.contains($0.fileName) } ?? false

                                VStack(spacing: 0) {
                                    HStack(spacing: 12) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(Color(hex: playlist.colorHex).opacity(0.24))
                                                .frame(width: 46, height: 46)
                                            Text(playlist.icon)
                                                .font(.system(size: 20))
                                        }

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(playlist.name)
                                                .font(design.font(14, weight: .bold))
                                                .foregroundColor(design.textPrimary)
                                                .lineLimit(1)
                                            Text("\(tracks.count) parça")
                                                .font(design.font(11.5))
                                                .foregroundColor(design.textSecondary)
                                        }

                                        Spacer(minLength: 4)

                                        if let cur = audioEngine.currentSong {
                                            Button {
                                                if !containsCurrent {
                                                    audioEngine.addSong(cur, to: playlist.id)
                                                }
                                            } label: {
                                                Image(systemName: containsCurrent ? "checkmark.circle.fill" : "plus.circle")
                                                    .font(.system(size: 18, weight: .semibold))
                                                    .foregroundColor(containsCurrent ? .green : design.cyan)
                                            }
                                            .buttonStyle(.plain)
                                        }

                                        if !tracks.isEmpty {
                                            Button {
                                                playTrackList(tracks)
                                            } label: {
                                                Image(systemName: "play.fill")
                                                    .font(.system(size: 12, weight: .bold))
                                                    .foregroundColor(.black)
                                                    .frame(width: 32, height: 32)
                                                    .background(design.studio, in: Circle())
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            expandedPlaylistID = isExpanded ? nil : playlist.id
                                        }
                                    }

                                    if isExpanded && !tracks.isEmpty {
                                        Divider()
                                            .background(design.border)
                                            .padding(.vertical, 8)

                                        VStack(spacing: 6) {
                                            ForEach(tracks) { song in
                                                HStack(spacing: 9) {
                                                    SongArtworkThumbnailView(
                                                        song: song,
                                                        isCurrent: audioEngine.currentSong?.id == song.id,
                                                        isPlaying: audioEngine.currentSong?.id == song.id && audioEngine.isPlaying,
                                                        cornerRadius: 7
                                                    )
                                                    .frame(width: 34, height: 34)
                                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                                                    VStack(alignment: .leading, spacing: 1) {
                                                        Text(song.title)
                                                            .font(design.font(12.5, weight: .semibold))
                                                            .foregroundColor(audioEngine.currentSong?.id == song.id ? design.studio : design.textPrimary)
                                                            .lineLimit(1)
                                                        Text(song.artist)
                                                            .font(design.font(10.5))
                                                            .foregroundColor(design.textSecondary)
                                                            .lineLimit(1)
                                                    }
                                                    Spacer()
                                                    Image(systemName: "play.circle.fill")
                                                        .font(.system(size: 18))
                                                        .foregroundColor(design.cyan)
                                                }
                                                .contentShape(Rectangle())
                                                .onTapGesture {
                                                    audioEngine.playSong(song)
                                                    dismiss()
                                                }
                                            }
                                        }
                                    }
                                }
                                .padding(13)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(design.surface)
                                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(design.border, lineWidth: 1))
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 26)
                }
            }
        }
    }
}
