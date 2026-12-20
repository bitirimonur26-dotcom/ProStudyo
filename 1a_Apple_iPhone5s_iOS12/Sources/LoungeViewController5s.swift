import UIKit

final class LoungeViewController5s: UIViewController {
    private let cardView = UIView()
    private let titleLabel = UILabel()
    private let subLabel = UILabel()
    private let leftVU = AnalogVUMeterView5s(channel: "L", accent: UIColor(hex: "#FAAE3D"))
    private let rightVU = AnalogVUMeterView5s(channel: "R", accent: UIColor(hex: "#38CCEB"))
    private let timeLabel = UILabel()
    private let playBtn = UIButton(type: .system)
    private let pureBtn = UIButton(type: .system)
    private let closeBtn = UIButton(type: .system)
    private var displayLink: CADisplayLink?

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        applyTheme()
        NotificationCenter.default.addObserver(self, selector: #selector(refreshState), name: AudioEngine5s.stateChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: ThemeStore5s.didChangeNotification, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        UIApplication.shared.isIdleTimerDisabled = true
        AudioEngine5s.shared.setVUMonitoring(true)
        displayLink = CADisplayLink(target: self, selector: #selector(tick))
        displayLink?.preferredFramesPerSecond = 30
        displayLink?.add(to: .main, forMode: .common)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        UIApplication.shared.isIdleTimerDisabled = false
        AudioEngine5s.shared.setVUMonitoring(false)
        displayLink?.invalidate()
        displayLink = nil
    }

    private func setupUI() {
        cardView.layer.cornerRadius = 24
        cardView.layer.borderWidth = 1.4
        view.addSubview(cardView)

        titleLabel.font = UIFont.systemFont(ofSize: 20, weight: .black)
        subLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        timeLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        timeLabel.textAlignment = .center

        cardView.addSubview(titleLabel)
        cardView.addSubview(subLabel)
        cardView.addSubview(leftVU)
        cardView.addSubview(rightVU)
        cardView.addSubview(timeLabel)

        playBtn.setTitle("▶ / ❚❚", for: .normal)
        playBtn.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        playBtn.layer.cornerRadius = 22
        playBtn.addTarget(self, action: #selector(onPlay), for: .touchUpInside)
        view.addSubview(playBtn)

        pureBtn.setTitle("Saf Ses", for: .normal)
        pureBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        pureBtn.layer.cornerRadius = 16
        pureBtn.addTarget(self, action: #selector(onPure), for: .touchUpInside)
        view.addSubview(pureBtn)

        closeBtn.setTitle("Kapat", for: .normal)
        closeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        closeBtn.addTarget(self, action: #selector(onClose), for: .touchUpInside)
        view.addSubview(closeBtn)
        refreshState()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let safe = view.safeAreaLayoutGuide.layoutFrame
        closeBtn.frame = CGRect(x: safe.maxX - 72, y: safe.minY + 6, width: 60, height: 32)
        pureBtn.frame = CGRect(x: safe.minX + 12, y: safe.minY + 6, width: 84, height: 32)

        let cardY = safe.minY + 46
        let cardH = safe.height - 116
        cardView.frame = CGRect(x: safe.minX + 12, y: cardY, width: safe.width - 24, height: max(220, cardH))
        let cw = cardView.bounds.width
        let ch = cardView.bounds.height

        titleLabel.frame = CGRect(x: 16, y: 14, width: cw - 32, height: 26)
        subLabel.frame = CGRect(x: 16, y: 42, width: cw - 32, height: 18)
        let vuW = (cw - 42) / 2
        let vuH = max(100, ch - 112)
        leftVU.frame = CGRect(x: 16, y: 70, width: vuW, height: vuH)
        rightVU.frame = CGRect(x: 26 + vuW, y: 70, width: vuW, height: vuH)
        timeLabel.frame = CGRect(x: 16, y: ch - 30, width: cw - 32, height: 20)
        playBtn.frame = CGRect(x: safe.midX - 54, y: safe.maxY - 56, width: 108, height: 44)
    }

    @objc private func applyTheme() {
        let t = ThemeStore5s.shared.current
        view.backgroundColor = t.bg
        cardView.backgroundColor = t.surface
        cardView.layer.borderColor = t.cyan.withAlphaComponent(0.55).cgColor
        titleLabel.textColor = t.textPrimary
        subLabel.textColor = t.textSecondary
        timeLabel.textColor = t.textSecondary
        playBtn.backgroundColor = t.accent
        playBtn.setTitleColor(.white, for: .normal)
        pureBtn.backgroundColor = t.surface
        pureBtn.setTitleColor(t.cyan, for: .normal)
        closeBtn.setTitleColor(t.textPrimary, for: .normal)
        leftVU.applyTheme()
        rightVU.applyTheme()
    }

    @objc private func refreshState() {
        let eng = AudioEngine5s.shared
        titleLabel.text = (eng.currentSong?.title ?? "PARÇA SEÇİLMEDİ").uppercased()
        subLabel.text = "\(eng.currentSong?.artist ?? "ProStüdyo 5s") · Hi-Res · STUDIO"
        playBtn.setTitle(eng.isPlaying ? "❚❚ Duraklat" : "▶ Çal", for: .normal)
    }

    @objc private func tick() {
        let eng = AudioEngine5s.shared
        eng.updatePlaybackClock()
        leftVU.update(db: eng.isPlaying ? eng.vuLeftDB : -20)
        rightVU.update(db: eng.isPlaying ? eng.vuRightDB : -20)
        let rem = max(0, eng.duration - eng.currentTime)
        timeLabel.text = "\(AudioEngine5s.formatTime(eng.currentTime))   —   -\(AudioEngine5s.formatTime(rem))"
    }

    @objc private func onPlay() { AudioEngine5s.shared.togglePlayPause() }
    @objc private func onPure() { AudioEngine5s.shared.resetToPureStudioAudio() }
    @objc private func onClose() { dismiss(animated: true) }
}
