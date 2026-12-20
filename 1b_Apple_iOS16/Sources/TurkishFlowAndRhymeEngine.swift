import SwiftUI

// MARK: - Sütun 2: Türkçe Akış (Flow), Renkli Kafiye Haritası, Hece Isı Haritası & Çevrimdışı Kafiye Sözlüğü

enum FlowHeatLevel: String {
    case relaxed = "Rahat"
    case pocket = "Tam Cep"
    case dense = "Sıkışık"
    case breathless = "Nefes Kesici"

    var color: Color {
        switch self {
        case .relaxed: return .green
        case .pocket: return .cyan
        case .dense: return .orange
        case .breathless: return .red
        }
    }
}

struct AnalyzedLyricLine: Identifiable {
    let id = UUID()
    let originalText: String
    let syllableCount: Int
    let heat: FlowHeatLevel
    let rhymeTail: String
    let rhymeGroupIndex: Int?   // nil if unique
    let suggestedWithBreath: String
}

final class TurkishFlowAnalyzer {
    static let shared = TurkishFlowAnalyzer()

    private let vowels: Set<Character> = Set("aeıioöuüAEIİOÖUÜ")

    // Çevrimdışı Türkçe Kafiye Sözlüğü (Melankolik Rap, Cloud Rap & Şarkı Sözü Odaklı)
    private let offlineRhymeBank: [String: [String]] = [
        "an": ["zaman", "duman", "yalan", "kalan", "fırtına", "liman", "pişman", "isyan", "hüsran", "talan", "meydan", "kan"],
        "ar": ["duvar", "sokaklar", "yağar", "karar", "zarar", "bahar", "rüzgar", "sızlar", "yanar", "ağlar", "bakışlar", "yar"],
        "im": ["benim", "sesim", "nefesim", "derdim", "elim", "dilim", "evim", "gecelerim", "izim", "sözüm", "kederim"],
        "er": ["geceler", "gözler", "sözler", "izler", "düşer", "biter", "geçer", "yeter", "beter", "seher", "kader", "haber"],
        "ak": ["uzak", "tuzak", "soğuk", "sokak", "bırak", "çorak", "merak", "ıslak", "parlak", "korkak", "yaprak", "ocak"],
        "iz": ["sessiz", "kimsesiz", "iz", "deniz", "temiz", "biz", "dipsiz", "çaresiz", "yönsüz", "sözsüz", "gündüz"],
        "un": ["yorgun", "durgun", "vurgum", "susgun", "düşkün", "uzun", "hüzün", "günün", "sonun", "yolun", "oyun"],
        "ol": ["yol", "sol", "dol", "bol", "kol", "rol", "kaybol", "savrul", "kurtul"],
        "at": ["hayat", "saat", "rahat", "kat", "kanat", "fırat", "inad", "murat", "fırsat", "berbat"],
        "ek": ["tek", "gerçek", "emek", "yürek", "çiçek", "dilek", "bilek", "gerek", "örnek", "soğuk"],
        "in": ["derin", "serin", "senin", "benin", "yarın", "kalbin", "sessizliğin", "gecenin", "için", "kesin"],
        "or": ["zor", "kor", "mor", "sor", "yor", "yağıyor", "akıyor", "yanıyor", "bitiyor", "dönüyor"]
    ]

    func countSyllables(_ text: String) -> Int {
        let stripped = text.replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression)
        return stripped.filter { vowels.contains($0) }.count
    }

    func extractRhymeTail(_ line: String) -> String {
        let clean = line
            .replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression)
            .lowercased(with: Locale(identifier: "tr_TR"))
            .components(separatedBy: CharacterSet.letters.inverted)
            .filter { !$0.isEmpty }
            .last ?? ""
        guard clean.count >= 2 else { return clean }
        return String(clean.suffix(min(3, clean.count)))
    }

    func analyze(lyrics: String, bpm: Int) -> [AnalyzedLyricLine] {
        let rawLines = lyrics.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // BPM'e göre 1 bar/2 bar ideal hece sınırı
        let idealMax = bpm <= 85 ? 11 : (bpm <= 98 ? 13 : (bpm <= 115 ? 15 : 17))
        let tails = rawLines.map { extractRhymeTail($0) }

        // Son 2 harfe göre kafiye grupları oluştur
        var suffixCounts: [String: Int] = [:]
        for t in tails where t.count >= 2 {
            let key = String(t.suffix(2))
            suffixCounts[key, default: 0] += 1
        }
        let sharedSuffixes = suffixCounts.filter { $0.value >= 2 }.keys.sorted()
        var groupMap: [String: Int] = [:]
        for (idx, sfx) in sharedSuffixes.enumerated() {
            groupMap[sfx] = idx
        }

        return zip(rawLines, tails).map { line, tail in
            let isTag = line.hasPrefix("[") && line.hasSuffix("]")
            let syl = isTag ? 0 : countSyllables(line)
            let heat: FlowHeatLevel
            if isTag || syl <= max(4, idealMax - 5) {
                heat = .relaxed
            } else if syl <= idealMax {
                heat = .pocket
            } else if syl <= idealMax + 4 {
                heat = .dense
            } else {
                heat = .breathless
            }

            let sfx2 = tail.count >= 2 ? String(tail.suffix(2)) : ""
            let group = isTag ? nil : groupMap[sfx2]
            let breathLine = insertBreathSuggestion(line: line, syllables: syl, idealMax: idealMax)

            return AnalyzedLyricLine(
                originalText: line,
                syllableCount: syl,
                heat: heat,
                rhymeTail: tail,
                rhymeGroupIndex: group,
                suggestedWithBreath: breathLine
            )
        }
    }

    func insertBreathSuggestion(line: String, syllables: Int, idealMax: Int) -> String {
        guard syllables > idealMax, !line.contains("/") else { return line }
        let words = line.split(separator: " ")
        guard words.count >= 4 else { return line }
        let mid = words.count / 2
        return words[0..<mid].joined(separator: " ") + " / " + words[mid...].joined(separator: " ")
    }

    func rhymeSuggestions(for word: String) -> [String] {
        let clean = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "tr_TR"))
        guard clean.count >= 2 else { return [] }
        let tail2 = String(clean.suffix(2))
        if let direct = offlineRhymeBank[tail2] {
            return direct.filter { $0 != clean }
        }
        // Son ünlü + ünsüz benzerliği
        let allWords = offlineRhymeBank.values.flatMap { $0 }
        let tail1 = String(clean.suffix(1))
        return Array(Set(allWords.filter { $0.hasSuffix(tail2) || ($0.hasSuffix(tail1) && $0 != clean) })).sorted().prefix(16).map { $0 }
    }
}

struct TurkishFlowWorkshopView: View {
    @EnvironmentObject var design: DesignStore
    @Binding var lyricsText: String
    let bpm: Int

    @State private var rhymeQuery: String = ""
    @State private var rhymeResults: [String] = []
    @State private var showBreathAppliedToast: Bool = false

    private let rhymeColors: [Color] = [.cyan, .orange, .purple, .pink, .green, .yellow]

    var body: some View {
        let analyzed = TurkishFlowAnalyzer.shared.analyze(lyrics: lyricsText, bpm: bpm)

        VStack(alignment: .leading, spacing: 12) {
            // Üst Özet + Nefes İşareti Ekle
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Türkçe Akış & Kafiye Haritası")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(design.textPrimary)
                    Text("Hedef Tempo: \(bpm) BPM · Renkli Kafiye + Hece Isı Haritası")
                        .font(.caption2)
                        .foregroundColor(design.textSecondary)
                }
                Spacer()
                Button {
                    let updated = analyzed.map { $0.suggestedWithBreath }.joined(separator: "\n")
                    if !updated.isEmpty {
                        lyricsText = updated
                        showBreathAppliedToast = true
                    }
                } label: {
                    Label("Nefes (/) Ekle", systemImage: "wind")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.cyan.opacity(0.22), in: Capsule())
                        .foregroundColor(.cyan)
                }
            }

            if showBreathAppliedToast {
                Text("Uzun satırlara otomatik nefes boşluğu (/) eklendi ✓")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.green)
            }

            // Satır Satır Kafiye & Isı Haritası
            if analyzed.isEmpty {
                Text("Analiz için yukarıdaki editöre şarkı sözü yaz.")
                    .font(.caption)
                    .foregroundColor(design.textSecondary)
                    .padding(10)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(analyzed) { row in
                        HStack(spacing: 8) {
                            // Hece + Isı rozeti
                            Text(row.syllableCount == 0 ? "TAG" : "\(row.syllableCount)h")
                                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                .frame(width: 34)
                                .padding(.vertical, 4)
                                .background(row.heat.color.opacity(0.22), in: RoundedRectangle(cornerRadius: 6))
                                .foregroundColor(row.heat.color)

                            Text(row.originalText)
                                .font(.caption)
                                .foregroundColor(design.textPrimary)
                                .lineLimit(2)

                            Spacer()

                            if let grp = row.rhymeGroupIndex {
                                let col = rhymeColors[grp % rhymeColors.count]
                                Text("-\(row.rhymeTail)")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(col.opacity(0.24), in: Capsule())
                                    .foregroundColor(col)
                            }
                        }
                        .padding(.vertical, 4)
                        .padding(.horizontal, 8)
                        .background(design.elevated, in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

            // Çevrimdışı Türkçe Kafiye Sözlüğü
            VStack(alignment: .leading, spacing: 8) {
                Label("Çevrimdışı Türkçe Kafiye Sözlüğü", systemImage: "book.closed.fill")
                    .font(.caption.weight(.bold))
                    .foregroundColor(AppColors.studioAccent)

                HStack {
                    TextField("Kelime yaz (ör: zaman, sokak, gece...)", text: $rhymeQuery)
                        .textInputAutocapitalization(.never)
                        .font(.caption)
                        .padding(8)
                        .background(design.elevated, in: RoundedRectangle(cornerRadius: 9))
                        .foregroundColor(design.textPrimary)
                    Button("Bul") {
                        rhymeResults = TurkishFlowAnalyzer.shared.rhymeSuggestions(for: rhymeQuery)
                    }
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppColors.studioAccent, in: RoundedRectangle(cornerRadius: 9))
                    .foregroundColor(.black)
                }

                if !rhymeResults.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(rhymeResults, id: \.self) { word in
                                Button {
                                    if lyricsText.isEmpty { lyricsText = word }
                                    else { lyricsText += " " + word }
                                } label: {
                                    Text(word)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.purple.opacity(0.25), in: Capsule())
                                        .foregroundColor(design.textPrimary)
                                }
                            }
                        }
                    }
                }
            }
            .padding(10)
            .background(design.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(design.border, lineWidth: 1))
        }
    }
}
