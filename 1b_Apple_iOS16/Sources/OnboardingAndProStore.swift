import SwiftUI
import MetricKit
import StoreKit
import UIKit

// MARK: - 7. İlk Açılış (Onboarding) Akışı — 3 Adımlı Hızlı Başlangıç

struct OnboardingFlowView: View {
    @EnvironmentObject var design: DesignStore
    @Environment(\.colorScheme) var scheme
    @Environment(\.dismiss) var dismiss

    var onConnectFolder: (() -> Void)? = nil
    var onComplete: (() -> Void)? = nil

    @State private var currentPage: Int = 0

    private struct OnboardingSlide: Identifiable {
        let id: Int
        let icon: String
        let accent: Color
        let badge: String
        let title: String
        let subtitle: String
        let highlights: [String]
    }

    private let slides: [OnboardingSlide] = [
        OnboardingSlide(
            id: 0,
            icon: "folder.badge.plus",
            accent: Color(red: 0.22, green: 0.80, blue: 0.92),
            badge: "ADIM 1 / 3 • SIFIR-KOPYA",
            title: "Klasörünü Bağla, Depolamadan Tasarruf Et",
            subtitle: "Müziklerini kopyalamadan doğrudan iPhone Dosyalar klasöründen okur. 1.000+ parçalık arşivler bile saniyeler içinde arka planda indekslenir.",
            highlights: [
                "MP3, WAV, FLAC, M4A, AIFF, OGG tam destek",
                "Çift kopya yok — telefon hafızan dolmaz",
                "Kapak görselleri ve ID3 etiketleri otomatik okunur"
            ]
        ),
        OnboardingSlide(
            id: 1,
            icon: "link.badge.plus",
            accent: Color(red: 0.96, green: 0.36, blue: 0.45),
            badge: "ADIM 2 / 3 • WEB & LRC",
            title: "Web Linkinden Çal, Sözleri Otomatik Oturt",
            subtitle: "Suno, Udio, MusicCreator AI veya doğrudan ses linklerini yapıştır; akıllı VAD zamanlayıcı şarkı sözlerini vokal girişine kilitlesin.",
            highlights: [
                "Tek yapıştırmayla anında akış & kütüphane kaydı",
                "Dinamik Ada canlı dalga formu + kilit ekranı kapağı",
                "Tek dokunuşla 9:16 Reels / TikTok / Shorts videosu"
            ]
        ),
        OnboardingSlide(
            id: 2,
            icon: "waveform.and.mic",
            accent: Color(red: 0.98, green: 0.68, blue: 0.24),
            badge: "ADIM 3 / 3 • STÜDYOMOD & PRO AI",
            title: "StüdyoMod ile Parçanı Profesyonel Seviyeye Taşı",
            subtitle: "BPM, tonalite, LUFS, vokal/beat ses ayırma ve Gemini 4 Neon destekli akıllı prompt mühendisliği cebinde.",
            highlights: [
                "Vokal / Enstrümantal canlı Stem Mikser",
                "Hece, diksiyon ve kafiye matrisi analizi",
                "API anahtarsız Pro AI abonelik veya kendi anahtarın"
            ]
        )
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.06, blue: 0.10),
                    Color(red: 0.08, green: 0.07, blue: 0.14),
                    Color(red: 0.04, green: 0.05, blue: 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform.circle.fill")
                            .foregroundColor(AppColors.studioAccent)
                        Text("PRO STÜDYO v5.6")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.75))
                    }
                    Spacer()
                    Button("Atla") {
                        finishOnboarding()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
                }
                .padding(.horizontal, 22)
                .padding(.top, 14)

                TabView(selection: $currentPage) {
                    ForEach(slides) { slide in
                        VStack(spacing: 18) {
                            Spacer(minLength: 6)

                            ZStack {
                                Circle()
                                    .fill(slide.accent.opacity(0.18))
                                    .frame(width: 112, height: 112)
                                Circle()
                                    .stroke(slide.accent.opacity(0.45), lineWidth: 1.5)
                                    .frame(width: 112, height: 112)
                                Image(systemName: slide.icon)
                                    .font(.system(size: 46, weight: .semibold))
                                    .foregroundColor(slide.accent)
                            }

                            Text(slide.badge)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(slide.accent)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(slide.accent.opacity(0.14), in: Capsule())

                            Text(slide.title)
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 20)

                            Text(slide.subtitle)
                                .font(.system(size: 14))
                                .foregroundColor(.white.opacity(0.74))
                                .multilineTextAlignment(.center)
                                .lineSpacing(3)
                                .padding(.horizontal, 24)

                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(slide.highlights, id: \.self) { item in
                                    HStack(spacing: 10) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 14))
                                            .foregroundColor(slide.accent)
                                        Text(item)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(.white.opacity(0.88))
                                        Spacer()
                                    }
                                }
                            }
                            .padding(16)
                            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
                            )
                            .padding(.horizontal, 22)

                            Spacer(minLength: 6)
                        }
                        .tag(slide.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // Sayfa göstergesi
                HStack(spacing: 8) {
                    ForEach(0..<slides.count, id: \.self) { idx in
                        Capsule()
                            .fill(idx == currentPage ? slides[currentPage].accent : Color.white.opacity(0.24))
                            .frame(width: idx == currentPage ? 26 : 8, height: 7)
                            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: currentPage)
                    }
                }

                // Alt aksiyon butonları
                VStack(spacing: 10) {
                    if currentPage == 0, let onConnectFolder = onConnectFolder {
                        Button {
                            finishOnboarding()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                onConnectFolder()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "folder.badge.plus")
                                Text("Şimdi Klasör / Dosya Bağla")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                            .foregroundColor(.white)
                        }
                    }

                    Button {
                        if currentPage < slides.count - 1 {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                currentPage += 1
                            }
                        } else {
                            finishOnboarding()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Text(currentPage < slides.count - 1 ? "Devam Et" : "ProStüdyo'ya Başla")
                                .font(.system(size: 16, weight: .bold))
                            Image(systemName: currentPage < slides.count - 1 ? "arrow.right" : "sparkles")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(slides[currentPage].accent, in: RoundedRectangle(cornerRadius: 16))
                        .foregroundColor(.black)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 24)
            }
        }
    }

    private func finishOnboarding() {
        UserDefaults.standard.set(true, forKey: "prostudyo_onboarding_done_v41")
        onComplete?()
        dismiss()
    }
}

// MARK: - 8. Gerçek Hata Analitiği & Performans Telemetrisi (MetricKit)

struct DiagnosticEventRecord: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let category: String   // "crash", "hang", "metric", "runtime"
    let title: String
    let detail: String
}

final class DiagnosticsTelemetryManager: NSObject, ObservableObject, MXMetricManagerSubscriber {
    static let shared = DiagnosticsTelemetryManager()

    @Published private(set) var records: [DiagnosticEventRecord] = []
    @Published private(set) var lastIndexDurationMs: Int = 0
    @Published private(set) var lastIndexedTrackCount: Int = 0

    private let fileName = "prostudyo_diagnostics_v41.json"
    private var isStarted = false

    private override init() {
        super.init()
        loadRecords()
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        MXMetricManager.shared.add(self)
        logRuntimeEvent(category: "runtime", title: "Oturum Başlatıldı", detail: "ProStüdyo v5.6 MetricKit tanılama dinleyicisi etkin.")
    }

    func recordIndexingPerformance(trackCount: Int, durationMs: Int) {
        DispatchQueue.main.async {
            self.lastIndexedTrackCount = trackCount
            self.lastIndexDurationMs = durationMs
        }
        logRuntimeEvent(
            category: "metric",
            title: "Kütüphane İndeksleme",
            detail: "\(trackCount) parça \(durationMs) ms içinde asenkron indekslendi."
        )
    }

    func logRuntimeEvent(category: String, title: String, detail: String) {
        let entry = DiagnosticEventRecord(
            id: UUID(),
            timestamp: Date(),
            category: category,
            title: title,
            detail: detail
        )
        DispatchQueue.main.async {
            self.records.insert(entry, at: 0)
            if self.records.count > 80 {
                self.records = Array(self.records.prefix(80))
            }
            self.saveRecords()
        }
    }

    func clearRecords() {
        DispatchQueue.main.async {
            self.records.removeAll()
            self.saveRecords()
        }
    }

    func exportJSONSummaryURL() -> URL? {
        guard let data = try? JSONEncoder().encode(records) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyo_Tanilama_Raporu.json")
        try? data.write(to: url, options: .atomic)
        return url
    }

    // MARK: MXMetricManagerSubscriber
    func didReceive(_ payloads: [MXMetricPayload]) {
        for payload in payloads {
            let begin = payload.timeStampBegin
            let end = payload.timeStampEnd
            let memPeak = payload.memoryMetrics?.peakMemoryUsage.value ?? 0
            let launchMs = payload.applicationLaunchMetrics?.histogrammedTimeToFirstDraw.bucketEnumerator.allObjects.count ?? 0
            logRuntimeEvent(
                category: "metric",
                title: "MetricKit Performans Özeti",
                detail: "Aralık: \(begin.formatted(date: .abbreviated, time: .shortened)) - \(end.formatted(date: .omitted, time: .shortened)) | Tepe Bellek: \(Int(memPeak)) KB | Açılış örnekleri: \(launchMs)"
            )
        }
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            let crashCount = payload.crashDiagnostics?.count ?? 0
            let hangCount = payload.hangDiagnostics?.count ?? 0
            let cpuCount = payload.cpuExceptionDiagnostics?.count ?? 0
            let summary = "Çökme: \(crashCount), Donma (Hang): \(hangCount), CPU İstisnası: \(cpuCount)"
            let category = crashCount > 0 ? "crash" : (hangCount > 0 ? "hang" : "metric")
            logRuntimeEvent(
                category: category,
                title: "MetricKit Sistem Tanılama Raporu",
                detail: summary
            )
        }
    }

    private func storageURL() -> URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent(fileName)
    }

    private func saveRecords() {
        guard let url = storageURL(), let data = try? JSONEncoder().encode(records) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func loadRecords() {
        guard let url = storageURL(),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([DiagnosticEventRecord].self, from: data) else { return }
        self.records = decoded
    }
}

struct DiagnosticsReportSheet: View {
    @ObservedObject private var telemetry = DiagnosticsTelemetryManager.shared
    @Environment(\.dismiss) var dismiss
    @State private var shareURL: URL? = nil
    @State private var showShare: Bool = false

    var body: some View {
        NavigationView {
            List {
                Section("Performans Özeti") {
                    HStack {
                        Label("Son İndeksleme", systemImage: "bolt.horizontal.fill")
                        Spacer()
                        Text("\(telemetry.lastIndexedTrackCount) parça • \(telemetry.lastIndexDurationMs) ms")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Label("MetricKit Dinleyici", systemImage: "waveform.path.ecg")
                        Spacer()
                        Text("Etkin")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.green)
                    }
                }

                Section("Kayıtlı Tanılama & Hata Olayları (\(telemetry.records.count))") {
                    if telemetry.records.isEmpty {
                        Text("Henüz kayıtlı çökme veya performans olayı yok.")
                            .foregroundColor(.secondary)
                            .font(.system(size: 13))
                    } else {
                        ForEach(telemetry.records) { rec in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(rec.title)
                                        .font(.system(size: 13, weight: .semibold))
                                    Spacer()
                                    Text(rec.timestamp.formatted(date: .omitted, time: .shortened))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(.secondary)
                                }
                                Text(rec.detail)
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section {
                    Button {
                        if let url = telemetry.exportJSONSummaryURL() {
                            shareURL = url
                            showShare = true
                        }
                    } label: {
                        Label("Tanılama Raporunu Dışa Aktar (JSON)", systemImage: "square.and.arrow.up")
                    }

                    Button(role: .destructive) {
                        telemetry.clearRecords()
                    } label: {
                        Label("Kayıtları Temizle", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Tanılama & Performans")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
            .sheet(isPresented: $showShare) {
                if let url = shareURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }
}

// MARK: - 9. Sürtünmesiz Pro AI Abonelik (StoreKit 2 + Backend Proxy Köprüsü)

@MainActor
final class ProSubscriptionManager: ObservableObject {
    static let shared = ProSubscriptionManager()

    static let monthlyProductID = "com.kisisel.prostudyo.pro.monthly"
    static let yearlyProductID = "com.kisisel.prostudyo.pro.yearly"

    @Published private(set) var products: [Product] = []
    @Published private(set) var isProSubscribed: Bool = false
    @Published private(set) var activeProductID: String? = nil
    @Published private(set) var isLoading: Bool = false
    @Published var statusMessage: String = ""

    /// API anahtarsız Pro AI backend proxy adresi (kendi Worker/Cloud Run sunucunla özelleştirilebilir)
    @Published var proxyEndpointURL: String {
        didSet {
            UserDefaults.standard.set(proxyEndpointURL.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "prostudyo_proxy_endpoint_v41")
        }
    }

    private var transactionListenerTask: Task<Void, Never>? = nil

    private init() {
        self.proxyEndpointURL = UserDefaults.standard.string(forKey: "prostudyo_proxy_endpoint_v41") ?? ""
        self.isProSubscribed = UserDefaults.standard.bool(forKey: "prostudyo_pro_entitlement_cached_v41")
        startTransactionListener()
        Task {
            await refreshEntitlements()
        }
    }

    deinit {
        transactionListenerTask?.cancel()
    }

    var hasConfiguredProxy: Bool {
        let trimmed = proxyEndpointURL.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.lowercased().hasPrefix("https://")
    }

    func loadProducts() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let fetched = try await Product.products(for: [Self.monthlyProductID, Self.yearlyProductID])
            self.products = fetched.sorted { $0.price < $1.price }
            if fetched.isEmpty {
                statusMessage = "App Store ürünleri şu an yüklenemedi (Sideload/Test ortamında kendi Gemini API anahtarını veya Pro Proxy sunucunu kullanabilirsin)."
            } else {
                statusMessage = ""
            }
        } catch {
            statusMessage = "StoreKit ürünleri alınamadı: \(error.localizedDescription)"
        }
    }

    func purchase(_ product: Product) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlements()
                    statusMessage = "Pro Stüdyo aboneliği etkinleştirildi!"
                } else {
                    statusMessage = "Satın alma doğrulaması başarısız."
                }
            case .userCancelled:
                statusMessage = "İşlem iptal edildi."
            case .pending:
                statusMessage = "Satın alma onay bekliyor."
            @unknown default:
                statusMessage = "Bilinmeyen satın alma durumu."
            }
        } catch {
            statusMessage = "Satın alma hatası: \(error.localizedDescription)"
        }
    }

    func restorePurchases() async {
        isLoading = true
        defer { isLoading = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            statusMessage = isProSubscribed ? "Pro aboneliğin geri yüklendi." : "Aktif bir abonelik bulunamadı."
        } catch {
            statusMessage = "Geri yükleme hatası: \(error.localizedDescription)"
        }
    }

    func refreshEntitlements() async {
        var activeID: String? = nil
        for await result in Transaction.currentEntitlements {
            if case .verified(let tx) = result,
               tx.revocationDate == nil,
               (tx.productID == Self.monthlyProductID || tx.productID == Self.yearlyProductID) {
                activeID = tx.productID
            }
        }
        self.activeProductID = activeID
        self.isProSubscribed = (activeID != nil)
        UserDefaults.standard.set(self.isProSubscribed, forKey: "prostudyo_pro_entitlement_cached_v41")
    }

    private func startTransactionListener() {
        transactionListenerTask = Task.detached { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let tx) = update {
                    await tx.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
    }
}

struct ProUpgradeSheet: View {
    @ObservedObject private var store = ProSubscriptionManager.shared
    @ObservedObject private var cloudAI = CloudGeminiAIEngine.shared
    @Environment(\.dismiss) var dismiss
    @State private var proxyDraft: String = ""

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 18) {
                    // Başlık Kartı
                    VStack(spacing: 10) {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 44))
                            .foregroundColor(AppColors.studioAccent)
                        Text("ProStüdyo AI Aboneliği")
                            .font(.system(size: 23, weight: .bold))
                        Text("API anahtarıyla uğraşmadan Gemini 4 Neon (HIGH Düşünme) prodüksiyon motorunu, otomatik LRC hizalamayı ve sınırsız Prompt Kartı üretimini aç.")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 8)

                    // Basic vs Pro Karşılaştırma
                    VStack(alignment: .leading, spacing: 10) {
                        Text("BASIC vs PRO")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.secondary)

                        comparisonRow(title: "Sıfır-Kopya Oynatıcı, DSP BPM/Ton, Stem Mikser", basic: true, pro: true)
                        comparisonRow(title: "9:16 Reels Videosu & Prompt Kartı Paylaşımı", basic: true, pro: true)
                        comparisonRow(title: "Gemini 4 Neon Akıllı Söz, Prompt & A/B Kıyas", basic: false, pro: true)
                        comparisonRow(title: "API Anahtarsız Otomatik Proxy Erişimi", basic: false, pro: true)
                    }
                    .padding(14)
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))

                    // Durum rozeti
                    if store.isProSubscribed || cloudAI.isConfigured {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundColor(.green)
                            Text(store.isProSubscribed ? "Pro Aboneliğin Aktif" : "Kendi Gemini API Anahtarınla Pro AI Aktif")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(Color.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    }

                    // StoreKit 2 Ürünleri
                    if !store.products.isEmpty {
                        VStack(spacing: 10) {
                            ForEach(store.products, id: \.id) { product in
                                Button {
                                    Task { await store.purchase(product) }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(product.displayName)
                                                .font(.system(size: 15, weight: .bold))
                                            Text(product.description)
                                                .font(.system(size: 12))
                                                .opacity(0.8)
                                        }
                                        Spacer()
                                        Text(product.displayPrice)
                                            .font(.system(size: 16, weight: .heavy))
                                    }
                                    .padding(14)
                                    .background(AppColors.studioAccent, in: RoundedRectangle(cornerRadius: 14))
                                    .foregroundColor(.black)
                                }
                                .disabled(store.isLoading)
                            }
                        }
                    }

                    // Gelişmiş / Kendi Proxy Sunucusu (API Anahtarsız Arka Uç Köprüsü)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("PRO AI PROXY SUNUCUSU (OPSİYONEL)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.secondary)
                        Text("Kendi Cloudflare Worker / Cloud Run Gemini proxy adresin varsa buraya girebilirsin; yoksa Ayarlar > Yapay Zeka sekmesinden kişisel API anahtarınla kullanabilirsin.")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        HStack {
                            TextField("https://prostudyo-ai-proxy.example.com/v1/generate", text: $proxyDraft)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.system(size: 12, design: .monospaced))
                                .padding(10)
                                .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
                            Button("Kaydet") {
                                store.proxyEndpointURL = proxyDraft
                                if store.hasConfiguredProxy {
                                    cloudAI.aiModeTier = .pro
                                }
                            }
                            .font(.system(size: 13, weight: .bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(AppColors.cyanGlow.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    .padding(14)
                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))

                    if !store.statusMessage.isEmpty {
                        Text(store.statusMessage)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    Button("Satın Almaları Geri Yükle") {
                        Task { await store.restorePurchases() }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AppColors.cyanGlow)
                    .padding(.bottom, 16)
                }
                .padding(.horizontal, 18)
            }
            .navigationTitle("Pro AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onAppear {
                proxyDraft = store.proxyEndpointURL
                Task { await store.loadProducts() }
            }
        }
    }

    private func comparisonRow(title: String, basic: Bool, pro: Bool) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 13))
            Spacer()
            Image(systemName: basic ? "checkmark.circle.fill" : "minus.circle")
                .foregroundColor(basic ? .green : .secondary.opacity(0.45))
            Image(systemName: pro ? "checkmark.circle.fill" : "minus.circle")
                .foregroundColor(pro ? AppColors.studioAccent : .secondary.opacity(0.45))
        }
    }
}
