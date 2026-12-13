// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramPresentationData
#endif

/// A nickname label that paints the selected two-stop gradient over its glyphs.
/// The plain rendering is drawn first, so a missing gradient never hides the text.
final class AuraGramGradientLabel: UILabel {
    var gradientStartColor: UIColor? {
        didSet { self.setNeedsDisplay() }
    }
    var gradientEndColor: UIColor? {
        didSet { self.setNeedsDisplay() }
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect)
        guard let start = self.gradientStartColor,
              let end = self.gradientEndColor,
              start != end,
              let text = self.text, !text.isEmpty,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: colorSpace, colors: [start.cgColor, end.cgColor] as CFArray, locations: [0.0, 1.0]),
              let context = UIGraphicsGetCurrentContext() else {
            return
        }
        UIGraphicsBeginImageContextWithOptions(rect.size, false, 0.0)
        super.drawText(in: CGRect(origin: CGPoint(), size: rect.size))
        let rendered = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        guard let mask = rendered?.cgImage else { return }
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.minY)
        context.clip(to: CGRect(origin: CGPoint(), size: rect.size), mask: mask)
        context.drawLinearGradient(gradient, start: CGPoint(x: 0.0, y: rect.height * 0.5), end: CGPoint(x: rect.width, y: rect.height * 0.5), options: [])
        context.restoreGState()
    }
}

/// One collectible card: gradient backdrop, symbol, name, number, rarity and the
/// active state. Used both in the "Мои NFT" grid and in the passport.
final class AuraGramNFTView: UIControl {
    private let nft: AuraGramVisualNFT
    private let palette: AuraGramThemePalette
    private let artView = UIView()
    private let artGradient = CAGradientLayer()
    private let symbolView = UIImageView()
    private let nameLabel = UILabel()
    private let metaLabel = UILabel()
    private let checkmarkView = UIImageView()

    var isActive: Bool = false {
        didSet { self.updateActiveState() }
    }

    init(nft: AuraGramVisualNFT, palette: AuraGramThemePalette) {
        self.nft = nft
        self.palette = palette
        super.init(frame: .zero)
        self.setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.artGradient.frame = self.artView.bounds
    }

    private func setup() {
        let accent = AuraGramAppearance.color(fromHex: self.nft.accentHex) ?? self.palette.accent
        let backdrop = AuraGramAppearance.color(fromHex: self.nft.backdropHex) ?? self.palette.cardElevated

        self.translatesAutoresizingMaskIntoConstraints = false
        self.backgroundColor = self.palette.card
        self.layer.cornerRadius = 20
        self.layer.cornerCurve = .continuous
        self.layer.borderWidth = 0.5
        self.layer.borderColor = self.palette.border.cgColor
        self.heightAnchor.constraint(equalToConstant: 186).isActive = true
        self.isAccessibilityElement = true
        self.accessibilityTraits = .button
        self.accessibilityLabel = "\(self.nft.name), номер \(self.nft.number), \(self.nft.rarity)"

        self.artView.translatesAutoresizingMaskIntoConstraints = false
        self.artView.layer.cornerRadius = 14
        self.artView.layer.cornerCurve = .continuous
        self.artView.clipsToBounds = true
        self.addSubview(self.artView)

        self.artGradient.colors = [backdrop.cgColor, backdrop.withAlphaComponent(0.35).cgColor]
        self.artGradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        self.artGradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        self.artView.layer.addSublayer(self.artGradient)

        self.symbolView.image = AuraGramUI.iconImage(self.nft.symbolName, pointSize: 34, weight: .bold)
        self.symbolView.tintColor = accent
        self.symbolView.contentMode = .scaleAspectFit
        self.symbolView.layer.shadowColor = accent.cgColor
        self.symbolView.layer.shadowOpacity = 0.65
        self.symbolView.layer.shadowRadius = 10
        self.symbolView.layer.shadowOffset = CGSize()
        self.symbolView.translatesAutoresizingMaskIntoConstraints = false
        self.artView.addSubview(self.symbolView)

        self.checkmarkView.image = AuraGramUI.iconImage("checkmark.circle.fill", pointSize: 16, weight: .bold)
        self.checkmarkView.tintColor = accent
        self.checkmarkView.translatesAutoresizingMaskIntoConstraints = false
        self.artView.addSubview(self.checkmarkView)

        self.nameLabel.numberOfLines = 2
        self.nameLabel.font = AuraGramUI.font(13, weight: .bold)
        self.nameLabel.textColor = self.palette.primaryText
        self.nameLabel.text = self.nft.name
        self.nameLabel.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.nameLabel)

        self.metaLabel.numberOfLines = 1
        self.metaLabel.font = AuraGramUI.font(11, weight: .medium)
        self.metaLabel.textColor = self.palette.secondaryText
        self.metaLabel.text = "#\(self.nft.number) · \(self.nft.rarity)"
        self.metaLabel.adjustsFontSizeToFitWidth = true
        self.metaLabel.minimumScaleFactor = 0.8
        self.metaLabel.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.metaLabel)

        NSLayoutConstraint.activate([
            self.artView.topAnchor.constraint(equalTo: self.topAnchor, constant: 8),
            self.artView.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 8),
            self.artView.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -8),
            self.artView.heightAnchor.constraint(equalToConstant: 96),

            self.symbolView.centerXAnchor.constraint(equalTo: self.artView.centerXAnchor),
            self.symbolView.centerYAnchor.constraint(equalTo: self.artView.centerYAnchor),
            self.symbolView.widthAnchor.constraint(equalToConstant: 46),
            self.symbolView.heightAnchor.constraint(equalToConstant: 46),

            self.checkmarkView.topAnchor.constraint(equalTo: self.artView.topAnchor, constant: 6),
            self.checkmarkView.trailingAnchor.constraint(equalTo: self.artView.trailingAnchor, constant: -6),
            self.checkmarkView.widthAnchor.constraint(equalToConstant: 18),
            self.checkmarkView.heightAnchor.constraint(equalToConstant: 18),

            self.nameLabel.topAnchor.constraint(equalTo: self.artView.bottomAnchor, constant: 9),
            self.nameLabel.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 12),
            self.nameLabel.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -12),

            self.metaLabel.topAnchor.constraint(equalTo: self.nameLabel.bottomAnchor, constant: 3),
            self.metaLabel.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 12),
            self.metaLabel.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -12),
            self.metaLabel.bottomAnchor.constraint(lessThanOrEqualTo: self.bottomAnchor, constant: -10)
        ])

        self.updateActiveState()
    }

    private func updateActiveState() {
        let accent = AuraGramAppearance.color(fromHex: self.nft.accentHex) ?? self.palette.accent
        self.layer.borderWidth = self.isActive ? 2.0 : 0.5
        self.layer.borderColor = (self.isActive ? accent : self.palette.border).cgColor
        self.checkmarkView.isHidden = !self.isActive
    }
}

/// Small capsule with the badge symbol and title, used in the passport header.
final class AuraGramBadgeChipView: UIView {
    init(badge: AuraGramBadgeInfo, palette: AuraGramThemePalette) {
        super.init(frame: .zero)
        let color = AuraGramAppearance.color(fromHex: badge.colorHex) ?? palette.accent
        self.translatesAutoresizingMaskIntoConstraints = false
        self.backgroundColor = color.withAlphaComponent(0.16)
        self.layer.cornerRadius = 11
        self.layer.cornerCurve = .continuous
        self.layer.borderWidth = 0.5
        self.layer.borderColor = color.withAlphaComponent(0.45).cgColor

        let icon = UIImageView(image: AuraGramUI.iconImage(badge.iconName, pointSize: 10, weight: .bold))
        icon.tintColor = color
        icon.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(icon)

        let label = UILabel()
        label.text = badge.title
        label.font = AuraGramUI.font(11, weight: .bold)
        label.textColor = color
        label.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(label)

        NSLayoutConstraint.activate([
            self.heightAnchor.constraint(equalToConstant: 22),
            icon.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 8),
            icon.centerYAnchor.constraint(equalTo: self.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 12),
            icon.heightAnchor.constraint(equalToConstant: 12),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 4),
            label.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -9),
            label.centerYAnchor.constraint(equalTo: self.centerYAnchor)
        ])
        self.isAccessibilityElement = true
        self.accessibilityLabel = "Бейдж \(badge.title)"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// The cosmetics passport: avatar with the frame ring, gradient nickname, badge
/// and the active visual NFT. It is the single place where the collected
/// cosmetics are actually drawn, so it is used by both the hub and the
/// "Мои бейджи" page.
final class AuraGramPassportView: UIView {
    private let palette: AuraGramThemePalette
    private let profile: AuraGramUserCosmeticsProfile
    private let displayName: String
    private let avatarView = UIView()
    private let avatarRing = CAGradientLayer()
    private let avatarRingMask = CAShapeLayer()
    private let initialLabel = UILabel()
    private let nameLabel = AuraGramGradientLabel()

    init(displayName: String, profile: AuraGramUserCosmeticsProfile, palette: AuraGramThemePalette) {
        self.displayName = displayName
        self.profile = profile
        self.palette = palette
        super.init(frame: .zero)
        self.setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.avatarRing.frame = self.avatarView.bounds
        self.avatarRingMask.frame = self.avatarView.bounds
        let lineWidth: CGFloat = 3.0
        let rect = self.avatarView.bounds.insetBy(dx: lineWidth / 2.0, dy: lineWidth / 2.0)
        self.avatarRingMask.path = AuraGramAvatarShape.bezierPath(in: rect).cgPath
        self.avatarRingMask.lineWidth = lineWidth
        self.avatarRingMask.fillColor = UIColor.clear.cgColor
        self.avatarRingMask.strokeColor = UIColor.white.cgColor
        self.avatarRing.mask = self.avatarRingMask
    }

    private func setup() {
        self.translatesAutoresizingMaskIntoConstraints = false

        let frameInfo = AuraGramCosmetics.frames.first(where: { $0.id == self.profile.activeFrameId })
        let ringStart = frameInfo.flatMap { AuraGramAppearance.color(fromHex: $0.startHex) }
        let ringEnd = frameInfo.flatMap { AuraGramAppearance.color(fromHex: $0.endHex) }

        self.avatarView.translatesAutoresizingMaskIntoConstraints = false
        self.avatarView.backgroundColor = self.palette.cardElevated
        self.avatarView.layer.cornerRadius = 34
        self.avatarView.layer.cornerCurve = .continuous
        self.avatarView.layer.borderWidth = frameInfo == nil || frameInfo?.id == "none" ? 0.5 : 0.0
        self.avatarView.layer.borderColor = self.palette.border.cgColor
        self.addSubview(self.avatarView)

        if let start = ringStart, let end = ringEnd, frameInfo?.id != "none" {
            self.avatarRing.colors = [start.cgColor, end.cgColor]
            self.avatarRing.startPoint = CGPoint(x: 0.0, y: 0.0)
            self.avatarRing.endPoint = CGPoint(x: 1.0, y: 1.0)
            self.avatarRing.frame = self.avatarView.bounds
            self.avatarView.layer.addSublayer(self.avatarRing)
        } else {
            self.avatarRing.isHidden = true
        }

        self.initialLabel.text = String(self.displayName.prefix(1)).uppercased()
        self.initialLabel.font = AuraGramUI.font(26, weight: .bold)
        self.initialLabel.textColor = self.palette.accent
        self.initialLabel.textAlignment = .center
        self.initialLabel.translatesAutoresizingMaskIntoConstraints = false
        self.avatarView.addSubview(self.initialLabel)

        let gradientInfo = AuraGramCosmetics.gradients.first(where: { $0.id == self.profile.activeGradientId })
        let gradientStart = gradientInfo.flatMap { AuraGramAppearance.color(fromHex: $0.startHex) }
        let gradientEnd = gradientInfo.flatMap { AuraGramAppearance.color(fromHex: $0.endHex) }
        let solidColor = AuraGramAppearance.color(fromHex: AuraGramAppearance.nicknameColorHex) ?? self.palette.accent

        self.nameLabel.text = self.displayName
        self.nameLabel.font = AuraGramUI.font(21, weight: .bold)
        self.nameLabel.textAlignment = .center
        self.nameLabel.numberOfLines = 1
        self.nameLabel.adjustsFontSizeToFitWidth = true
        self.nameLabel.minimumScaleFactor = 0.75
        self.nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        self.nameLabel.textColor = gradientStart ?? solidColor
        if let start = gradientStart, let end = gradientEnd, gradientInfo?.id != "solid" {
            self.nameLabel.gradientStartColor = start
            self.nameLabel.gradientEndColor = end
        }

        let nameRow = UIStackView()
        nameRow.axis = .horizontal
        nameRow.alignment = .center
        nameRow.spacing = 6
        nameRow.translatesAutoresizingMaskIntoConstraints = false
        nameRow.addArrangedSubview(self.nameLabel)
        if let badge = AuraGramCosmetics.badges.first(where: { $0.id == self.profile.activeBadgeId }) {
            nameRow.addArrangedSubview(AuraGramBadgeChipView(badge: badge, palette: self.palette))
        }
        if self.profile.fakePremium {
            let star = UIImageView(image: AuraGramUI.iconImage("star.fill", pointSize: 14, weight: .bold))
            star.tintColor = UIColor(red: 0.64, green: 0.48, blue: 1.0, alpha: 1.0)
            star.translatesAutoresizingMaskIntoConstraints = false
            star.widthAnchor.constraint(equalToConstant: 16).isActive = true
            star.heightAnchor.constraint(equalToConstant: 16).isActive = true
            nameRow.addArrangedSubview(star)
        }
        self.addSubview(nameRow)

        let subtitle: UILabel
        var caption = self.profile.customTitle ?? "Локальная косметика AuraGram"
        if let stars = self.profile.fakeStarsDisplay {
            caption += " · \(stars) ★"
        }
        let hasCustomTitle = !(self.profile.customTitle ?? "").isEmpty
        subtitle = AuraGramUI.label(caption, size: 12, weight: .semibold, color: hasCustomTitle ? self.palette.accent : self.palette.mutedText, lines: 1, align: .center)
        subtitle.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(subtitle)

        let nftView: UIView
        if let nft = self.profile.visualNFTs.first(where: { $0.id == self.profile.activeNFTId }) ?? self.profile.visualNFTs.first {
            let accent = AuraGramAppearance.color(fromHex: nft.accentHex) ?? self.palette.accent
            let capsule = UIView()
            capsule.translatesAutoresizingMaskIntoConstraints = false
            capsule.backgroundColor = accent.withAlphaComponent(0.14)
            capsule.layer.cornerRadius = 13
            capsule.layer.cornerCurve = .continuous
            capsule.layer.borderWidth = 0.5
            capsule.layer.borderColor = accent.withAlphaComponent(0.4).cgColor
            let icon = UIImageView(image: AuraGramUI.iconImage(nft.symbolName, pointSize: 11, weight: .bold))
            icon.tintColor = accent
            icon.translatesAutoresizingMaskIntoConstraints = false
            capsule.addSubview(icon)
            let label = AuraGramUI.label("\(nft.name) #\(nft.number)", size: 11, weight: .bold, color: accent, lines: 1, align: .center)
            label.translatesAutoresizingMaskIntoConstraints = false
            capsule.addSubview(label)
            NSLayoutConstraint.activate([
                capsule.heightAnchor.constraint(equalToConstant: 26),
                icon.leadingAnchor.constraint(equalTo: capsule.leadingAnchor, constant: 9),
                icon.centerYAnchor.constraint(equalTo: capsule.centerYAnchor),
                icon.widthAnchor.constraint(equalToConstant: 13),
                icon.heightAnchor.constraint(equalToConstant: 13),
                label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 5),
                label.trailingAnchor.constraint(equalTo: capsule.trailingAnchor, constant: -11),
                label.centerYAnchor.constraint(equalTo: capsule.centerYAnchor)
            ])
            nftView = capsule
        } else {
            nftView = AuraGramUI.label("NFT не выбран", size: 11, weight: .medium, color: self.palette.mutedText, lines: 1, align: .center)
        }
        nftView.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(nftView)

        NSLayoutConstraint.activate([
            self.avatarView.topAnchor.constraint(equalTo: self.topAnchor, constant: 2),
            self.avatarView.centerXAnchor.constraint(equalTo: self.centerXAnchor),
            self.avatarView.widthAnchor.constraint(equalToConstant: 68),
            self.avatarView.heightAnchor.constraint(equalToConstant: 68),

            self.initialLabel.centerXAnchor.constraint(equalTo: self.avatarView.centerXAnchor),
            self.initialLabel.centerYAnchor.constraint(equalTo: self.avatarView.centerYAnchor),

            nameRow.topAnchor.constraint(equalTo: self.avatarView.bottomAnchor, constant: 10),
            nameRow.centerXAnchor.constraint(equalTo: self.centerXAnchor),
            nameRow.leadingAnchor.constraint(greaterThanOrEqualTo: self.leadingAnchor, constant: 4),
            nameRow.trailingAnchor.constraint(lessThanOrEqualTo: self.trailingAnchor, constant: -4),

            subtitle.topAnchor.constraint(equalTo: nameRow.bottomAnchor, constant: 3),
            subtitle.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 4),
            subtitle.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -4),

            nftView.topAnchor.constraint(equalTo: subtitle.bottomAnchor, constant: 9),
            nftView.centerXAnchor.constraint(equalTo: self.centerXAnchor),
            nftView.bottomAnchor.constraint(equalTo: self.bottomAnchor, constant: -2)
        ])
    }
}
