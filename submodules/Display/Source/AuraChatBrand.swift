// SPDX-License-Identifier: GPL-3.0-only
import UIKit

public enum AuraChatBrand {
    public static let accent = UIColor(red: 122.0 / 255, green: 153.0 / 255, blue: 1, alpha: 1)

    public static func capsule() -> UILabel {
        let label = UILabel()
        label.text = "AURAGRAM"
        label.textColor = .white
        label.backgroundColor = accent
        label.font = .systemFont(ofSize: 13, weight: .heavy)
        label.textAlignment = .center
        label.isUserInteractionEnabled = false
        label.layer.cornerRadius = 12
        label.clipsToBounds = true
        label.isAccessibilityElement = false
        label.accessibilityIdentifier = "auragram.chat.brand"
        return label
    }

    // Adapt the supplied A silhouette for small sizes. Preserve its open counter.
    public static func drawMark(in context: CGContext, size: CGSize, color: UIColor) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: size.width / 2, y: size.height / 2)
        let scale = min(size.width, size.height) / 34
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -11, y: -10)
        context.move(to: CGPoint(x: 0.4, y: 17.7))
        context.addLine(to: CGPoint(x: 7, y: 2.4))
        context.addCurve(to: CGPoint(x: 10.2, y: 0.4), control1: CGPoint(x: 7.6, y: 1), control2: CGPoint(x: 8.6, y: 0.4))
        context.addLine(to: CGPoint(x: 11.8, y: 0.4))
        context.addQuadCurve(to: CGPoint(x: 15, y: 2.4), control: CGPoint(x: 14.1, y: 0.4))
        context.addLine(to: CGPoint(x: 21.6, y: 17.7))
        context.addQuadCurve(to: CGPoint(x: 20.3, y: 19.8), control: CGPoint(x: 22.4, y: 19.8))
        context.addLine(to: CGPoint(x: 17, y: 19.8))
        context.addQuadCurve(to: CGPoint(x: 15.4, y: 18.7), control: CGPoint(x: 15.8, y: 19.8))
        context.addLine(to: CGPoint(x: 14.1, y: 15.5))
        context.addLine(to: CGPoint(x: 7.9, y: 15.5))
        context.addLine(to: CGPoint(x: 6.6, y: 18.7))
        context.addQuadCurve(to: CGPoint(x: 5, y: 19.8), control: CGPoint(x: 6.2, y: 19.8))
        context.addLine(to: CGPoint(x: 1.7, y: 19.8))
        context.addQuadCurve(to: CGPoint(x: 0.4, y: 17.7), control: CGPoint(x: -0.4, y: 19.8))
        context.closePath()
        context.move(to: CGPoint(x: 8.9, y: 11.3))
        context.addLine(to: CGPoint(x: 11, y: 6))
        context.addLine(to: CGPoint(x: 13.1, y: 11.3))
        context.closePath()
        context.setFillColor(color.cgColor)
        context.drawPath(using: .eoFill)
    }
}
