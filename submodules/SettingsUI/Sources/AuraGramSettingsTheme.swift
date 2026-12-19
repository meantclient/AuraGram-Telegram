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
    case profileDecor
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
    private weak var liveTitle: UILabel?
    private weak var liveSubtitle: UILabel?
    func updateLabels(title: String? = nil, subtitle: String? = nil) {
        if let title { liveTitle?.text = title }
        if let subtitle { liveSubtitle?.text = subtitle }
    }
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
        liveTitle = titleLabel
        if let subtitle, !subtitle.isEmpty {
            let subLabel = AuraGramUI.label(subtitle, size: 13, weight: .regular, color: palette.secondaryText, lines: 0)
            textStack.addArrangedSubview(subLabel)
            liveSubtitle = subLabel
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
    private let backgroundLayer = CAGradientLayer()
    private let bubbleLayer = CAGradientLayer()
    private let bubble = UIView()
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
        layer.insertSublayer(backgroundLayer, at: 0)
        backgroundLayer.startPoint = CGPoint(x: 0, y: 0)
        backgroundLayer.endPoint = CGPoint(x: 1, y: 1)
        bubble.isUserInteractionEnabled = false
        bubble.layer.addSublayer(bubbleLayer)
        bubble.clipsToBounds = true
        bubble.layer.cornerRadius = 17
        bubble.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner]
        addSubview(bubble)
        let repeatIcon = UIImageView(image: AuraGramUI.iconImage("arrow.clockwise", pointSize: 15))
        repeatIcon.tintColor = palette.primaryText
        repeatIcon.backgroundColor = palette.cardElevated.withAlphaComponent(1)
        repeatIcon.contentMode = .center
        repeatIcon.layer.cornerRadius = 13
        repeatIcon.translatesAutoresizingMaskIntoConstraints = false
        addSubview(repeatIcon)
        for bubble in [incoming, outgoing] {
            let sent = bubble === outgoing
            bubble.text = sent ? "Да, давай ✨" : "На связи?"
            bubble.textAlignment = .center
            bubble.font = AuraGramUI.font(15, weight: .medium)
            bubble.textColor = sent ? AuraRowStyle.contrastingTextColor(for: palette.accent) : palette.primaryText
            bubble.backgroundColor = sent ? .clear : palette.cardElevated.withAlphaComponent(1)
            bubble.layer.cornerRadius = 17
            bubble.layer.maskedCorners = sent ? [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner] : [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMaxXMaxYCorner]
            bubble.clipsToBounds = true
            bubble.translatesAutoresizingMaskIntoConstraints = false
            if sent { self.bubble.addSubview(bubble) } else { addSubview(bubble) }
            bubble.heightAnchor.constraint(equalToConstant: 37).isActive = true
            bubble.widthAnchor.constraint(equalToConstant: ceil(bubble.intrinsicContentSize.width) + 32).isActive = true
        }
        bubble.translatesAutoresizingMaskIntoConstraints = false
        updateColors(animated: false)
        NSLayoutConstraint.activate([
            bubble.leadingAnchor.constraint(equalTo: outgoing.leadingAnchor),
            bubble.topAnchor.constraint(equalTo: outgoing.topAnchor),
            bubble.trailingAnchor.constraint(equalTo: outgoing.trailingAnchor),
            bubble.bottomAnchor.constraint(equalTo: outgoing.bottomAnchor),
            heightAnchor.constraint(equalToConstant: 110),
            incoming.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            incoming.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            outgoing.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            outgoing.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            repeatIcon.centerYAnchor.constraint(equalTo: incoming.centerYAnchor),
            repeatIcon.trailingAnchor.constraint(equalTo: outgoing.trailingAnchor, constant: -4),
            repeatIcon.widthAnchor.constraint(equalToConstant: 26),
            repeatIcon.heightAnchor.constraint(equalToConstant: 26)
        ])
        addAction(UIAction { [weak self] _ in self?.play() }, for: .touchUpInside)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backgroundLayer.frame = bounds
        bubbleLayer.frame = bubble.bounds
        CATransaction.commit()
    }

    func updateColors(animated: Bool) {
        func color(_ rgb: UInt32) -> UIColor {
            UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                    blue: CGFloat(rgb & 255) / 255, alpha: 1)
        }
        var wall = AuraOptions.wallColors
        if wall.count == 1 { wall.append(wall[0]) }
        let fill = AuraOptions.bubbleColors
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if animated {
            let transition = CATransition()
            transition.type = .fade
            transition.duration = 0.26
            backgroundLayer.add(transition, forKey: "aura.wall")
        }
        backgroundLayer.colors = wall.map { color($0).cgColor }
        bubbleLayer.colors = fill.map { color($0).cgColor }
        outgoing.textColor = AuraRowStyle.contrastingTextColor(for: color(fill[0]))
        CATransaction.commit()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { play() }
    }
    func play() {
        replay += 1
        let revision = replay
        for view in [incoming, bubble] { view.layer.removeAnimation(forKey: "aura.message") }
        bubble.isHidden = false
        guard AuraOptions.animateMessage(incoming.layer, incoming: true) else { return }
        bubble.isHidden = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { [weak self] in
            guard let self, self.replay == revision else { return }
            self.bubble.isHidden = false
            AuraOptions.animateMessage(self.bubble.layer, incoming: false)
        }
    }
}


final class AuraChatStyleEditor: UIStackView {
    private let sample = UIView()
    private let time = UILabel()
    private let counter = UILabel()

    init(palette: AuraGramThemePalette) {
        super.init(frame: .zero)
        axis = .vertical
        spacing = 7
        let backdrop = UIView()
        backdrop.backgroundColor = palette.accent.withAlphaComponent(0.35)
        backdrop.layer.cornerRadius = 21
        backdrop.heightAnchor.constraint(equalToConstant: 94).isActive = true
        addArrangedSubview(backdrop)
        sample.translatesAutoresizingMaskIntoConstraints = false
        sample.layer.cornerCurve = .continuous
        backdrop.addSubview(sample)
        let avatar = UILabel()
        avatar.text = "А"
        avatar.backgroundColor = palette.accent
        avatar.textColor = AuraRowStyle.contrastingTextColor(for: palette.accent)
        avatar.font = AuraGramUI.font(17, weight: .bold)
        avatar.textAlignment = .center
        avatar.layer.cornerRadius = 18
        avatar.clipsToBounds = true
        let title = AuraGramUI.label("Алиса", size: 15, weight: .semibold, color: palette.primaryText, lines: 1)
        let message = AuraGramUI.label("До встречи!", size: 13, weight: .regular, color: palette.secondaryText, lines: 1)
        time.text = "12:04"
        time.textAlignment = .center
        time.font = AuraGramUI.font(11, weight: .semibold)
        time.textColor = palette.secondaryText
        time.layer.cornerRadius = 10
        time.clipsToBounds = true
        counter.text = "3"
        counter.font = AuraGramUI.font(12, weight: .bold)
        counter.layer.cornerRadius = 10
        counter.textAlignment = .center
        counter.textColor = AuraRowStyle.contrastingTextColor(for: palette.accent)
        counter.layer.backgroundColor = palette.accent.cgColor
        counter.layer.shadowRadius = 6
        counter.layer.shadowOffset = .zero
        for part in [avatar, title, message, time, counter] {
            part.translatesAutoresizingMaskIntoConstraints = false
            sample.addSubview(part)
        }
        NSLayoutConstraint.activate([
            sample.leadingAnchor.constraint(equalTo: backdrop.leadingAnchor, constant: 10),
            sample.trailingAnchor.constraint(equalTo: backdrop.trailingAnchor, constant: -10),
            sample.topAnchor.constraint(equalTo: backdrop.topAnchor, constant: 10),
            sample.bottomAnchor.constraint(equalTo: backdrop.bottomAnchor, constant: -10),
            avatar.leadingAnchor.constraint(equalTo: sample.leadingAnchor, constant: 12),
            avatar.centerYAnchor.constraint(equalTo: sample.centerYAnchor),
            avatar.widthAnchor.constraint(equalToConstant: 36), avatar.heightAnchor.constraint(equalToConstant: 36),
            title.leadingAnchor.constraint(equalTo: avatar.trailingAnchor, constant: 9),
            title.centerYAnchor.constraint(equalTo: time.centerYAnchor),
            title.trailingAnchor.constraint(lessThanOrEqualTo: time.leadingAnchor, constant: -6),
            message.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            message.trailingAnchor.constraint(lessThanOrEqualTo: counter.leadingAnchor, constant: -6),
            message.centerYAnchor.constraint(equalTo: counter.centerYAnchor),
            time.trailingAnchor.constraint(equalTo: sample.trailingAnchor, constant: -12),
            time.bottomAnchor.constraint(equalTo: sample.centerYAnchor, constant: -2),
            time.widthAnchor.constraint(equalToConstant: 49), time.heightAnchor.constraint(equalToConstant: 20),
            counter.trailingAnchor.constraint(equalTo: time.trailingAnchor),
            counter.topAnchor.constraint(equalTo: sample.centerYAnchor, constant: 2),
            counter.widthAnchor.constraint(equalToConstant: 20), counter.heightAnchor.constraint(equalToConstant: 20)
        ])
        for (key, title, names) in [
            ("cardShape", "Скругление", ["Обычное", "Меньше", "Больше"]),
            ("cardTone", "Прозрачность", ["Обычная", "Лёгкая", "Выше"]),
            ("dateStyle", "Время", ["В капсуле", "Текст"]),
            ("glowColor", "Цвет свечения", ["Акцент", "Мята", "Сирень"])
        ] {
            addArrangedSubview(AuraGramUI.label(title, size: 13, weight: .semibold, color: palette.secondaryText))
            let selector = AuraChoices(key: key, choices: names, palette: palette)
            selector.backgroundColor = palette.cardElevated
            selector.select = { [weak self] index in
                AuraOptions.set(key, index)
                self?.refresh(animated: AuraOptions.motion)
                return true
            }
            addArrangedSubview(selector)
        }
        let hint = AuraGramUI.label("Для списка включи «Группировать чаты». Свечение настраивается отдельно.", size: 12, weight: .regular, color: palette.secondaryText)
        addArrangedSubview(hint)
        refresh(animated: false)
    }

    required init(coder: NSCoder) { fatalError() }

    private func refresh(animated: Bool) {
        let style = AuraRowStyle(AuraGramAppearance.style)
        let effect = {
            self.sample.layer.cornerRadius = AuraRowStyle.radius
            self.sample.backgroundColor = style.rowFill(pinned: false)
            self.time.backgroundColor = AuraOptions.choice("dateStyle") == 0 ? UIColor(white: 1, alpha: 0.09) : .clear
            self.counter.layer.shadowColor = AuraRowStyle.glowColor.cgColor
            self.counter.layer.shadowOpacity = 0.85
        }
        UIView.animate(withDuration: animated ? 0.25 : 0, animations: effect)
    }
}


final class AuraBalanceCard: UIControl {
    private weak var captionLabel: UILabel?
    func setMarked(_ marked: Bool) {
        let name = marked ? "Баланс Ауры" : "Мои звёзды"
        captionLabel?.text = name
        accessibilityLabel = name
    }
    private let glow = CAGradientLayer()

    init(amount: Int64, marked: Bool, palette: AuraGramThemePalette) {
        super.init(frame: .zero)
        let caption = marked ? "Баланс Ауры" : "Мои звёзды"
        let formatted = NumberFormatter.localizedString(from: NSNumber(value: amount), number: .decimal)
        isAccessibilityElement = true
        accessibilityLabel = caption
        accessibilityValue = formatted
        accessibilityHint = "Изменить сумму"
        accessibilityTraits = .button
        layer.cornerRadius = 23
        layer.cornerCurve = .continuous
        clipsToBounds = true
        backgroundColor = palette.card
        glow.colors = [palette.accent.withAlphaComponent(0.20).cgColor, palette.accent.withAlphaComponent(0.02).cgColor]
        glow.startPoint = CGPoint(x: 0, y: 0)
        glow.endPoint = CGPoint(x: 1, y: 0.8)
        layer.addSublayer(glow)
        let star = UIImageView(image: AuraGramUI.iconImage("star.fill", pointSize: 33))
        star.tintColor = UIColor(red: 1, green: 0.78, blue: 0.26, alpha: 1)
        star.layer.shadowColor = star.tintColor.cgColor
        star.layer.shadowRadius = 10
        star.layer.shadowOffset = .zero
        star.layer.shadowOpacity = 0.34
        let label = AuraGramUI.label(caption, size: 14, weight: .medium, color: palette.secondaryText, lines: 1)
        captionLabel = label
        let value = AuraGramUI.label(formatted, size: 26, weight: .bold, color: palette.primaryText, lines: 1)
        value.adjustsFontSizeToFitWidth = true
        value.minimumScaleFactor = 0.62
        let pen = UIImageView(image: AuraGramUI.iconImage("pencil", pointSize: 17))
        pen.contentMode = .center
        pen.backgroundColor = palette.primaryText.withAlphaComponent(0.09)
        pen.tintColor = palette.primaryText
        pen.layer.cornerRadius = 18
        for part in [star, label, value, pen] {
            part.translatesAutoresizingMaskIntoConstraints = false
            part.isUserInteractionEnabled = false
            addSubview(part)
        }
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 88),
            star.centerYAnchor.constraint(equalTo: centerYAnchor),
            star.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            label.leadingAnchor.constraint(equalTo: star.trailingAnchor, constant: 14),
            label.bottomAnchor.constraint(equalTo: centerYAnchor, constant: -2),
            label.trailingAnchor.constraint(lessThanOrEqualTo: pen.leadingAnchor, constant: -8),
            value.leadingAnchor.constraint(equalTo: label.leadingAnchor),
            value.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 1),
            value.trailingAnchor.constraint(lessThanOrEqualTo: pen.leadingAnchor, constant: -8),
            pen.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            pen.centerYAnchor.constraint(equalTo: centerYAnchor),
            pen.widthAnchor.constraint(equalToConstant: 36), pen.heightAnchor.constraint(equalToConstant: 36)
        ])
        if AuraOptions.motion {
            let pop = CAKeyframeAnimation(keyPath: "transform.scale")
            pop.values = [0.72, 1.09, 1.0]
            pop.duration = 0.42
            star.layer.add(pop, forKey: "aura.star")
        }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        glow.frame = bounds
    }
    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: AuraOptions.motion ? 0.16 : 0) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.975, y: 0.975) : .identity
            }
        }
    }
}

final class AuraBalanceEditor: UIStackView {
    let field = UITextField()
    var value: Int64? {
        guard let text = field.text, !text.isEmpty, text.count <= 9,
              text.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int64(text)
    }

    init(amount: Int64, palette: AuraGramThemePalette) {
        super.init(frame: .zero)
        axis = .vertical
        spacing = 12
        field.accessibilityIdentifier = "aura.balance.amount"
        field.text = String(amount)
        field.textColor = palette.primaryText
        field.font = AuraGramUI.font(25, weight: .bold)
        field.keyboardType = .numberPad
        field.textAlignment = .center
        field.backgroundColor = palette.cardElevated
        field.clearButtonMode = .whileEditing
        field.layer.cornerRadius = 17
        field.heightAnchor.constraint(equalToConstant: 56).isActive = true
        addArrangedSubview(field)
        let strip = UIStackView()
        strip.distribution = .fillEqually
        strip.spacing = 6
        addArrangedSubview(strip)
        for (name, amount) in [("+100", Int64(100)), ("+1 000", 1000), ("+10 000", 10000), ("Сброс", 0)] {
            let button = UIButton(type: .custom)
            button.backgroundColor = palette.accent.withAlphaComponent(0.18)
            button.setTitle(name, for: .normal)
            button.setTitleColor(palette.primaryText, for: .normal)
            button.titleLabel?.font = AuraGramUI.font(13, weight: .semibold)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.layer.cornerRadius = 14
            button.heightAnchor.constraint(equalToConstant: 42).isActive = true
            button.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.field.text = amount == 0 ? "0" : String(min(999_999_999, (self.value ?? 0) + amount))
                if AuraOptions.motion {
                    let bump = CAKeyframeAnimation(keyPath: "transform.scale")
                    bump.values = [0.96, 1.025, 1]
                    bump.duration = 0.25
                    self.field.layer.add(bump, forKey: "aura.amount")
                }
            }, for: .touchUpInside)
            strip.addArrangedSubview(button)
        }
    }
    required init(coder: NSCoder) { fatalError() }
}
