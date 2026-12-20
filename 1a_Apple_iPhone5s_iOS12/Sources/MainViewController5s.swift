import UIKit

final class MainViewController5s: UIViewController, UITableViewDataSource, UITableViewDelegate, UIDocumentPickerDelegate {
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let loungeBtn = UIButton(type: .system)
    private let themeBtn = UIButton(type: .system)
    private let syncBtn = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "ProStüdyo 5s"
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(onImportAudio))

        tableView.dataSource = self
        tableView.delegate = self
        tableView.separatorStyle = .none
        view.addSubview(tableView)

        loungeBtn.setTitle("Lounge VU", for: .normal)
        loungeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        loungeBtn.layer.cornerRadius = 14
        loungeBtn.addTarget(self, action: #selector(onOpenLounge), for: .touchUpInside)
        view.addSubview(loungeBtn)

        themeBtn.setTitle("Tema", for: .normal)
        themeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        themeBtn.layer.cornerRadius = 14
        themeBtn.addTarget(self, action: #selector(onCycleTheme), for: .touchUpInside)
        view.addSubview(themeBtn)

        syncBtn.setTitle("Profil", for: .normal)
        syncBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        syncBtn.layer.cornerRadius = 14
        syncBtn.addTarget(self, action: #selector(onProfileMenu), for: .touchUpInside)
        view.addSubview(syncBtn)

        applyTheme()
        NotificationCenter.default.addObserver(self, selector: #selector(reloadData), name: AudioEngine5s.stateChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: ThemeStore5s.didChangeNotification, object: nil)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let safe = view.safeAreaLayoutGuide.layoutFrame
        let barH: CGFloat = 56
        tableView.frame = CGRect(x: safe.minX, y: safe.minY, width: safe.width, height: safe.height - barH)
        let w = (safe.width - 40) / 3
        let y = safe.maxY - barH + 8
        loungeBtn.frame = CGRect(x: safe.minX + 12, y: y, width: w, height: 40)
        themeBtn.frame = CGRect(x: safe.minX + 20 + w, y: y, width: w, height: 40)
        syncBtn.frame = CGRect(x: safe.minX + 28 + w * 2, y: y, width: w, height: 40)
    }

    @objc private func applyTheme() {
        let t = ThemeStore5s.shared.current
        view.backgroundColor = t.bg
        tableView.backgroundColor = t.bg
        navigationController?.navigationBar.barTintColor = t.surface
        navigationController?.navigationBar.titleTextAttributes = [.foregroundColor: t.textPrimary]
        loungeBtn.backgroundColor = t.accent
        loungeBtn.setTitleColor(.white, for: .normal)
        themeBtn.backgroundColor = t.surface
        themeBtn.setTitleColor(t.studio, for: .normal)
        syncBtn.backgroundColor = t.surface
        syncBtn.setTitleColor(t.cyan, for: .normal)
        tableView.reloadData()
    }

    @objc private func reloadData() { tableView.reloadData() }

    @objc private func onOpenLounge() {
        let vc = LoungeViewController5s()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func onCycleTheme() {
        let all = ThemePreset5s.allCases
        let cur = all.firstIndex(of: ThemeStore5s.shared.current) ?? 0
        ThemeStore5s.shared.current = all[(cur + 1) % all.count]
    }

    @objc private func onImportAudio() {
        let picker = UIDocumentPickerViewController(documentTypes: ["public.audio"], in: .import)
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func onProfileMenu() {
        let ac = UIAlertController(title: "Ortak Profil (5s)", message: "Supabase veya çevrimdışı .prostudyo", preferredStyle: .actionSheet)
        ac.addAction(UIAlertAction(title: "Profili Dışa Aktar (.prostudyo)", style: .default) { _ in
            if let url = ProfileSync5s.shared.exportOfflineFile() {
                let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                self.present(share, animated: true)
            }
        })
        ac.addAction(UIAlertAction(title: "Buluttan Çek (Supabase)", style: .default) { _ in
            ProfileSync5s.shared.pullFromSupabase { msg in
                let alert = UIAlertController(title: "Supabase", message: msg, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "Tamam", style: .default))
                self.present(alert, animated: true)
            }
        })
        ac.addAction(UIAlertAction(title: "İptal", style: .cancel))
        present(ac, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        for u in urls { AudioEngine5s.shared.importFile(url: u) }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        AudioEngine5s.shared.songs.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "cell")
        let s = AudioEngine5s.shared.songs[indexPath.row]
        let t = ThemeStore5s.shared.current
        cell.backgroundColor = t.bg
        cell.textLabel?.text = s.title
        cell.textLabel?.textColor = t.textPrimary
        cell.detailTextLabel?.text = "\(s.artist) · \(AudioEngine5s.formatTime(s.duration))"
        cell.detailTextLabel?.textColor = t.textSecondary
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        AudioEngine5s.shared.playSong(AudioEngine5s.shared.songs[indexPath.row])
        onOpenLounge()
    }
}
