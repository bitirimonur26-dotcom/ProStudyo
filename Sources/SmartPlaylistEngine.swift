import Foundation
import SwiftUI

// MARK: - 3. Akıllı Otomatik Listeler (DSP BPM + Ton + StüdyoMod + Dinleme Geçmişi)

struct SmartAutoPlaylist: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let accentHex: String
    let songs: [Song]
}

final class SmartPlaylistEngine {
    static let shared = SmartPlaylistEngine()

    func generateSmartPlaylists(
        songs: [Song],
        notes: [StudioNote],
        favoriteFileNames: Set<String>,
        playCountProvider: (Song) -> Int
    ) -> [SmartAutoPlaylist] {
        guard !songs.isEmpty else { return [] }

        // Map linked notes for BPM / Key / Demo status
        var noteByFile: [String: StudioNote] = [:]
        for n in notes {
            if let fn = n.linkedSongFileName, !fn.isEmpty {
                noteByFile[fn] = n
            }
        }

        // 1. Gece Melankolisi (80-97 BPM or minor key or melancholic keywords)
        let nightSongs = songs.filter { song in
            if let n = noteByFile[song.fileName] {
                let bpmOk = (n.bpm ?? 92) <= 97
                let minorOk = n.musicalKey.lowercased().contains("min") || n.musicalKey.lowercased().contains("m")
                if bpmOk || minorOk { return true }
            }
            let lower = song.title.lowercased()
            return lower.contains("gece") || lower.contains("yalnız") || lower.contains("karanlık") || lower.contains("melankol") || lower.contains("yağmur") || lower.contains("sessiz")
        }

        // 2. Yarım Kalan Demolar (StüdyoMod'da notu veya uyarısı olanlar)
        let demoSongs = songs.filter { song in
            if let n = noteByFile[song.fileName] {
                return !n.content.isEmpty || !n.warnings.isEmpty
            }
            let lower = song.title.lowercased()
            return lower.contains("demo") || lower.contains("taslak") || lower.contains("v1") || lower.contains("v2") || lower.contains("beat")
        }

        // 3. En Çok Dinlenenler
        let topPlayed = songs
            .filter { playCountProvider($0) > 0 }
            .sorted { playCountProvider($0) > playCountProvider($1) }
            .prefix(25)

        // 4. Yüksek Enerji (104+ BPM)
        let highEnergy = songs.filter { song in
            if let n = noteByFile[song.fileName], let bpm = n.bpm, bpm >= 104 {
                return true
            }
            return false
        }

        // 5. Son Eklenenler (Son 7 gün)
        let weekAgo = Date().addingTimeInterval(-7 * 86400)
        let recent = songs
            .filter { $0.dateAdded >= weekAgo }
            .sorted { $0.dateAdded > $1.dateAdded }

        // 6. Favori Seçkisi
        let favSongs = songs.filter { favoriteFileNames.contains($0.fileName) }

        var result: [SmartAutoPlaylist] = []

        if !nightSongs.isEmpty {
            result.append(SmartAutoPlaylist(
                id: "smart_night_melancholy",
                title: "Gece Melankolisi",
                subtitle: "85–95 BPM · Minör · \(nightSongs.count) parça",
                icon: "moon.stars.fill",
                accentHex: "#7C3AED",
                songs: nightSongs
            ))
        }
        if !demoSongs.isEmpty {
            result.append(SmartAutoPlaylist(
                id: "smart_demos",
                title: "Yarım Kalan Demolar",
                subtitle: "StüdyoMod projeleri · \(demoSongs.count) parça",
                icon: "waveform.badge.plus",
                accentHex: "#F59E0B",
                songs: demoSongs
            ))
        }
        if !topPlayed.isEmpty {
            result.append(SmartAutoPlaylist(
                id: "smart_top_played",
                title: "En Çok Dinlenenler",
                subtitle: "Dinleme geçmişin · \(topPlayed.count) parça",
                icon: "flame.fill",
                accentHex: "#EF4444",
                songs: Array(topPlayed)
            ))
        }
        if !favSongs.isEmpty {
            result.append(SmartAutoPlaylist(
                id: "smart_favorites",
                title: "Favori Seçkisi",
                subtitle: "Beğendiklerin · \(favSongs.count) parça",
                icon: "heart.fill",
                accentHex: "#EC4899",
                songs: favSongs
            ))
        }
        if !highEnergy.isEmpty {
            result.append(SmartAutoPlaylist(
                id: "smart_high_energy",
                title: "Yüksek Enerji",
                subtitle: "105+ BPM · \(highEnergy.count) parça",
                icon: "bolt.fill",
                accentHex: "#06B6D4",
                songs: highEnergy
            ))
        }
        if !recent.isEmpty {
            result.append(SmartAutoPlaylist(
                id: "smart_recent",
                title: "Son Eklenenler",
                subtitle: "Son 7 gün · \(recent.count) parça",
                icon: "clock.arrow.circlepath",
                accentHex: "#10B981",
                songs: recent
            ))
        }

        return result
    }
}
