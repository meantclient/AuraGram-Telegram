// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramPresentationData
#endif

private final class AuraGramScallopBadgeView: UIView {
    private let shapeLayer = CAShapeLayer()
    private let iconView = UIImageView()
    private let logoView = UIImageView()

    var badgeColor: UIColor = UIColor(red: 0.14, green: 0.31, blue: 0.68, alpha: 1.0) {
        didSet { self.shapeLayer.fillColor = self.badgeColor.cgColor }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.isUserInteractionEnabled = false
        self.layer.addSublayer(self.shapeLayer)

        self.iconView.contentMode = .scaleAspectFit
        self.iconView.tintColor = .white
        self.iconView.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.iconView)

        self.logoView.contentMode = .scaleAspectFill
        self.logoView.clipsToBounds = true
        self.logoView.isHidden = true
        self.logoView.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.logoView)

        NSLayoutConstraint.activate([
            self.iconView.centerXAnchor.constraint(equalTo: self.centerXAnchor),
            self.iconView.centerYAnchor.constraint(equalTo: self.centerYAnchor),
            self.iconView.widthAnchor.constraint(equalTo: self.widthAnchor, multiplier: 0.44),
            self.iconView.heightAnchor.constraint(equalTo: self.heightAnchor, multiplier: 0.44),

            self.logoView.centerXAnchor.constraint(equalTo: self.centerXAnchor),
            self.logoView.centerYAnchor.constraint(equalTo: self.centerYAnchor),
            self.logoView.widthAnchor.constraint(equalTo: self.widthAnchor, multiplier: 0.56),
            self.logoView.heightAnchor.constraint(equalTo: self.heightAnchor, multiplier: 0.56)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(systemImage: String?, logo: UIImage?, color: UIColor) {
        self.badgeColor = color
        self.shapeLayer.fillColor = color.cgColor
        if let logo {
            self.logoView.image = logo
            self.logoView.isHidden = false
            self.iconView.isHidden = true
        } else {
            self.logoView.isHidden = true
            self.iconView.isHidden = false
            let cfg = UIImage.SymbolConfiguration(pointSize: 28, weight: .bold)
            self.iconView.image = systemImage.flatMap { UIImage(systemName: $0, withConfiguration: cfg)?.withRenderingMode(.alwaysTemplate) }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.shapeLayer.frame = self.bounds
        self.shapeLayer.path = Self.scallopPath(in: self.bounds, lobes: 12).cgPath
        self.logoView.layer.cornerRadius = self.logoView.bounds.width * 0.28
    }

    static func scallopPath(in rect: CGRect, lobes: Int) -> UIBezierPath {
        let path = UIBezierPath()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outerR = min(rect.width, rect.height) * 0.49
        let innerR = outerR * 0.87
        let steps = lobes * 16
        for i in 0...steps {
            let angle = (CGFloat(i) / CGFloat(steps)) * .pi * 2.0
            let wave = 0.5 + 0.5 * cos(angle * CGFloat(lobes))
            let r = innerR + (outerR - innerR) * wave
            let point = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.close()
        return path
    }
}

private final class AuraGramWaveLineView: UIView {
    private let trackLayer = CAShapeLayer()
    private let waveLayer = CAShapeLayer()
    private let dotLayer = CAShapeLayer()

    var progress: CGFloat = 0.25 { didSet { self.setNeedsLayout() } }
    var waveColor: UIColor = UIColor(red: 0.44, green: 0.62, blue: 0.98, alpha: 1.0) { didSet { self.setNeedsLayout() } }
    var trackColor: UIColor = UIColor(white: 1.0, alpha: 0.14) { didSet { self.setNeedsLayout() } }
    var amplitude: CGFloat = 3.2 { didSet { self.setNeedsLayout() } }
    var lineWidth: CGFloat = 3.2 { didSet { self.setNeedsLayout() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        for layer in [self.trackLayer, self.waveLayer] {
            layer.fillColor = UIColor.clear.cgColor
            layer.lineCap = .round
            layer.lineJoin = .round
            self.layer.addSublayer(layer)
        }
        self.layer.addSublayer(self.dotLayer)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let midY = self.bounds.midY
        let width = max(20.0, self.bounds.width)
        let clamped = max(0.08, min(1.0, self.progress))
        let splitX = width * clamped

        let trackPath = UIBezierPath()
        trackPath.move(to: CGPoint(x: min(width, splitX + 8.0), y: midY))
        trackPath.addLine(to: CGPoint(x: width - 4.0, y: midY))
        self.trackLayer.path = trackPath.cgPath
        self.trackLayer.strokeColor = self.trackColor.cgColor
        self.trackLayer.lineWidth = self.lineWidth
        self.trackLayer.isHidden = clamped >= 0.98

        let wavePath = UIBezierPath()
        let waveEnd = clamped >= 0.98 ? width - 4.0 : splitX
        let samples = max(24, Int(waveEnd / 2.0))
        let period: CGFloat = 22.0
        for i in 0...samples {
            let x = (CGFloat(i) / CGFloat(samples)) * max(1.0, waveEnd - 4.0) + 2.0
            let y = midY + sin((x / period) * .pi * 2.0) * self.amplitude
            if i == 0 {
                wavePath.move(to: CGPoint(x: x, y: y))
            } else {
                wavePath.addLine(to: CGPoint(x: x, y: y))
            }
        }
        self.waveLayer.path = wavePath.cgPath
        self.waveLayer.strokeColor = self.waveColor.cgColor
        self.waveLayer.lineWidth = self.lineWidth

        if clamped < 0.98 {
            self.dotLayer.isHidden = false
            self.dotLayer.fillColor = self.waveColor.cgColor
            self.dotLayer.path = UIBezierPath(ovalIn: CGRect(x: width - 6.0, y: midY - 2.5, width: 5.0, height: 5.0)).cgPath
        } else {
            self.dotLayer.isHidden = true
        }
    }
}

private final class AuraGramOnboardingButton: UIButton {
    override var isHighlighted: Bool {
        didSet {
            guard self.isHighlighted != oldValue else { return }
            guard !UIAccessibility.isReduceMotionEnabled && AuraGramAppearance.animationsEnabled else {
                UIView.performWithoutAnimation { self.transform = .identity }
                return
            }
            UIView.animate(
                withDuration: self.isHighlighted ? 0.10 : 0.18,
                delay: 0,
                options: [.allowUserInteraction, .beginFromCurrentState, .curveEaseOut],
                animations: {
                    self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.97, y: 0.97) : .identity
                }
            )
        }
    }
}

final class AuraGramOnboardingView: UIView {
    private enum ThemeMode: Int {
        case auto = 0
        case light = 1
        case dark = 2
    }

    private let backgroundBlob = UIView()
    private let cornerDecoration = AuraGramScallopBadgeView(frame: .zero)
    private let waveProgress = AuraGramWaveLineView()
    private let skipButton = AuraGramOnboardingButton(type: .system)
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let bottomBar = UIView()
    private let backButton = AuraGramOnboardingButton(type: .system)
    private let nextButton = AuraGramOnboardingButton(type: .system)
    private var nextLeadingConstraint: NSLayoutConstraint?
    private var didShowNavigation = false

    private var step: Int
    private var selectedLangCode: String
    private var selectedAccentHex: String
    private var themeMode: ThemeMode = .dark
    private var onComplete: (String) -> Void

    private let languageOptions: [(title: String, code: String)] = [
        ("Русский", "ru"),
        ("English", "en"),
        ("Қазақша", "kk"),
        ("Беларуская", "be"),
        ("Українська", "uk")
    ]

    private let accentSwatches: [String] = [
        "#6F9FF4", "#1F6D5A", "#DA3841", "#DF843B",
        "#D8BE47", "#4DC66B", "#9A67EA", "#E2559B"
    ]

    init(initialLanguageCode: String, startAtLoginStep: Bool, onComplete: @escaping (String) -> Void) {
        self.selectedLangCode = initialLanguageCode.isEmpty ? "ru" : initialLanguageCode
        self.selectedAccentHex = AuraGramAppearance.accentHex ?? "#6F9FF4"
        self.step = startAtLoginStep ? 3 : 0
        self.onComplete = onComplete
        super.init(frame: .zero)
        self.setupHierarchy()
        self.rebuild()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard self.window != nil, !self.didShowNavigation else { return }
        self.didShowNavigation = true
        guard !UIAccessibility.isReduceMotionEnabled && AuraGramAppearance.animationsEnabled else { return }

        // Animate the container separately from the buttons' press transforms.
        self.bottomBar.alpha = 0.68
        self.bottomBar.transform = CGAffineTransform(translationX: 0, y: 6)
        if !self.skipButton.isHidden {
            self.skipButton.alpha = 0.68
        }
        UIView.animate(withDuration: 0.24, delay: 0, options: [.allowUserInteraction, .curveEaseOut], animations: {
            self.bottomBar.alpha = 1
            self.bottomBar.transform = .identity
            self.skipButton.alpha = 1
        })
    }

    func updateOnComplete(_ handler: @escaping (String) -> Void) {
        self.onComplete = handler
    }

    #if AURAGRAM_PREVIEW
    func previewAdvance() { self.nextTapped() }
    func previewBack() { self.backTapped() }
    func previewAssertGeometry() {
        self.layoutIfNeeded()
        precondition(self.nextButton.bounds.height >= 44 && self.nextButton.bounds.width > 150)
        precondition(self.nextButton.frame.maxX <= self.bottomBar.bounds.width + 1)
        if !self.backButton.isHidden { precondition(self.backButton.frame.maxX + 8 < self.nextButton.frame.minX) }
    }
    #endif

    private func setupHierarchy() {
        self.backgroundBlob.isUserInteractionEnabled = false
        self.backgroundBlob.layer.cornerRadius = 180
        self.backgroundBlob.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.backgroundBlob)
        self.cornerDecoration.translatesAutoresizingMaskIntoConstraints = false
        self.cornerDecoration.alpha = 0.18
        self.cornerDecoration.configure(systemImage: "sparkles", logo: nil, color: AuraGramAppearance.effectiveAccent)
        self.insertSubview(self.cornerDecoration, aboveSubview: self.backgroundBlob)

        self.waveProgress.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.waveProgress)

        self.skipButton.setTitle("Пропустить", for: .normal)
        self.skipButton.titleLabel?.font = Self.roundedFont(14, weight: .bold)
        self.skipButton.translatesAutoresizingMaskIntoConstraints = false
        self.skipButton.addTarget(self, action: #selector(self.skipTapped), for: .touchUpInside)
        self.addSubview(self.skipButton)

        self.scrollView.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.showsVerticalScrollIndicator = false
        self.scrollView.alwaysBounceVertical = false
        self.addSubview(self.scrollView)

        self.contentStack.axis = .vertical
        self.contentStack.spacing = 14
        self.contentStack.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.addSubview(self.contentStack)

        self.bottomBar.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.bottomBar)

        let backCfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        self.backButton.setImage(UIImage(systemName: "arrow.left", withConfiguration: backCfg), for: .normal)
        self.backButton.layer.cornerRadius = 26
        self.backButton.layer.cornerCurve = .continuous
        self.backButton.translatesAutoresizingMaskIntoConstraints = false
        self.backButton.addTarget(self, action: #selector(self.backTapped), for: .touchUpInside)

        self.nextButton.layer.cornerRadius = 26
        self.nextButton.layer.cornerCurve = .continuous
        self.nextButton.accessibilityIdentifier = "Auth.Welcome.StartButton"
        self.nextButton.translatesAutoresizingMaskIntoConstraints = false
        self.nextButton.addTarget(self, action: #selector(self.nextTapped), for: .touchUpInside)

        self.bottomBar.addSubview(self.backButton)
        self.bottomBar.addSubview(self.nextButton)

        let safe = self.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            self.cornerDecoration.widthAnchor.constraint(equalToConstant: 190),
            self.cornerDecoration.heightAnchor.constraint(equalToConstant: 190),
            self.cornerDecoration.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: -65),
            self.cornerDecoration.topAnchor.constraint(equalTo: self.topAnchor, constant: -45),
            self.backgroundBlob.widthAnchor.constraint(equalToConstant: 360),
            self.backgroundBlob.heightAnchor.constraint(equalToConstant: 360),
            self.backgroundBlob.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: 120),
            self.backgroundBlob.topAnchor.constraint(equalTo: self.topAnchor, constant: -40),

            self.waveProgress.topAnchor.constraint(equalTo: safe.topAnchor, constant: 14),
            self.waveProgress.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
            self.waveProgress.trailingAnchor.constraint(equalTo: self.skipButton.leadingAnchor, constant: -16),
            self.waveProgress.heightAnchor.constraint(equalToConstant: 20),

            self.skipButton.centerYAnchor.constraint(equalTo: self.waveProgress.centerYAnchor),
            self.skipButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),

            self.scrollView.topAnchor.constraint(equalTo: self.waveProgress.bottomAnchor, constant: 14),
            self.scrollView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            self.scrollView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            self.scrollView.bottomAnchor.constraint(equalTo: self.bottomBar.topAnchor, constant: -10),

            self.contentStack.topAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.topAnchor, constant: 4),
            self.contentStack.bottomAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
            self.contentStack.leadingAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            self.contentStack.trailingAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            self.contentStack.widthAnchor.constraint(equalTo: self.scrollView.frameLayoutGuide.widthAnchor, constant: -40),

            self.bottomBar.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
            self.bottomBar.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),
            self.bottomBar.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
            self.bottomBar.heightAnchor.constraint(equalToConstant: 54),

            self.backButton.leadingAnchor.constraint(equalTo: self.bottomBar.leadingAnchor),
            self.backButton.centerYAnchor.constraint(equalTo: self.bottomBar.centerYAnchor),
            self.backButton.widthAnchor.constraint(equalToConstant: 52),
            self.backButton.heightAnchor.constraint(equalToConstant: 52),

            self.nextButton.centerYAnchor.constraint(equalTo: self.bottomBar.centerYAnchor),
            self.nextButton.trailingAnchor.constraint(equalTo: self.bottomBar.trailingAnchor),
            self.nextButton.heightAnchor.constraint(equalToConstant: 52)
        ])
    }

    private func isLightAppearance() -> Bool {
        switch self.themeMode {
        case .light: return true
        case .dark: return false
        case .auto: return self.traitCollection.userInterfaceStyle == .light
        }
    }

    private func rebuild() {
        let light = self.isLightAppearance()
        let accent = AuraGramAppearance.color(fromHex: self.selectedAccentHex) ?? UIColor(red: 0.44, green: 0.62, blue: 0.98, alpha: 1.0)
        let darkAccent = accent.withAlphaComponent(0.75)

        let isNothing = AuraGramAppearance.style == .nothing && self.step >= 2
        let bgColor = isNothing ? UIColor.black : (light ? UIColor(red: 0.95, green: 0.96, blue: 0.99, alpha: 1) : UIColor(red: 0.059, green: 0.075, blue: 0.110, alpha: 1))
        let cardColor = isNothing ? UIColor(red: 0.045, green: 0.045, blue: 0.055, alpha: 1) : (light ? UIColor(white: 1.0, alpha: 0.92) : UIColor(red: 0.102, green: 0.125, blue: 0.176, alpha: 1))
        let elevatedColor = isNothing ? UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1) : (light ? UIColor(red: 0.89, green: 0.92, blue: 0.98, alpha: 1) : UIColor(red: 0.145, green: 0.180, blue: 0.255, alpha: 1))
        let primaryText = isNothing ? UIColor.white : (light ? UIColor(red: 0.07, green: 0.09, blue: 0.14, alpha: 1) : UIColor(red: 0.95, green: 0.96, blue: 0.99, alpha: 1))
        let secondaryText = isNothing ? UIColor(white: 0.68, alpha: 1) : (light ? UIColor(red: 0.34, green: 0.39, blue: 0.48, alpha: 1) : UIColor(red: 0.66, green: 0.72, blue: 0.82, alpha: 1))
        let pillBg = light ? accent : accent.withAlphaComponent(0.88)
        let pillText = UIColor.white

        self.backgroundColor = bgColor
        self.backgroundBlob.backgroundColor = accent.withAlphaComponent(0.10)
        self.waveProgress.progress = CGFloat(self.step + 1) / 4.0
        self.waveProgress.waveColor = accent
        self.waveProgress.trackColor = light ? UIColor(white: 0.0, alpha: 0.12) : UIColor(white: 1.0, alpha: 0.14)
        self.skipButton.setTitleColor(primaryText, for: .normal)
        self.skipButton.isHidden = self.step == 3

        self.backButton.isHidden = self.step == 0
        self.backButton.backgroundColor = cardColor
        self.backButton.tintColor = primaryText

        self.nextLeadingConstraint?.isActive = false
        let leadingAnchor = self.step == 0 ? self.bottomBar.leadingAnchor : self.backButton.trailingAnchor
        let leadingConst: CGFloat = self.step == 0 ? 0 : 12
        let nextLeading = self.nextButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: leadingConst)
        nextLeading.isActive = true
        self.nextLeadingConstraint = nextLeading

        self.nextButton.backgroundColor = pillBg
        self.nextButton.setTitleColor(pillText, for: .normal)
        let nextTitle = self.step == 3 ? "Войти в аккаунт" : "Далее"
        var configuration = UIButton.Configuration.filled()
        configuration.title = nextTitle
        configuration.image = UIImage(systemName: "arrow.right")
        configuration.imagePlacement = .trailing
        configuration.imagePadding = 10
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = pillBg
        configuration.baseForegroundColor = pillText
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var result = attributes
            result.font = Self.roundedFont(16, weight: .bold)
            return result
        }
        UIView.performWithoutAnimation { self.nextButton.configuration = configuration }
        self.nextButton.titleLabel?.adjustsFontSizeToFitWidth = true
        self.nextButton.titleLabel?.minimumScaleFactor = 0.85
        self.nextButton.contentHorizontalAlignment = .center
        self.nextButton.contentVerticalAlignment = .center
        self.nextButton.titleLabel?.font = Self.roundedFont(16, weight: .bold)

        self.contentStack.arrangedSubviews.forEach {
            self.contentStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        // Badge icon + Title + Subtitle
        let badge = AuraGramScallopBadgeView(frame: .zero)
        badge.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 72),
            badge.heightAnchor.constraint(equalToConstant: 72)
        ])
        let badgeRow = UIStackView(arrangedSubviews: [badge, UIView()])
        badgeRow.axis = .horizontal
        self.contentStack.addArrangedSubview(badgeRow)

        let titleText: String
        let subText: String
        switch self.step {
        case 0:
            badge.configure(systemImage: "globe", logo: nil, color: darkAccent)
            titleText = "Добро пожаловать\nв AuraGram"
            subText = "Выберите язык. Его можно поменять позже в настройках."
        case 1:
            badge.configure(systemImage: "paintpalette.fill", logo: nil, color: darkAccent)
            titleText = "Цвет и тема"
            subText = "Акцент окрашивает кнопки, таббар, переключатели и фон интерфейса."
        case 2:
            badge.configure(systemImage: "slider.horizontal.3", logo: nil, color: darkAccent)
            titleText = "Оформление"
            subText = "Стиль системы, навигация и вид чатов. Остальное в настройках мода."
        default:
            badge.configure(systemImage: "paperplane.fill", logo: UIImage(named: "AuraGramLogo.jpg"), color: darkAccent)
            titleText = "Вход в AuraGram"
            subText = "Полный клиент Telegram с дизайном Aura, безлимитом аккаунтов и настройками мода."
        }

        let titleLabel = Self.label(titleText, size: 30, weight: .bold, color: primaryText)
        let subLabel = Self.label(subText, size: 15, weight: .medium, color: secondaryText)
        self.contentStack.addArrangedSubview(titleLabel)
        self.contentStack.addArrangedSubview(subLabel)

        switch self.step {
        case 0:
            self.buildLanguageStep(cardColor: cardColor, primaryText: primaryText, accent: accent)
        case 1:
            self.buildColorStep(cardColor: cardColor, elevatedColor: elevatedColor, primaryText: primaryText, accent: accent)
        case 2:
            self.buildStyleStep(cardColor: cardColor, elevatedColor: elevatedColor, primaryText: primaryText, secondaryText: secondaryText, accent: accent)
        default:
            self.buildLoginStep(cardColor: cardColor, elevatedColor: elevatedColor, primaryText: primaryText, secondaryText: secondaryText, accent: accent)
        }
    }

    private func buildLanguageStep(cardColor: UIColor, primaryText: UIColor, accent: UIColor) {
        let card = UIView()
        card.backgroundColor = cardColor
        card.layer.cornerRadius = 22
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor)
        ])

        for (idx, option) in self.languageOptions.enumerated() {
            let selected = self.selectedLangCode == option.code
            let row = UIControl()
            row.backgroundColor = selected ? accent.withAlphaComponent(0.85) : .clear
            row.translatesAutoresizingMaskIntoConstraints = false
            row.heightAnchor.constraint(equalToConstant: 52).isActive = true

            let lbl = Self.label(option.title, size: 16, weight: .bold, color: selected ? .white : primaryText)
            lbl.isUserInteractionEnabled = false
            lbl.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(lbl)

            if selected {
                let check = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
                check.tintColor = .white
                check.isUserInteractionEnabled = false
                check.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(check)
                NSLayoutConstraint.activate([
                    check.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
                    check.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    check.widthAnchor.constraint(equalToConstant: 22),
                    check.heightAnchor.constraint(equalToConstant: 22)
                ])
            }
            NSLayoutConstraint.activate([
                lbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
                lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor)
            ])
            row.addAction(UIAction { [weak self] _ in
                self?.selectedLangCode = option.code
                self?.rebuild()
            }, for: .touchUpInside)
            stack.addArrangedSubview(row)

            if idx < self.languageOptions.count - 1 {
                let sep = UIView()
                sep.backgroundColor = primaryText.withAlphaComponent(0.08)
                sep.translatesAutoresizingMaskIntoConstraints = false
                sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                stack.addArrangedSubview(sep)
            }
        }
        self.contentStack.addArrangedSubview(card)
    }

    private func buildColorStep(cardColor: UIColor, elevatedColor: UIColor, primaryText: UIColor, accent: UIColor) {
        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 12
        for rowIdx in 0..<2 {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 14
            row.distribution = .fillEqually
            for colIdx in 0..<4 {
                let hex = self.accentSwatches[rowIdx * 4 + colIdx]
                let color = AuraGramAppearance.color(fromHex: hex) ?? accent
                let selected = self.selectedAccentHex.caseInsensitiveCompare(hex) == .orderedSame
                let holder = UIControl()
                holder.translatesAutoresizingMaskIntoConstraints = false
                holder.heightAnchor.constraint(equalToConstant: 62).isActive = true

                if selected {
                    let badge = AuraGramScallopBadgeView(frame: .zero)
                    badge.configure(systemImage: "checkmark", logo: nil, color: color)
                    badge.translatesAutoresizingMaskIntoConstraints = false
                    holder.addSubview(badge)
                    NSLayoutConstraint.activate([
                        badge.centerXAnchor.constraint(equalTo: holder.centerXAnchor),
                        badge.centerYAnchor.constraint(equalTo: holder.centerYAnchor),
                        badge.widthAnchor.constraint(equalToConstant: 62),
                        badge.heightAnchor.constraint(equalToConstant: 62)
                    ])
                } else {
                    let circle = UIView()
                    circle.backgroundColor = color
                    circle.layer.cornerRadius = 28
                    circle.isUserInteractionEnabled = false
                    circle.translatesAutoresizingMaskIntoConstraints = false
                    holder.addSubview(circle)
                    NSLayoutConstraint.activate([
                        circle.centerXAnchor.constraint(equalTo: holder.centerXAnchor),
                        circle.centerYAnchor.constraint(equalTo: holder.centerYAnchor),
                        circle.widthAnchor.constraint(equalToConstant: 56),
                        circle.heightAnchor.constraint(equalToConstant: 56)
                    ])
                }
                holder.addAction(UIAction { [weak self] _ in
                    self?.selectedAccentHex = hex
                    AuraGramAppearance.accentHex = hex
                    self?.rebuild()
                }, for: .touchUpInside)
                row.addArrangedSubview(holder)
            }
            grid.addArrangedSubview(row)
        }
        self.contentStack.addArrangedSubview(grid)

        // Theme mode segmented row
        let themeBar = UIView()
        themeBar.backgroundColor = cardColor
        themeBar.layer.cornerRadius = 18
        themeBar.layer.cornerCurve = .continuous
        themeBar.translatesAutoresizingMaskIntoConstraints = false
        themeBar.heightAnchor.constraint(equalToConstant: 46).isActive = true

        let themeStack = UIStackView()
        themeStack.axis = .horizontal
        themeStack.spacing = 4
        themeStack.distribution = .fillEqually
        themeStack.translatesAutoresizingMaskIntoConstraints = false
        themeBar.addSubview(themeStack)
        NSLayoutConstraint.activate([
            themeStack.topAnchor.constraint(equalTo: themeBar.topAnchor, constant: 4),
            themeStack.bottomAnchor.constraint(equalTo: themeBar.bottomAnchor, constant: -4),
            themeStack.leadingAnchor.constraint(equalTo: themeBar.leadingAnchor, constant: 4),
            themeStack.trailingAnchor.constraint(equalTo: themeBar.trailingAnchor, constant: -4)
        ])

        let modes: [(ThemeMode, String, String)] = [
            (.auto, "circle.lefthalf.filled", "Авто"),
            (.light, "sun.max.fill", "Светлая"),
            (.dark, "moon.fill", "Тёмная")
        ]
        for (mode, iconName, title) in modes {
            let active = self.themeMode == mode
            var cfg = UIButton.Configuration.plain()
            cfg.image = UIImage(systemName: iconName)
            cfg.imagePadding = 6
            cfg.baseForegroundColor = active ? .white : primaryText
            var attr = AttributedString(title)
            attr.font = Self.roundedFont(13, weight: .bold)
            cfg.attributedTitle = attr
            cfg.background.backgroundColor = active ? accent : .clear
            cfg.background.cornerRadius = 14
            let btn = UIButton(configuration: cfg)
            btn.addAction(UIAction { [weak self] _ in
                self?.themeMode = mode
                self?.rebuild()
            }, for: .touchUpInside)
            themeStack.addArrangedSubview(btn)
        }
        self.contentStack.addArrangedSubview(themeBar)

        // Wave preview capsule
        let waveCard = UIView()
        waveCard.backgroundColor = elevatedColor
        waveCard.layer.cornerRadius = 28
        waveCard.layer.cornerCurve = .continuous
        waveCard.translatesAutoresizingMaskIntoConstraints = false
        waveCard.heightAnchor.constraint(equalToConstant: 64).isActive = true

        let wave = AuraGramWaveLineView()
        wave.progress = 1.0
        wave.amplitude = 6.5
        wave.lineWidth = 4.2
        wave.waveColor = accent
        wave.translatesAutoresizingMaskIntoConstraints = false
        waveCard.addSubview(wave)
        NSLayoutConstraint.activate([
            wave.leadingAnchor.constraint(equalTo: waveCard.leadingAnchor, constant: 18),
            wave.trailingAnchor.constraint(equalTo: waveCard.trailingAnchor, constant: -18),
            wave.centerYAnchor.constraint(equalTo: waveCard.centerYAnchor),
            wave.heightAnchor.constraint(equalToConstant: 26)
        ])
        self.contentStack.addArrangedSubview(waveCard)
    }

    private func buildStyleStep(cardColor: UIColor, elevatedColor: UIColor, primaryText: UIColor, secondaryText: UIColor, accent: UIColor) {
        self.addSegmentGroup(
            title: "Дизайн-система",
            options: [
                ("Material 3", AuraGramAppearance.style == .material3, { AuraGramAppearance.style = .material3 }),
                ("Liquid Glass", AuraGramAppearance.style == .liquidGlass, { AuraGramAppearance.style = .liquidGlass }),
                ("Nothing UI", AuraGramAppearance.style == .nothing, { AuraGramAppearance.style = .nothing })
            ],
            cardColor: cardColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            accent: accent
        )

        self.addSegmentGroup(
            title: "Навигация",
            options: [
                ("Плавающая панель", AuraGramAppearance.floatingDockEnabled, { AuraGramAppearance.floatingDockEnabled = true }),
                ("Классическая", !AuraGramAppearance.floatingDockEnabled, { AuraGramAppearance.floatingDockEnabled = false })
            ],
            cardColor: cardColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            accent: accent
        )

        self.addSegmentGroup(
            title: "Список чатов",
            options: [
                ("Карточки", AuraGramAppearance.chatCardsEnabled, { AuraGramAppearance.chatCardsEnabled = true }),
                ("Стандартный", !AuraGramAppearance.chatCardsEnabled, { AuraGramAppearance.chatCardsEnabled = false })
            ],
            cardColor: cardColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            accent: accent
        )
    }

    private func addSegmentGroup(title: String, options: [(String, Bool, () -> Void)], cardColor: UIColor, primaryText: UIColor, secondaryText: UIColor, accent: UIColor) {
        let lbl = Self.label(title, size: 13, weight: .bold, color: secondaryText)
        self.contentStack.addArrangedSubview(lbl)

        let bar = UIView()
        bar.backgroundColor = cardColor
        bar.layer.cornerRadius = 18
        bar.layer.cornerCurve = .continuous
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.heightAnchor.constraint(equalToConstant: 46).isActive = true

        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 4
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: bar.topAnchor, constant: 4),
            row.bottomAnchor.constraint(equalTo: bar.bottomAnchor, constant: -4),
            row.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 4),
            row.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -4)
        ])

        for (optTitle, active, action) in options {
            var cfg = UIButton.Configuration.plain()
            cfg.baseForegroundColor = active ? .white : primaryText
            var attr = AttributedString(optTitle)
            attr.font = Self.roundedFont(12, weight: .bold)
            cfg.attributedTitle = attr
            cfg.background.backgroundColor = active ? accent : .clear
            cfg.background.cornerRadius = 14
            let btn = UIButton(configuration: cfg)
            btn.addAction(UIAction { [weak self] _ in
                action()
                self?.rebuild()
            }, for: .touchUpInside)
            row.addArrangedSubview(btn)
        }
        self.contentStack.addArrangedSubview(bar)
    }

    private func buildLoginStep(cardColor: UIColor, elevatedColor: UIColor, primaryText: UIColor, secondaryText: UIColor, accent: UIColor) {
        let features: [(String, String, String)] = [
            ("person.2.badge.plus", "Безлимит аккаунтов", "Добавляй столько аккаунтов, сколько нужно — ограничение 3/4 снято."),
            ("paintpalette.fill", "Темы и Bento-настройки", "Material 3, Liquid Glass, Nothing UI, плавающий таббар и форма аватарок."),
            ("rectangle.grid.1x2.fill", "Карточный список чатов", "Обновлённый вид чатов и папок сверху, всё настраивается в «Настройках мода».")
        ]
        for (icon, title, desc) in features {
            let card = UIView()
            card.backgroundColor = cardColor
            card.layer.cornerRadius = 20
            card.layer.cornerCurve = .continuous
            card.translatesAutoresizingMaskIntoConstraints = false

            let badge = UIView()
            badge.backgroundColor = elevatedColor
            badge.layer.cornerRadius = 14
            badge.translatesAutoresizingMaskIntoConstraints = false

            let iv = UIImageView(image: UIImage(systemName: icon))
            iv.tintColor = accent
            iv.contentMode = .scaleAspectFit
            iv.translatesAutoresizingMaskIntoConstraints = false
            badge.addSubview(iv)

            let titleLbl = Self.label(title, size: 15, weight: .bold, color: primaryText)
            let descLbl = Self.label(desc, size: 12, weight: .medium, color: secondaryText)
            let stack = UIStackView(arrangedSubviews: [titleLbl, descLbl])
            stack.axis = .vertical
            stack.spacing = 2
            stack.translatesAutoresizingMaskIntoConstraints = false

            card.addSubview(badge)
            card.addSubview(stack)
            NSLayoutConstraint.activate([
                badge.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
                badge.centerYAnchor.constraint(equalTo: card.centerYAnchor),
                badge.widthAnchor.constraint(equalToConstant: 36),
                badge.heightAnchor.constraint(equalToConstant: 36),
                iv.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
                iv.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
                iv.widthAnchor.constraint(equalToConstant: 18),
                iv.heightAnchor.constraint(equalToConstant: 18),

                stack.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 12),
                stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
                stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
                stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12)
            ])
            self.contentStack.addArrangedSubview(card)
        }
    }

    @objc private func skipTapped() {
        AuraGramAppearance.onboardingCompleted = true
        self.onComplete(self.selectedLangCode)
    }

    @objc private func backTapped() {
        if self.step > 0 {
            self.step -= 1
            self.transitionPage(direction: -1)
        }
    }

    @objc private func nextTapped() {
        if self.step < 3 {
            self.step += 1
            self.transitionPage(direction: 1)
        } else {
            AuraGramAppearance.onboardingCompleted = true
            self.onComplete(self.selectedLangCode)
        }
    }

    private func transitionPage(direction: CGFloat) {
        let animate = !UIAccessibility.isReduceMotionEnabled && AuraGramAppearance.animationsEnabled
        guard animate else {
            self.rebuild()
            self.scrollView.setContentOffset(.zero, animated: false)
            self.layoutIfNeeded()
            self.cornerDecoration.transform = CGAffineTransform(rotationAngle: CGFloat(self.step) * .pi / 4)
            self.backgroundBlob.transform = CGAffineTransform(translationX: CGFloat(self.step % 2) * -35, y: CGFloat(self.step) * 12)
            return
        }
        self.nextButton.isUserInteractionEnabled = false
        self.backButton.isUserInteractionEnabled = false
        self.skipButton.isUserInteractionEnabled = false
        self.scrollView.isUserInteractionEnabled = false
        // Keep the previous page visible while laying out the next. The two
        // opaque text regions travel as adjacent pages, never cross-fading.
        let previous = self.scrollView.snapshotView(afterScreenUpdates: false)
        let travel = direction * self.scrollView.bounds.width
        if let previous {
            previous.frame = self.scrollView.frame
            previous.isUserInteractionEnabled = false
            self.scrollView.superview?.insertSubview(previous, aboveSubview: self.scrollView)
        }
        UIView.performWithoutAnimation {
            self.rebuild()
            self.scrollView.setContentOffset(.zero, animated: false)
            self.layoutIfNeeded()
            self.scrollView.transform = CGAffineTransform(translationX: previous == nil ? direction * 24 : travel, y: 0)
        }
        UIView.animate(withDuration: 0.36, delay: 0, usingSpringWithDamping: 0.94, initialSpringVelocity: 0, options: [.beginFromCurrentState], animations: {
            self.cornerDecoration.transform = CGAffineTransform(rotationAngle: CGFloat(self.step) * .pi / 4)
            self.backgroundBlob.transform = CGAffineTransform(translationX: CGFloat(self.step % 2) * -35, y: CGFloat(self.step) * 12)
            previous?.transform = CGAffineTransform(translationX: -travel, y: 0)
            self.scrollView.transform = .identity
        }, completion: { _ in
            previous?.removeFromSuperview()
            self.nextButton.isUserInteractionEnabled = true
            self.backButton.isUserInteractionEnabled = true
            self.skipButton.isUserInteractionEnabled = true
            self.scrollView.isUserInteractionEnabled = true
        })
    }

    private static func roundedFont(_ size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        let design: UIFontDescriptor.SystemDesign = AuraGramAppearance.style == .nothing ? .monospaced : .rounded
        if let desc = base.fontDescriptor.withDesign(design) {
            return UIFont(descriptor: desc, size: size)
        }
        return base
    }

    private static func label(_ text: String, size: CGFloat, weight: UIFont.Weight, color: UIColor) -> UILabel {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = self.roundedFont(size, weight: weight)
        lbl.textColor = color
        lbl.numberOfLines = 0
        lbl.setContentCompressionResistancePriority(.required, for: .vertical)
        return lbl
    }
}
