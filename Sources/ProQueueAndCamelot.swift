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

// MARK: - 2. Ayrı Çalma Listesi / Sıradaki Şarkılar (Up Next) Sayfası — Flagship Studio UI

struct PlaybackQueueSheet: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @Environment(\.dismiss) private var dismiss

    @State private var isEditingQueue: Bool = false
    @State private var searchQuery: String = ""
    @State private var libraryFilter: Int = 0 // 0: Tümü, 1: Favoriler

    private var queuedIDs: Set<UUID> {
        Set(audioEngine.upNextQueue.map { $0.id })
    }

    private var harmonicSuggestions: [CamelotHarmonicEngine.HarmonicSuggestion] {
        CamelotHarmonicEngine.shared.compatibleSuggestions(
            for: audioEngine.currentSong,
            allSongs: audioEngine.songs,
            notes: studioManager.notes
        ).filter { !queuedIDs.contains($0.song.id) }
    }

    private var filteredLibrarySongs: [Song] {
        let base = libraryFilter == 1
            ? audioEngine.songs.filter { audioEngine.isFavorite($0) }
            : audioEngine.songs
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.title.lowercased().contains(q) || $0.artist.lowercased().contains(q)
        }
    }

    private var repeatLabel: String {
        switch audioEngine.repeatMode {
        case .off: return "Tekrar Kapalı"
        case .one: return "Tek Parça"
        case .all: return "Tüm Liste"
        }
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
    }

    var body: some View {
        ZStack {
            // Derin Stüdyo Arka Plan + Yumuşak Üst Ortam Işığı
            design.bg.ignoresSafeArea()
            RadialGradient(
                colors: [design.studio.opacity(0.18), design.cyan.opacity(0.06), Color.clear],
                center: .top,
                startRadius: 10,
                endRadius: 360
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Özel Üst Başlık Çubuğu (Altı çizgisiz, modern kapsül butonlar)
                HStack(spacing: 12) {
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            isEditingQueue.toggle()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: isEditingQueue ? "checkmark" : "slider.horizontal.3")
                                .font(.system(size: 11, weight: .bold))
                            Text(isEditingQueue ? "Bitti" : "Düzenle")
                                .font(design.font(12.5, weight: .semibold))
                        }
                        .foregroundColor(isEditingQueue ? .black : design.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            Capsule().fill(isEditingQueue ? design.studio : design.elevated)
                        )
                        .overlay(
                            Capsule().stroke(Color.white.opacity(isEditingQueue ? 0 : 0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    VStack(spacing: 1) {
                        Text("Çalma Listesi & Kuyruk")
                            .font(design.font(15, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        Text("\(audioEngine.upNextQueue.count) sırada · \(audioEngine.songs.count) parça")
                            .font(design.font(10.5, weight: .medium))
                            .foregroundColor(design.textSecondary)
                    }

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(design.elevated))
                            .overlay(Circle().stroke(Color.white.opacity(0.08), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // 1. HERO: ŞU AN ÇALIYOR KARTI
                        if let current = audioEngine.currentSong {
                            nowPlayingHeroCard(song: current)
                        }

                        // 2. SIRADAKİ ŞARKILAR (UP NEXT)
                        upNextCard

                        // 3. CAMELOT HARMONİK & BPM UYUMLU ÖNERİLER
                        if !harmonicSuggestions.isEmpty {
                            camelotSuggestionsCard
                        }

                        // 4. KÜTÜPHANE AKIŞI (ARANABİLİR & FİLTRELENEBİLİR)
                        if !audioEngine.songs.isEmpty {
                            libraryFeedCard
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
            }
        }
    }

    // MARK: - 1. Hero Şu An Çalıyor Kartı

    private func nowPlayingHeroCard(song: Song) -> some View {
        let progress = audioEngine.duration > 0
            ? min(1.0, max(0.0, audioEngine.currentTime / audioEngine.duration))
            : 0.0

        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                Image(uiImage: audioEngine.currentArtwork ?? AppIconArtworkLoader.appIconImage ?? UIImage())
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 58, height: 58)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )
                    .shadow(color: design.studio.opacity(0.28), radius: 8, y: 3)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("ŞU AN ÇALIYOR")
                            .font(.system(size: 9.5, weight: .heavy))
                            .tracking(0.8)
                            .foregroundColor(design.studio)
                        if !audioEngine.formatBadge.isEmpty {
                            Text(audioEngine.formatBadge)
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(design.cyan)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(design.cyan.opacity(0.14), in: Capsule())
                        }
                    }
                    Text(song.title)
                        .font(design.font(15, weight: .bold))
                        .foregroundColor(design.textPrimary)
                        .lineLimit(1)
                    Text(song.artist)
                        .font(design.font(12))
                        .foregroundColor(design.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 8) {
                    Button {
                        audioEngine.togglePlayPause()
                    } label: {
                        Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(design.studio))
                            .shadow(color: design.studio.opacity(0.35), radius: 6, y: 2)
                    }
                    .buttonStyle(.plain)

                    Button {
                        audioEngine.nextTrack()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }

            // İnce Canlı İlerleme Çubuğu
            VStack(spacing: 4) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.10))
                            .frame(height: 4)
                        Capsule()
                            .fill(LinearGradient(colors: [design.studio, design.cyan], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(4, geo.size.width * progress), height: 4)
                    }
                }
                .frame(height: 4)

                HStack {
                    Text(AudioEngine.formatTime(audioEngine.currentTime))
                    Spacer()
                    Text("-\(AudioEngine.formatTime(max(0, audioEngine.duration - audioEngine.currentTime)))")
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(design.textSecondary)
            }

            // Hızlı Karıştır & Tekrarla Kontrol Çubuğu
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        audioEngine.isShuffle.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "shuffle")
                            .font(.system(size: 11, weight: .bold))
                        Text(audioEngine.isShuffle ? "Karıştır Açık" : "Karıştır")
                            .font(design.font(11.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .foregroundColor(audioEngine.isShuffle ? .black : design.textPrimary)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(audioEngine.isShuffle ? design.cyan : Color.white.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        cycleRepeatMode()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: repeatIcon)
                            .font(.system(size: 11, weight: .bold))
                        Text(repeatLabel)
                            .font(design.font(11.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .foregroundColor(audioEngine.repeatMode != .off ? .black : design.textPrimary)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(audioEngine.repeatMode != .off ? design.studio : Color.white.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(design.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(LinearGradient(colors: [design.studio.opacity(0.38), Color.white.opacity(0.07)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                )
        )
    }

    // MARK: - 2. Sıradaki Şarkılar (Up Next) Kartı

    private var upNextCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Sıradaki Şarkılar", systemImage: "text.line.first.and.arrowtriangle.forward")
                    .font(design.font(13, weight: .bold))
                    .foregroundColor(design.textPrimary)

                Text("\(audioEngine.upNextQueue.count)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(design.cyan)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(design.cyan.opacity(0.14), in: Capsule())

                Spacer()

                if !audioEngine.upNextQueue.isEmpty {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            audioEngine.shuffleQueue()
                        }
                    } label: {
                        Text("Karıştır")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.cyan)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(design.cyan.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            audioEngine.clearQueue()
                        }
                    } label: {
                        Text("Temizle")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(.red)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.red.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if audioEngine.upNextQueue.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(design.cyan.opacity(0.85))
                        .frame(width: 44, height: 44)
                        .background(design.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Kuyruk şu an boş")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        Text("Aşağıdaki Camelot önerilerinden veya kütüphaneden tek dokunuşla sıraya ekle.")
                            .font(design.font(11.5))
                            .foregroundColor(design.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    if !harmonicSuggestions.isEmpty {
                        Button {
                            withAnimation(.easeInOut(duration: 0.24)) {
                                for item in harmonicSuggestions.prefix(5) {
                                    audioEngine.addToQueue(item.song)
                                }
                            }
                        } label: {
                            Text("Akıllı Doldur")
                                .font(design.font(11, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(design.studio, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(audioEngine.upNextQueue.enumerated()), id: \.element.id) { idx, song in
                        HStack(spacing: 10) {
                            Text("\(idx + 1)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(design.textSecondary)
                                .frame(width: 18)

                            SongArtworkThumbnailView(
                                song: song,
                                isCurrent: false,
                                isPlaying: false,
                                cornerRadius: 8
                            )
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(song.title)
                                    .font(design.font(13, weight: .semibold))
                                    .foregroundColor(design.textPrimary)
                                    .lineLimit(1)
                                Text(song.artist)
                                    .font(design.font(11))
                                    .foregroundColor(design.textSecondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 4)

                            if isEditingQueue {
                                HStack(spacing: 6) {
                                    Button {
                                        guard idx > 0 else { return }
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            audioEngine.moveInQueue(from: IndexSet(integer: idx), to: idx - 1)
                                        }
                                    } label: {
                                        Image(systemName: "chevron.up")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(idx > 0 ? design.textPrimary : design.textSecondary.opacity(0.3))
                                            .frame(width: 26, height: 26)
                                            .background(Color.white.opacity(0.07), in: Circle())
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(idx == 0)

                                    Button {
                                        guard idx < audioEngine.upNextQueue.count - 1 else { return }
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            audioEngine.moveInQueue(from: IndexSet(integer: idx), to: idx + 2)
                                        }
                                    } label: {
                                        Image(systemName: "chevron.down")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(idx < audioEngine.upNextQueue.count - 1 ? design.textPrimary : design.textSecondary.opacity(0.3))
                                            .frame(width: 26, height: 26)
                                            .background(Color.white.opacity(0.07), in: Circle())
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(idx >= audioEngine.upNextQueue.count - 1)

                                    Button {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            audioEngine.removeFromQueue(songId: song.id)
                                        }
                                    } label: {
                                        Image(systemName: "trash.fill")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(.red)
                                            .frame(width: 26, height: 26)
                                            .background(Color.red.opacity(0.15), in: Circle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            } else {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        audioEngine.playSong(song)
                                        audioEngine.removeFromQueue(songId: song.id)
                                    }
                                } label: {
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(design.cyan)
                                        .frame(width: 30, height: 30)
                                        .background(design.cyan.opacity(0.14), in: Circle())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        audioEngine.removeFromQueue(songId: song.id)
                                    }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(design.textSecondary)
                                        .frame(width: 26, height: 26)
                                        .background(Color.white.opacity(0.06), in: Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 7)

                        if idx < audioEngine.upNextQueue.count - 1 {
                            Divider().background(Color.white.opacity(0.06))
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(design.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.07), lineWidth: 1)
                )
        )
    }

    // MARK: - 3. Camelot Harmonik & BPM Uyumlu Öneriler Kartı

    private var camelotSuggestionsCard: some View {
        let items = harmonicSuggestions
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.purple)
                    Text("Camelot Harmonik Öneriler")
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(design.textPrimary)
                }

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        for item in items {
                            audioEngine.addToQueue(item.song)
                        }
                    }
                } label: {
                    Text("Tümünü Ekle")
                        .font(design.font(11, weight: .bold))
                        .foregroundColor(design.studio)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(design.studio.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                    HStack(spacing: 10) {
                        ZStack(alignment: .bottomTrailing) {
                            SongArtworkThumbnailView(
                                song: item.song,
                                isCurrent: false,
                                isPlaying: false,
                                cornerRadius: 9
                            )
                            .frame(width: 42, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                            Text(item.camelotCode ?? "MIX")
                                .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1.5)
                                .background(
                                    LinearGradient(colors: [Color.purple, Color.indigo], startPoint: .leading, endPoint: .trailing),
                                    in: Capsule()
                                )
                                .offset(x: 3, y: 3)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.song.title)
                                .font(design.font(13, weight: .semibold))
                                .foregroundColor(design.textPrimary)
                                .lineLimit(1)
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(design.cyan)
                                    .frame(width: 5, height: 5)
                                Text(item.reasonBadge)
                                    .font(design.font(11, weight: .medium))
                                    .foregroundColor(design.cyan)
                                    .lineLimit(1)
                            }
                        }

                        Spacer(minLength: 4)

                        Button {
                            withAnimation(.easeInOut(duration: 0.22)) {
                                audioEngine.playNext(item.song)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Sıraya")
                                    .font(design.font(11.5, weight: .bold))
                            }
                            .foregroundColor(.black)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(design.studio, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 8)
                    .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .trailing).combined(with: .opacity)))

                    if idx < items.count - 1 {
                        Divider().background(Color.white.opacity(0.06))
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(design.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(LinearGradient(colors: [Color.purple.opacity(0.32), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                )
        )
    }

    // MARK: - 4. Kütüphane Akışı (Aranabilir & Filtrelenebilir) Kartı

    private var libraryFeedCard: some View {
        let songs = filteredLibrarySongs
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Kütüphane Akışı", systemImage: "music.quarternote.3")
                    .font(design.font(13, weight: .bold))
                    .foregroundColor(design.textPrimary)

                Text("\(songs.count)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(design.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.07), in: Capsule())

                Spacer()

                HStack(spacing: 4) {
                    filterChip(title: "Tümü", tag: 0)
                    filterChip(title: "Favoriler", tag: 1)
                }
            }

            // Hızlı Arama Çubuğu
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(design.textSecondary)
                TextField("Kütüphanede şarkı veya sanatçı ara...", text: $searchQuery)
                    .font(design.font(12.5))
                    .foregroundColor(design.textPrimary)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundColor(design.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            if songs.isEmpty {
                Text("Eşleşen şarkı bulunamadı.")
                    .font(design.font(12))
                    .foregroundColor(design.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(songs.prefix(60).enumerated()), id: \.element.id) { idx, song in
                        let isCur = audioEngine.currentSong?.id == song.id
                        let isQueued = queuedIDs.contains(song.id)

                        HStack(spacing: 10) {
                            SongArtworkThumbnailView(
                                song: song,
                                isCurrent: isCur,
                                isPlaying: isCur && audioEngine.isPlaying,
                                cornerRadius: 8
                            )
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(song.title)
                                    .font(design.font(13, weight: isCur ? .bold : .medium))
                                    .foregroundColor(isCur ? design.studio : design.textPrimary)
                                    .lineLimit(1)
                                Text(song.artist)
                                    .font(design.font(11))
                                    .foregroundColor(design.textSecondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 4)

                            if isQueued {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(.green)
                            } else {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        audioEngine.addToQueue(song)
                                    }
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundColor(design.cyan)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 7)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            audioEngine.playSong(song)
                        }

                        if idx < min(songs.count, 60) - 1 {
                            Divider().background(Color.white.opacity(0.06))
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(design.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.07), lineWidth: 1)
                )
        )
    }

    private func filterChip(title: String, tag: Int) -> some View {
        let active = libraryFilter == tag
        return Button {
            withAnimation(.easeInOut(duration: 0.16)) {
                libraryFilter = tag
            }
        } label: {
            Text(title)
                .font(design.font(10.5, weight: .bold))
                .foregroundColor(active ? .black : design.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(active ? design.cyan : Color.white.opacity(0.07), in: Capsule())
        }
        .buttonStyle(.plain)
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
                            .overlay(Circle().stroke(Color.white.opacity(0.08), lineWidth: 1))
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
                            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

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
                                        .background(Color.white.opacity(0.07), in: Circle())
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
                                            .background(Color.white.opacity(0.08))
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
                                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.07), lineWidth: 1))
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
