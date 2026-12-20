import UIKit

final class AnalogVUMeterView5s: UIView {
    private let channelLabel = UILabel()
    private let dbReadout = UILabel()
    private let safeArcLayer = CAShapeLayer()
    private let redArcLayer = CAShapeLayer()
    private let needleLayer = CAShapeLayer()
    private var accentColor: UIColor = UIColor(hex: "#FAAE3D")
    private var currentDB: Float = -20.0

    init(channel: String, accent: UIColor) {
        self.accentColor = accent
        super.init(frame: .zero)
        layer.cornerRadius = 14
        layer.masksToBounds = true
        layer.borderWidth = 1

        safeArcLayer.fillColor = UIColor.clear.cgColor
        safeArcLayer.lineWidth = 3.5
        safeArcLayer.lineCap = .round
        layer.addSublayer(safeArcLayer)

        redArcLayer.fillColor = UIColor.clear.cgColor
        redArcLayer.strokeColor = UIColor(hex: "#F55C73").cgColor
        redArcLayer.lineWidth = 4.0
        redArcLayer.lineCap = .round
        layer.addSublayer(redArcLayer)

        needleLayer.fillColor = UIColor.clear.cgColor
        needleLayer.lineWidth = 2.6
        needleLayer.lineCap = .round
        layer.addSublayer(needleLayer)

        channelLabel.text = channel
        channelLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .heavy)
        addSubview(channelLabel)

        dbReadout.text = "-20.0"
        dbReadout.font = UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .bold)
        dbReadout.textAlignment = .right
        addSubview(dbReadout)

        applyTheme()
    }

    required init?(coder: NSCoder) { fatalError() }

    func applyTheme() {
        let t = ThemeStore5s.shared.current
        backgroundColor = t.isDark ? UIColor(red: 0.06, green: 0.075, blue: 0.10, alpha: 1) : UIColor(red: 0.94, green: 0.95, blue: 0.97, alpha: 1)
        layer.borderColor = t.border.cgColor
        safeArcLayer.strokeColor = accentColor.cgColor
        needleLayer.strokeColor = accentColor.cgColor
        channelLabel.textColor = t.textPrimary.withAlphaComponent(0.75)
        dbReadout.textColor = accentColor
    }

    func update(db: Float) {
        currentDB = min(3.0, max(-20.0, db))
        dbReadout.text = String(format: "%+.1f", currentDB)
        let isHot = currentDB >= 0
        needleLayer.strokeColor = (isHot ? UIColor(hex: "#F55C73") : accentColor).cgColor
        redrawNeedle()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        channelLabel.frame = CGRect(x: 10, y: bounds.height - 24, width: 24, height: 18)
        dbReadout.frame = CGRect(x: bounds.width - 58, y: bounds.height - 24, width: 48, height: 18)
        let pivot = CGPoint(x: bounds.midX, y: bounds.height * 1.04)
        let radius = min(bounds.width * 0.62, bounds.height * 0.80)
        let start = CGFloat((-90.0 - 44.0) * .pi / 180.0)
        let zeroDeg = -44.0 + pow((0.0 + 20.0) / 23.0, 1.32) * 88.0
        let zeroRad = CGFloat((-90.0 + zeroDeg) * .pi / 180.0)
        let end = CGFloat((-90.0 + 44.0) * .pi / 180.0)

        safeArcLayer.path = UIBezierPath(arcCenter: pivot, radius: radius, startAngle: start, endAngle: zeroRad, clockwise: true).cgPath
        redArcLayer.path = UIBezierPath(arcCenter: pivot, radius: radius, startAngle: zeroRad, endAngle: end, clockwise: true).cgPath
        redrawNeedle()
    }

    private func redrawNeedle() {
        let pivot = CGPoint(x: bounds.midX, y: bounds.height * 1.04)
        let radius = min(bounds.width * 0.62, bounds.height * 0.80) + 8
        let norm = pow((Double(currentDB) + 20.0) / 23.0, 1.32)
        let rad = (-90.0 - 44.0 + norm * 88.0) * .pi / 180.0
        let tip = CGPoint(x: pivot.x + CGFloat(cos(rad)) * radius, y: pivot.y + CGFloat(sin(rad)) * radius)
        let p = UIBezierPath()
        p.move(to: pivot)
        p.addLine(to: tip)
        needleLayer.path = p.cgPath
    }
}
