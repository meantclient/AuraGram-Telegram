// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramPresentationData
#endif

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
