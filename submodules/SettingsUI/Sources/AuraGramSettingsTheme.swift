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
    case badges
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
        switch style {
        case .liquidGlass:
            return AuraGramThemePalette(
                backgroundTop: UIColor(red: 0.086, green: 0.129, blue: 0.208, alpha: 1),
                backgroundBottom: UIColor(red: 0.043, green: 0.063, blue: 0.106, alpha: 1),
                card: UIColor(red: 0.078, green: 0.114, blue: 0.173, alpha: 1),
                cardElevated: UIColor(red: 0.118, green: 0.165, blue: 0.251, alpha: 1),
                border: UIColor(red: 0.149, green: 0.200, blue: 0.286, alpha: 1),
                separator: UIColor(white: 1.0, alpha: 0.08),
                primaryText: UIColor(red: 0.949, green: 0.961, blue: 0.984, alpha: 1),
                secondaryText: UIColor(red: 0.620, green: 0.678, blue: 0.773, alpha: 1),
                mutedText: UIColor(red: 0.467, green: 0.525, blue: 0.624, alpha: 1),
                accent: accent,
                activeTile: UIColor(red: 0.604, green: 0.706, blue: 0.984, alpha: 1),
                activeTileText: UIColor(red: 0.055, green: 0.090, blue: 0.157, alpha: 1),
                mintTile: UIColor(red: 0.741, green: 0.914, blue: 0.969, alpha: 1),
                mintTileText: UIColor(red: 0.055, green: 0.090, blue: 0.157, alpha: 1),
                iconBadgeBackground: UIColor(red: 0.145, green: 0.208, blue: 0.314, alpha: 1)
            )
        case .material3:
            return AuraGramThemePalette(
                backgroundTop: UIColor(red: 0.106, green: 0.090, blue: 0.165, alpha: 1),
                backgroundBottom: UIColor(red: 0.055, green: 0.047, blue: 0.090, alpha: 1),
                card: UIColor(red: 0.118, green: 0.102, blue: 0.176, alpha: 1),
                cardElevated: UIColor(red: 0.169, green: 0.145, blue: 0.251, alpha: 1),
                border: UIColor(red: 0.224, green: 0.192, blue: 0.322, alpha: 1),
                separator: UIColor(white: 1.0, alpha: 0.09),
                primaryText: UIColor(red: 0.949, green: 0.941, blue: 0.984, alpha: 1),
                secondaryText: UIColor(red: 0.714, green: 0.686, blue: 0.808, alpha: 1),
                mutedText: UIColor(red: 0.533, green: 0.506, blue: 0.635, alpha: 1),
                accent: accent,
                activeTile: UIColor(red: 0.690, green: 0.635, blue: 0.980, alpha: 1),
                activeTileText: UIColor(red: 0.086, green: 0.067, blue: 0.157, alpha: 1),
                mintTile: UIColor(red: 0.788, green: 0.761, blue: 0.980, alpha: 1),
                mintTileText: UIColor(red: 0.086, green: 0.067, blue: 0.157, alpha: 1),
                iconBadgeBackground: UIColor(red: 0.208, green: 0.176, blue: 0.314, alpha: 1)
            )
        case .nothing:
            return AuraGramThemePalette(
                backgroundTop: UIColor(red: 0.055, green: 0.055, blue: 0.063, alpha: 1),
                backgroundBottom: UIColor(red: 0.012, green: 0.012, blue: 0.016, alpha: 1),
                card: UIColor(red: 0.075, green: 0.075, blue: 0.086, alpha: 1),
                cardElevated: UIColor(red: 0.125, green: 0.125, blue: 0.141, alpha: 1),
                border: UIColor(white: 1.0, alpha: 0.16),
                separator: UIColor(white: 1.0, alpha: 0.10),
                primaryText: UIColor(white: 0.96, alpha: 1),
                secondaryText: UIColor(white: 0.68, alpha: 1),
                mutedText: UIColor(white: 0.48, alpha: 1),
                accent: accent,
                activeTile: accent,
                activeTileText: UIColor.white,
                mintTile: UIColor(red: 0.92, green: 0.92, blue: 0.94, alpha: 1),
                mintTileText: UIColor.black,
                iconBadgeBackground: UIColor(white: 0.15, alpha: 1)
            )
        }
    }
}

enum AuraGramUI {
    static func font(_ size: CGFloat, weight: UIFont.Weight = .regular, monospaced: Bool = false) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        let design: UIFontDescriptor.SystemDesign = monospaced ? .monospaced : (AuraGramAppearance.style == .nothing ? .monospaced : .rounded)
        if let descriptor = base.fontDescriptor.withDesign(design) {
            return UIFont(descriptor: descriptor, size: size)
        }
        return base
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
        button.backgroundColor = palette.cardElevated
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
        let motion = animated && !UIAccessibility.isReduceMotionEnabled && AuraGramAppearance.animationsEnabled && self.window != nil
        let apply = {
            self.track.frame = self.bounds
            self.track.layer.cornerRadius = self.bounds.height / 2.0
            self.track.backgroundColor = self.isOn ? self.onTintColor : self.offTrackColor
            let thumbSize: CGFloat = 26
            let travel = max(0, self.bounds.width - thumbSize - 6)
            let x = 3 + (self.isOn ? travel : 0)
            self.thumb.frame = CGRect(x: x, y: (self.bounds.height - thumbSize) / 2.0, width: thumbSize, height: thumbSize)
        }
        if motion {
            UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.82, initialSpringVelocity: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: apply)
        } else {
            UIView.performWithoutAnimation(apply)
        }
        self.accessibilityValue = self.isOn ? "Включено" : "Выключено"
    }

    @objc private func tapped() {
        self.setOn(!self.isOn, animated: true)
        self.onValueChanged?(self.isOn)
        self.sendActions(for: .valueChanged)
    }
}

final class AuraGramRowView: UIControl {
    var onTap: (() -> Void)?
    var onInfoTap: (() -> Void)?
    private let infoButton = UIButton(type: .system)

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
        self.onTap?()
    }

    @objc private func infoPressed() {
        self.onInfoTap?()
    }
}

final class AuraGramModalAlertController: UIViewController {
    private let alertTitle: String
    private let alertMessage: String?
    private let bodyView: UIView?
    private let actions: [(title: String, isPrimary: Bool, isDestructive: Bool, handler: (() -> Void)?)]
    private let palette = AuraGramThemePalette.current()

    init(
        title: String,
        message: String? = nil,
        bodyView: UIView? = nil,
        actions: [(title: String, isPrimary: Bool, isDestructive: Bool, handler: (() -> Void)?)]
    ) {
        self.alertTitle = title
        self.alertMessage = message
        self.bodyView = bodyView
        self.actions = actions
        super.init(nibName: nil, bundle: nil)
        self.modalPresentationStyle = .overFullScreen
        self.modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.view.backgroundColor = UIColor.black.withAlphaComponent(0.62)

        let dismissControl = UIControl()
        dismissControl.translatesAutoresizingMaskIntoConstraints = false
        dismissControl.addTarget(self, action: #selector(self.dismissSelf), for: .touchUpInside)
        self.view.addSubview(dismissControl)

        let card = AuraGramUI.makeCard(palette: self.palette, radius: 28, background: self.palette.card)
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.35
        card.layer.shadowRadius = 24
        self.view.addSubview(card)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        let titleLabel = AuraGramUI.label(self.alertTitle, size: 21, weight: .bold, color: self.palette.primaryText, lines: 0, align: .center)
        stack.addArrangedSubview(titleLabel)

        if let message = self.alertMessage, !message.isEmpty {
            let msgLabel = AuraGramUI.label(message, size: 15, weight: .regular, color: self.palette.secondaryText, lines: 0, align: .center)
            stack.addArrangedSubview(msgLabel)
        }

        if let bodyView = self.bodyView {
            stack.addArrangedSubview(bodyView)
        }

        for (idx, item) in self.actions.enumerated() {
            let button = UIButton(type: .system)
            button.tag = idx
            button.setTitle(item.title, for: .normal)
            button.titleLabel?.font = AuraGramUI.font(16, weight: .semibold)
            button.layer.cornerRadius = 22
            button.layer.cornerCurve = .continuous
            if item.isDestructive {
                button.backgroundColor = UIColor(red: 0.45, green: 0.14, blue: 0.18, alpha: 1)
                button.setTitleColor(UIColor(red: 1.0, green: 0.62, blue: 0.68, alpha: 1), for: .normal)
            } else if item.isPrimary {
                button.backgroundColor = self.palette.accent
                button.setTitleColor(UIColor.white, for: .normal)
            } else {
                button.backgroundColor = self.palette.cardElevated
                button.setTitleColor(self.palette.primaryText, for: .normal)
            }
            button.translatesAutoresizingMaskIntoConstraints = false
            button.heightAnchor.constraint(equalToConstant: 48).isActive = true
            button.addTarget(self, action: #selector(self.actionTapped(_:)), for: .touchUpInside)
            stack.addArrangedSubview(button)
        }

        let safe = self.view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            dismissControl.topAnchor.constraint(equalTo: self.view.topAnchor),
            dismissControl.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
            dismissControl.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
            dismissControl.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),

            card.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: safe.centerYAnchor),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 400),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: safe.leadingAnchor, constant: 20),
            card.trailingAnchor.constraint(lessThanOrEqualTo: safe.trailingAnchor, constant: -20),
            card.widthAnchor.constraint(equalTo: safe.widthAnchor, constant: -40).withPriority(.defaultHigh),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
        ])
    }

    @objc private func dismissSelf() {
        self.dismiss(animated: !UIAccessibility.isReduceMotionEnabled && AuraGramAppearance.animationsEnabled)
    }

    @objc private func actionTapped(_ sender: UIButton) {
        let idx = sender.tag
        guard self.actions.indices.contains(idx) else { return }
        let handler = self.actions[idx].handler
        self.dismiss(animated: !UIAccessibility.isReduceMotionEnabled && AuraGramAppearance.animationsEnabled) {
            handler?()
        }
    }
}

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
