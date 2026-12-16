// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramPresentationData
#endif

enum AuraGramDestinationID: String, CaseIterable {
    case appearance
    case privacy
    case chats
    case media
    case tabBar
    case fonts
    case visual
    case badges
    case admin
    case advanced
}

struct AuraGramThemePalette {
    let backgroundTop: UIColor
    let backgroundBottom: UIColor
    let card: UIColor
    let cardElevated: UIColor
    let border: UIColor
    let separator: UIColor
    let primaryText: UIColor
    let secondaryText: UIColor
    let mutedText: UIColor
    let accent: UIColor
    let activeTile: UIColor
    let activeTileText: UIColor
    let mintTile: UIColor
    let mintTileText: UIColor
    let iconBadgeBackground: UIColor

    static func current() -> AuraGramThemePalette {
        let style = AuraGramAppearance.style
        let accent = AuraGramAppearance.effectiveAccent
        let surfaces = AuraRowStyle(style)
        let accentContrast = AuraRowStyle.contrastingTextColor(for: accent)
        switch style {
        case .liquidGlass:
            return AuraGramThemePalette(
                backgroundTop: surfaces.backgroundTop,
                backgroundBottom: surfaces.backgroundBottom,
                card: surfaces.card,
                cardElevated: UIColor(red: 0.110, green: 0.153, blue: 0.228, alpha: 0.92),
                border: UIColor(white: 1.0, alpha: 0.12),
                separator: surfaces.separator,
                primaryText: surfaces.primaryText,
                secondaryText: surfaces.secondaryText,
                mutedText: UIColor(red: 0.467, green: 0.525, blue: 0.624, alpha: 1),
                accent: accent,
                activeTile: accent,
                activeTileText: accentContrast,
                mintTile: accent.withAlphaComponent(0.22),
                mintTileText: UIColor.white,
                iconBadgeBackground: accent.withAlphaComponent(0.18)
            )
        case .material3:
            return AuraGramThemePalette(
                backgroundTop: surfaces.backgroundTop,
                backgroundBottom: surfaces.backgroundBottom,
                card: surfaces.card,
                cardElevated: UIColor(red: 0.141, green: 0.157, blue: 0.192, alpha: 1),
                border: UIColor(white: 1.0, alpha: 0.10),
                separator: surfaces.separator,
                primaryText: surfaces.primaryText,
                secondaryText: surfaces.secondaryText,
                mutedText: UIColor(red: 0.506, green: 0.533, blue: 0.596, alpha: 1),
                accent: accent,
                activeTile: accent,
                activeTileText: accentContrast,
                mintTile: accent.withAlphaComponent(0.20),
                mintTileText: UIColor.white,
                iconBadgeBackground: accent.withAlphaComponent(0.18)
            )
        case .nothing:
            return AuraGramThemePalette(
                backgroundTop: surfaces.backgroundTop,
                backgroundBottom: surfaces.backgroundBottom,
                card: surfaces.card,
                cardElevated: UIColor(red: 0.094, green: 0.094, blue: 0.106, alpha: 1),
                border: UIColor(white: 1.0, alpha: 0.18),
                separator: surfaces.separator,
                primaryText: surfaces.primaryText,
                secondaryText: surfaces.secondaryText,
                mutedText: UIColor(white: 0.48, alpha: 1),
                accent: accent,
                activeTile: accent,
                activeTileText: accentContrast,
                mintTile: UIColor(white: 0.14, alpha: 1),
                mintTileText: UIColor.white,
                iconBadgeBackground: accent.withAlphaComponent(0.20)
            )
        }
    }
}

enum AuraGramUI {
    static func font(_ size: CGFloat, weight: UIFont.Weight = .regular, monospaced: Bool = false) -> UIFont {
        AuraRowStyle.font(size, weight: weight, monospaced: monospaced)
    }

    static func label(_ text: String, size: CGFloat, weight: UIFont.Weight = .regular, color: UIColor, lines: Int = 0, align: NSTextAlignment = .left) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = self.font(size, weight: weight)
        label.textColor = color
        label.numberOfLines = lines
        label.textAlignment = align
        label.setContentCompressionResistancePriority(.required, for: .vertical)
        return label
    }

    static func iconImage(_ systemName: String, pointSize: CGFloat = 18, weight: UIImage.SymbolWeight = .semibold) -> UIImage? {
        let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        return UIImage(systemName: systemName, withConfiguration: config)?.withRenderingMode(.alwaysTemplate)
    }

    static func circleButton(systemName: String, palette: AuraGramThemePalette, accessibilityLabel: String) -> UIButton {
        let button = UIButton(type: .system)
        if AuraGramAppearance.style == .liquidGlass && !UIAccessibility.isReduceTransparencyEnabled {
            AuraOptions.glass(button,radius:20)
        } else {
            button.backgroundColor = palette.cardElevated
        }
        button.tintColor = palette.primaryText
        button.setImage(self.iconImage(systemName, pointSize: 16, weight: .bold), for: .normal)
        button.layer.cornerRadius = 20
        button.layer.cornerCurve = .continuous
        button.layer.borderWidth = 0.5
        button.layer.borderColor = palette.border.cgColor
        button.accessibilityLabel = accessibilityLabel
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 40),
            button.heightAnchor.constraint(equalToConstant: 40)
        ])
        return button
    }

    static func makeCard(palette: AuraGramThemePalette, radius: CGFloat = 22, background: UIColor? = nil) -> UIView {
        let view = UIView()
        view.backgroundColor = background ?? palette.card
        if background == nil && AuraGramAppearance.style == .liquidGlass && !UIAccessibility.isReduceTransparencyEnabled {
            view.backgroundColor = .clear
            AuraOptions.glass(view, radius: radius)
        }
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
        view.layer.borderWidth = 0.5
        view.layer.borderColor = palette.border.cgColor
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }
}

final class AuraGramBackdropView: UIView {
    private let gradient = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.layer.insertSublayer(self.gradient, at: 0)
        self.applyPalette(AuraGramThemePalette.current())
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func applyPalette(_ palette: AuraGramThemePalette) {
        self.gradient.colors = [palette.backgroundTop.cgColor, palette.backgroundBottom.cgColor]
        self.gradient.startPoint = CGPoint(x: 0.5, y: 0.0)
        self.gradient.endPoint = CGPoint(x: 0.5, y: 1.0)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.gradient.frame = self.bounds
    }
}

final class AuraGramSwitch: UIControl {
    private let track = UIView()
    private let thumb = UIView()
    private(set) var isOn: Bool = false
    var onTintColor: UIColor = UIColor(red: 0.34, green: 0.56, blue: 0.96, alpha: 1) {
        didSet { self.updateAppearance(animated: false) }
    }
    var offTrackColor: UIColor = UIColor(white: 0.24, alpha: 1) {
        didSet { self.updateAppearance(animated: false) }
    }
    var onValueChanged: ((Bool) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame.isEmpty ? CGRect(x: 0, y: 0, width: 54, height: 32) : frame)
        self.track.isUserInteractionEnabled = false
        self.track.layer.cornerRadius = 16
        self.track.layer.cornerCurve = .continuous
        self.addSubview(self.track)

        self.thumb.isUserInteractionEnabled = false
        self.thumb.backgroundColor = .white
        self.thumb.layer.cornerRadius = 13
        self.thumb.layer.shadowColor = UIColor.black.cgColor
        self.thumb.layer.shadowOpacity = 0.2
        self.thumb.layer.shadowRadius = 2.5
        self.thumb.layer.shadowOffset = CGSize(width: 0, height: 1)
        self.addSubview(self.thumb)

        self.isAccessibilityElement = true
        self.accessibilityTraits = .button
        self.addTarget(self, action: #selector(self.tapped), for: .touchUpInside)
        self.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            self.widthAnchor.constraint(equalToConstant: 54),
            self.heightAnchor.constraint(equalToConstant: 32)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setOn(_ on: Bool, animated: Bool) {
        self.isOn = on
        self.updateAppearance(animated: animated)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.updateAppearance(animated: false)
    }

    private func updateAppearance(animated: Bool) {
        let motion = animated && !UIAccessibility.isReduceMotionEnabled && self.window != nil
        let targetBounds = self.bounds
        let restingSize: CGFloat = self.isOn ? 24 : 20
        let travel = max(0, targetBounds.width - restingSize - 8)
        let targetX = 4 + (self.isOn ? travel : 0)
        let targetThumbFrame = CGRect(x: targetX, y: (targetBounds.height - restingSize) / 2.0, width: restingSize, height: restingSize)

        let applyFinalState = {
            self.track.frame = targetBounds
            self.track.layer.cornerRadius = targetBounds.height / 2.0
            self.track.backgroundColor = self.isOn ? self.onTintColor : self.offTrackColor
            self.track.layer.borderWidth = self.isOn ? 0.0 : 1.0
            self.track.layer.borderColor = UIColor(white: 1.0, alpha: 0.18).cgColor
            self.thumb.frame = targetThumbFrame
            self.thumb.layer.cornerRadius = restingSize / 2.0
            self.thumb.backgroundColor = self.isOn ? .white : UIColor(white: 0.85, alpha: 1.0)
            self.transform = .identity
        }

        if motion {
            let stretchWidth: CGFloat = 31
            let midX = self.isOn
                ? max(4, min(targetBounds.width - stretchWidth - 4, self.thumb.frame.minX + 4))
                : max(4, min(targetBounds.width - stretchWidth - 4, targetX + 2))
            let stretchFrame = CGRect(x: midX, y: (targetBounds.height - 22) / 2.0, width: stretchWidth, height: 22)

            UIView.animate(withDuration: 0.10, delay: 0, options: [.beginFromCurrentState, .curveEaseOut, .allowUserInteraction], animations: {
                self.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
                self.thumb.frame = stretchFrame
                self.thumb.layer.cornerRadius = 11
            }, completion: { _ in
                UIView.animate(withDuration: 0.34, delay: 0, usingSpringWithDamping: 0.68, initialSpringVelocity: 0.45, options: [.beginFromCurrentState, .allowUserInteraction], animations: applyFinalState, completion: nil)
            })
        } else {
            UIView.performWithoutAnimation(applyFinalState)
        }
        self.accessibilityValue = self.isOn ? "Включено" : "Выключено"
    }

    @objc private func tapped() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        self.setOn(!self.isOn, animated: true)
        self.onValueChanged?(self.isOn)
        self.sendActions(for: .valueChanged)
    }
}

final class AuraGramRowView: UIControl {
    var onTap: (() -> Void)?
    var onInfoTap: (() -> Void)?
    private let infoButton = UIButton(type: .system)
    private var toggleControl: AuraGramSwitch?

    init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        rightText: String? = nil,
        rightColorPreview: UIColor? = nil,
        showChevron: Bool = true,
        infoText: String? = nil,
        switchInitial: Bool? = nil,
        palette: AuraGramThemePalette,
        onToggle: ((Bool) -> Void)? = nil,
        onTap: (() -> Void)? = nil,
        onInfoTap: (() -> Void)? = nil
    ) {
        self.onTap = onTap
        self.onInfoTap = onInfoTap
        super.init(frame: .zero)
        self.translatesAutoresizingMaskIntoConstraints = false

        let badge = UIView()
        badge.backgroundColor = palette.iconBadgeBackground
        badge.layer.cornerRadius = 15
        badge.layer.cornerCurve = .continuous
        badge.isUserInteractionEnabled = false
        badge.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: AuraGramUI.iconImage(icon, pointSize: 16, weight: .semibold))
        iconView.tintColor = palette.accent
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(iconView)

        let textStack = UIStackView()
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.isUserInteractionEnabled = false
        textStack.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = AuraGramUI.label(title, size: 16, weight: .semibold, color: palette.primaryText, lines: 0)
        textStack.addArrangedSubview(titleLabel)
        if let subtitle, !subtitle.isEmpty {
            let subLabel = AuraGramUI.label(subtitle, size: 13, weight: .regular, color: palette.secondaryText, lines: 0)
            textStack.addArrangedSubview(subLabel)
        }

        let trailingStack = UIStackView()
        trailingStack.axis = .horizontal
        trailingStack.alignment = .center
        trailingStack.spacing = 10
        trailingStack.translatesAutoresizingMaskIntoConstraints = false

        if let rightText, !rightText.isEmpty {
            let val = AuraGramUI.label(rightText, size: 15, weight: .medium, color: palette.secondaryText, lines: 1, align: .right)
            val.setContentCompressionResistancePriority(.required, for: .horizontal)
            trailingStack.addArrangedSubview(val)
        }

        if let rightColorPreview {
            let aaLabel = AuraGramUI.label("Aa", size: 16, weight: .bold, color: rightColorPreview, lines: 1, align: .center)
            aaLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
            trailingStack.addArrangedSubview(aaLabel)
        }

        if infoText != nil {
            self.infoButton.backgroundColor = UIColor(white: 1.0, alpha: 0.14)
            self.infoButton.setTitle("i", for: .normal)
            self.infoButton.setTitleColor(palette.primaryText, for: .normal)
            self.infoButton.titleLabel?.font = AuraGramUI.font(14, weight: .bold)
            self.infoButton.layer.cornerRadius = 13
            self.infoButton.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                self.infoButton.widthAnchor.constraint(equalToConstant: 26),
                self.infoButton.heightAnchor.constraint(equalToConstant: 26)
            ])
            self.infoButton.addTarget(self, action: #selector(self.infoPressed), for: .touchUpInside)
            trailingStack.addArrangedSubview(self.infoButton)
        }

        if let switchInitial {
            let toggle = AuraGramSwitch(frame: .zero)
            toggle.onTintColor = palette.accent
            toggle.offTrackColor = palette.cardElevated
            toggle.setOn(switchInitial, animated: false)
            toggle.onValueChanged = onToggle
            self.toggleControl = toggle
            trailingStack.addArrangedSubview(toggle)
        } else if showChevron {
            let chevron = UIImageView(image: AuraGramUI.iconImage("chevron.right", pointSize: 13, weight: .semibold))
            chevron.tintColor = palette.mutedText
            chevron.contentMode = .scaleAspectFit
            chevron.isUserInteractionEnabled = false
            chevron.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                chevron.widthAnchor.constraint(equalToConstant: 12),
                chevron.heightAnchor.constraint(equalToConstant: 16)
            ])
            trailingStack.addArrangedSubview(chevron)
        }

        self.addSubview(badge)
        self.addSubview(textStack)
        self.addSubview(trailingStack)

        NSLayoutConstraint.activate([
            badge.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 16),
            badge.centerYAnchor.constraint(equalTo: self.centerYAnchor),
            badge.widthAnchor.constraint(equalToConstant: 32),
            badge.heightAnchor.constraint(equalToConstant: 32),

            iconView.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 18),
            iconView.heightAnchor.constraint(equalToConstant: 18),

            trailingStack.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -16),
            trailingStack.centerYAnchor.constraint(equalTo: self.centerYAnchor),

            textStack.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 12),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingStack.leadingAnchor, constant: -10),
            textStack.topAnchor.constraint(equalTo: self.topAnchor, constant: 13),
            textStack.bottomAnchor.constraint(equalTo: self.bottomAnchor, constant: -13),
            self.heightAnchor.constraint(greaterThanOrEqualToConstant: 58)
        ])

        self.addTarget(self, action: #selector(self.rowPressed), for: .touchUpInside)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func rowPressed() {
        if let onTap = self.onTap {
            onTap()
        } else if let toggle = self.toggleControl {
            toggle.setOn(!toggle.isOn, animated: true)
            toggle.onValueChanged?(toggle.isOn)
            toggle.sendActions(for: .valueChanged)
        }
    }

    @objc private func infoPressed() {
        self.onInfoTap?()
    }
}

typealias AuraGramModalAlertController = AuraDialog

final class AuraGramColorPickerBodyView: UIStackView {
    private var sliders: [UISlider] = []
    private let preview = UIView()
    private let hexField = UITextField()
    private(set) var selectedHex: String

    init(initialHex: String, palette: AuraGramThemePalette) {
        self.selectedHex = initialHex
        super.init(frame: .zero)
        self.axis = .vertical
        self.spacing = 12

        self.preview.layer.cornerRadius = 18
        self.preview.layer.cornerCurve = .continuous
        self.preview.translatesAutoresizingMaskIntoConstraints = false
        self.preview.heightAnchor.constraint(equalToConstant: 46).isActive = true
        self.addArrangedSubview(self.preview)

        let swatches = UIStackView()
        swatches.spacing = 8
        swatches.distribution = .fillEqually
        let presetHexes = ["#5987FF", "#77A9FF", "#B49EFF", "#F0B6CE", "#9CD3BC", "#E42A34"]
        for (idx, hex) in presetHexes.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = idx
            btn.backgroundColor = AuraGramAppearance.color(fromHex: hex) ?? palette.accent
            btn.layer.cornerRadius = 14
            btn.layer.cornerCurve = .continuous
            btn.accessibilityLabel = hex
            btn.heightAnchor.constraint(equalToConstant: 40).isActive = true
            btn.addAction(UIAction { [weak self] _ in
                self?.applyHex(hex)
            }, for: .touchUpInside)
            swatches.addArrangedSubview(btn)
        }
        self.addArrangedSubview(swatches)

        let channelNames = ["Красный", "Зелёный", "Синий"]
        for name in channelNames {
            let slider = UISlider()
            slider.minimumValue = 0
            slider.maximumValue = 255
            slider.minimumTrackTintColor = palette.accent
            slider.accessibilityLabel = name
            slider.addTarget(self, action: #selector(self.sliderChanged), for: .valueChanged)
            self.sliders.append(slider)
            self.addArrangedSubview(slider)
        }

        self.hexField.textColor = palette.primaryText
        self.hexField.backgroundColor = palette.cardElevated
        self.hexField.font = AuraGramUI.font(17, weight: .semibold, monospaced: true)
        self.hexField.textAlignment = .center
        self.hexField.layer.cornerRadius = 14
        self.hexField.layer.cornerCurve = .continuous
        self.hexField.autocapitalizationType = .allCharacters
        self.hexField.autocorrectionType = .no
        self.hexField.heightAnchor.constraint(equalToConstant: 44).isActive = true
        self.hexField.addTarget(self, action: #selector(self.hexEdited), for: .editingChanged)
        self.addArrangedSubview(self.hexField)

        self.applyHex(initialHex)
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func applyHex(_ hex: String) {
        let color = AuraGramAppearance.color(fromHex: hex) ?? UIColor(red: 0.35, green: 0.53, blue: 1.0, alpha: 1.0)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        self.sliders[0].value = Float(round(r * 255))
        self.sliders[1].value = Float(round(g * 255))
        self.sliders[2].value = Float(round(b * 255))
        self.sliderChanged()
    }

    @objc private func sliderChanged() {
        let r = Int(round(self.sliders[0].value))
        let g = Int(round(self.sliders[1].value))
        let b = Int(round(self.sliders[2].value))
        self.selectedHex = String(format: "#%02X%02X%02X", r, g, b)
        self.hexField.text = self.selectedHex
        self.preview.backgroundColor = AuraGramAppearance.color(fromHex: self.selectedHex)
    }

    @objc private func hexEdited() {
        if let text = self.hexField.text, AuraGramAppearance.uint32(fromHex: text) != nil {
            self.applyHex(text)
        }
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}


final class AuraChoices: UIView {
    var select: ((Int) -> Bool)?
    private let slider = UIView()
    private let strip = UIStackView()
    private var selected: Int

    init(key: String, choices: [String], palette: AuraGramThemePalette) {
        selected = min(choices.count - 1, max(0, AuraOptions.choice(key)))
        super.init(frame: .zero)
        backgroundColor = palette.card
        layer.cornerRadius = 23
        slider.backgroundColor = palette.accent
        slider.layer.cornerRadius = 19
        addSubview(slider)
        strip.distribution = .fillEqually
        addSubview(strip)
        heightAnchor.constraint(equalToConstant: 48).isActive = true
        for (index, name) in choices.enumerated() {
            let button = UIButton(type: .custom)
            button.accessibilityIdentifier = "aura.choice.\(key).\(index)"
            button.setTitle(name, for: .normal)
            button.setTitleColor(palette.secondaryText, for: .normal)
            button.setTitleColor(AuraRowStyle.contrastingTextColor(for: palette.accent), for: .selected)
            button.titleLabel?.font = AuraGramUI.font(13, weight: .bold)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.titleLabel?.minimumScaleFactor = 0.75
            button.addAction(UIAction { [weak self] _ in
                guard let self, self.select?(index) == true else { return }
                self.selected = index
                self.setNeedsLayout()
                UIView.animate(withDuration: AuraOptions.motion ? 0.34 : 0, delay: 0, usingSpringWithDamping: 0.82,
                               initialSpringVelocity: 0, options: [.beginFromCurrentState, .allowUserInteraction],
                               animations: { self.layoutIfNeeded() })
            }, for: .touchUpInside)
            strip.addArrangedSubview(button)
        }
    }

    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        strip.frame = bounds.insetBy(dx: 4, dy: 4)
        strip.layoutIfNeeded()
        for (index, child) in strip.arrangedSubviews.enumerated() {
            (child as? UIButton)?.isSelected = index == selected
            if index == selected { slider.frame = strip.convert(child.bounds, from: child).offsetBy(dx: 4, dy: 4) }
        }
    }
}

final class AuraArrivalPreview: UIControl {
    private let incoming = UILabel()
    private let outgoing = UILabel()
    private var replay = 0
    init(palette: AuraGramThemePalette) {
        super.init(frame: .zero)
        accessibilityIdentifier = "aura.arrival"
        accessibilityLabel = "Повторить анимацию сообщений"
        accessibilityTraits = .button
        isAccessibilityElement = true
        backgroundColor = palette.card
        clipsToBounds = true
        layer.cornerRadius = 23
        layer.cornerCurve = .continuous
        let repeatIcon = UIImageView(image: AuraGramUI.iconImage("arrow.clockwise", pointSize: 15))
        repeatIcon.tintColor = palette.secondaryText
        repeatIcon.translatesAutoresizingMaskIntoConstraints = false
        addSubview(repeatIcon)
        for bubble in [incoming, outgoing] {
            let sent = bubble === outgoing
            bubble.text = sent ? "Да, давай ✨" : "На связи?"
            bubble.textAlignment = .center
            bubble.font = AuraGramUI.font(15, weight: .medium)
            bubble.textColor = sent ? AuraRowStyle.contrastingTextColor(for: palette.accent) : palette.primaryText
            bubble.backgroundColor = sent ? palette.accent : palette.primaryText.withAlphaComponent(0.10)
            bubble.layer.cornerRadius = 17
            bubble.layer.maskedCorners = sent ? [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner] : [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMaxXMaxYCorner]
            bubble.clipsToBounds = true
            bubble.translatesAutoresizingMaskIntoConstraints = false
            addSubview(bubble)
            bubble.heightAnchor.constraint(equalToConstant: 37).isActive = true
            bubble.widthAnchor.constraint(equalToConstant: ceil(bubble.intrinsicContentSize.width) + 32).isActive = true
        }
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 110),
            incoming.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            incoming.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            outgoing.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            outgoing.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            repeatIcon.centerYAnchor.constraint(equalTo: incoming.centerYAnchor),
            repeatIcon.trailingAnchor.constraint(equalTo: outgoing.trailingAnchor, constant: -4)
        ])
        addAction(UIAction { [weak self] _ in self?.play() }, for: .touchUpInside)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { play() }
    }
    func play() {
        replay += 1
        let revision = replay
        for bubble in [incoming, outgoing] { bubble.layer.removeAnimation(forKey: "aura.message") }
        outgoing.isHidden = false
        guard AuraOptions.animateMessage(incoming.layer, incoming: true) else { return }
        outgoing.isHidden = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { [weak self] in
            guard let self, self.replay == revision else { return }
            self.outgoing.isHidden = false
            AuraOptions.animateMessage(self.outgoing.layer, incoming: false)
        }
    }
}
