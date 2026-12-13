// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramPresentationData
#endif

struct AuraGramSettingsEnvironment {
    var userDisplayName: String
    var username: String?
    var languageName: String
    var isPersonalTest: Bool
    var onClose: () -> Void
    var onPop: () -> Void
    var onOpenSection: (AuraGramDestinationID) -> Void
    var onOpenURL: (String) -> Void
    var onThemeChanged: () -> Void
    var onPresent: (UIViewController) -> Void
    var onShareText: (String, UIView) -> Void
}

private struct AuraGramSearchEntry {
    let icon: String
    let title: String
    let subtitle: String
    let keywords: String
    let action: () -> Void
}

private func makeGroupedCard(rows: [UIView], palette: AuraGramThemePalette) -> UIView {
    let card = AuraGramUI.makeCard(palette: palette, radius: 22)
    let stack = UIStackView()
    stack.axis = .vertical
    stack.spacing = 0
    stack.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(stack)
    for (idx, row) in rows.enumerated() {
        stack.addArrangedSubview(row)
        if idx < rows.count - 1 {
            let sep = UIView()
            sep.backgroundColor = palette.separator
            sep.translatesAutoresizingMaskIntoConstraints = false
            sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
            let holder = UIView()
            holder.translatesAutoresizingMaskIntoConstraints = false
            holder.addSubview(sep)
            NSLayoutConstraint.activate([
                sep.leadingAnchor.constraint(equalTo: holder.leadingAnchor, constant: 60),
                sep.trailingAnchor.constraint(equalTo: holder.trailingAnchor, constant: -16),
                sep.topAnchor.constraint(equalTo: holder.topAnchor),
                sep.bottomAnchor.constraint(equalTo: holder.bottomAnchor)
            ])
            stack.addArrangedSubview(holder)
        }
    }
    NSLayoutConstraint.activate([
        stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 2),
        stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -2),
        stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
        stack.trailingAnchor.constraint(equalTo: card.trailingAnchor)
    ])
    return card
}

private func showInfoSheet(title: String, message: String, env: AuraGramSettingsEnvironment) {
    let modal = AuraGramModalAlertController(
        title: title,
        message: message,
        actions: [(title: "Понятно", isPrimary: true, isDestructive: false, handler: nil)]
    )
    env.onPresent(modal)
}

private func showColorPicker(title: String, initialHex: String, env: AuraGramSettingsEnvironment, onSave: @escaping (String) -> Void) {
    let palette = AuraGramThemePalette.current()
    let picker = AuraGramColorPickerBodyView(initialHex: initialHex, palette: palette)
    let modal = AuraGramModalAlertController(
        title: title,
        message: nil,
        bodyView: picker,
        actions: [
            (title: "Применить", isPrimary: true, isDestructive: false, handler: {
                onSave(picker.selectedHex)
            }),
            (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
        ]
    )
    env.onPresent(modal)
}

final class AuraGramHubView: UIView, UITextFieldDelegate {
    private let backdrop = AuraGramBackdropView()
    private let topBar = UIView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let searchField = UITextField()
    private let searchResultsStack = UIStackView()
    private let bentoStack = UIStackView()
    private var env: AuraGramSettingsEnvironment
    private var appearanceObserver: NSObjectProtocol?

    init(environment: AuraGramSettingsEnvironment) {
        self.env = environment
        super.init(frame: .zero)
        self.setupLayout()
        self.rebuild()
        self.appearanceObserver = NotificationCenter.default.addObserver(forName: AuraGramAppearance.changed, object: nil, queue: .main) { [weak self] note in
            if note.userInfo?[AuraGramAppearance.toggleChangeKey] as? Bool == true {
                return
            }
            self?.rebuild()
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let observer = self.appearanceObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func updateEnvironment(_ environment: AuraGramSettingsEnvironment) {
        self.env = environment
        self.rebuild()
    }

    private func setupLayout() {
        self.backdrop.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.backdrop)

        self.topBar.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.topBar)

        self.scrollView.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.alwaysBounceVertical = true
        self.scrollView.keyboardDismissMode = .onDrag
        self.scrollView.showsVerticalScrollIndicator = false
        self.addSubview(self.scrollView)

        self.contentStack.axis = .vertical
        self.contentStack.spacing = 12
        self.contentStack.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.addSubview(self.contentStack)

        self.searchField.delegate = self
        self.searchField.returnKeyType = .search
        self.searchField.clearButtonMode = .whileEditing
        self.searchField.addTarget(self, action: #selector(self.searchChanged), for: .editingChanged)

        self.searchResultsStack.axis = .vertical
        self.searchResultsStack.spacing = 10
        self.searchResultsStack.isHidden = true

        self.bentoStack.axis = .vertical
        self.bentoStack.spacing = 12

        let safe = self.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            self.backdrop.topAnchor.constraint(equalTo: self.topAnchor),
            self.backdrop.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            self.backdrop.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            self.backdrop.trailingAnchor.constraint(equalTo: self.trailingAnchor),

            self.topBar.topAnchor.constraint(equalTo: safe.topAnchor, constant: 4),
            self.topBar.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            self.topBar.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            self.topBar.heightAnchor.constraint(equalToConstant: 52),

            self.scrollView.topAnchor.constraint(equalTo: self.topBar.bottomAnchor),
            self.scrollView.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            self.scrollView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            self.scrollView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),

            self.contentStack.topAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.topAnchor, constant: 6),
            self.contentStack.bottomAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            self.contentStack.leadingAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            self.contentStack.trailingAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            self.contentStack.widthAnchor.constraint(equalTo: self.scrollView.frameLayoutGuide.widthAnchor, constant: -32)
        ])
    }

    func rebuild() {
        let palette = AuraGramThemePalette.current()
        self.backdrop.applyPalette(palette)

        self.topBar.subviews.forEach { $0.removeFromSuperview() }
        let closeBtn = AuraGramUI.circleButton(systemName: "xmark", palette: palette, accessibilityLabel: "Закрыть")
        closeBtn.addAction(UIAction { [weak self] _ in self?.env.onClose() }, for: .touchUpInside)
        let titleLabel = AuraGramUI.label("Настройки мода", size: 20, weight: .bold, color: palette.primaryText, lines: 1, align: .center)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        self.topBar.addSubview(closeBtn)
        self.topBar.addSubview(titleLabel)
        NSLayoutConstraint.activate([
            closeBtn.leadingAnchor.constraint(equalTo: self.topBar.leadingAnchor, constant: 16),
            closeBtn.centerYAnchor.constraint(equalTo: self.topBar.centerYAnchor),
            titleLabel.centerXAnchor.constraint(equalTo: self.topBar.centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: self.topBar.centerYAnchor)
        ])

        self.contentStack.arrangedSubviews.forEach {
            self.contentStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        self.bentoStack.arrangedSubviews.forEach {
            self.bentoStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        // Search bar
        let searchBox = AuraGramUI.makeCard(palette: palette, radius: 22, background: palette.card)
        let glassIcon = UIImageView(image: AuraGramUI.iconImage("magnifyingglass", pointSize: 16, weight: .medium))
        glassIcon.tintColor = palette.secondaryText
        glassIcon.translatesAutoresizingMaskIntoConstraints = false
        self.searchField.translatesAutoresizingMaskIntoConstraints = false
        self.searchField.textColor = palette.primaryText
        self.searchField.tintColor = palette.accent
        self.searchField.font = AuraGramUI.font(15, weight: .medium)
        self.searchField.attributedPlaceholder = NSAttributedString(
            string: "Поиск функций",
            attributes: [.foregroundColor: palette.secondaryText, .font: AuraGramUI.font(15, weight: .medium)]
        )
        searchBox.addSubview(glassIcon)
        searchBox.addSubview(self.searchField)
        NSLayoutConstraint.activate([
            searchBox.heightAnchor.constraint(equalToConstant: 46),
            glassIcon.leadingAnchor.constraint(equalTo: searchBox.leadingAnchor, constant: 16),
            glassIcon.centerYAnchor.constraint(equalTo: searchBox.centerYAnchor),
            glassIcon.widthAnchor.constraint(equalToConstant: 18),
            glassIcon.heightAnchor.constraint(equalToConstant: 18),
            self.searchField.leadingAnchor.constraint(equalTo: glassIcon.trailingAnchor, constant: 10),
            self.searchField.trailingAnchor.constraint(equalTo: searchBox.trailingAnchor, constant: -14),
            self.searchField.topAnchor.constraint(equalTo: searchBox.topAnchor),
            self.searchField.bottomAnchor.constraint(equalTo: searchBox.bottomAnchor)
        ])
        self.contentStack.addArrangedSubview(searchBox)
        self.contentStack.addArrangedSubview(self.searchResultsStack)
        self.contentStack.addArrangedSubview(self.bentoStack)

        // 1. Product brand header and the cosmetics passport
        self.bentoStack.addArrangedSubview(self.makeBrandHeader(palette: palette))
        self.bentoStack.addArrangedSubview(self.makePassportCard(palette: palette))
        self.bentoStack.addArrangedSubview(self.makeNavTile(icon: "bag.fill", title: "Рынок AuraGram · звёзды Aura", palette: palette, action: { [weak self] in self?.env.onOpenSection(.market) }))

        // 2. Quick 3-column row: Канал / Создатели / О моде
        let quickRow = UIStackView()
        quickRow.axis = .horizontal
        quickRow.spacing = 10
        quickRow.distribution = .fillEqually
        let channelBtn = self.makeSquareTile(icon: "paperplane.fill", title: "Канал", background: palette.cardElevated, textColor: palette.primaryText, iconColor: palette.primaryText, palette: palette) { [weak self] in
            self?.env.onOpenURL("https://t.me/auragrammod")
        }
        let creatorsBtn = self.makeSquareTile(icon: "person.2.fill", title: "Создатели", background: palette.card, textColor: palette.primaryText, iconColor: palette.primaryText, palette: palette) { [weak self] in
            guard let self else { return }
            showInfoSheet(
                title: "Создатели AuraGram",
                message: "@yuanqisup\nянки — @itz_yuanqi\nснежный -w- — @aurasnowy\n\nКанал проекта: @auragrammod",
                env: self.env
            )
        }
        let aboutBtn = self.makeSquareTile(icon: "info.circle", title: "О моде", background: palette.mintTile, textColor: palette.mintTileText, iconColor: palette.mintTileText, palette: palette) { [weak self] in
            self?.env.onOpenSection(.advanced)
        }
        quickRow.addArrangedSubview(channelBtn)
        quickRow.addArrangedSubview(creatorsBtn)
        quickRow.addArrangedSubview(aboutBtn)
        self.bentoStack.addArrangedSubview(quickRow)

        // 3. 2x2 Quick Bento Cards
        let row1 = UIStackView()
        row1.axis = .horizontal
        row1.spacing = 12
        row1.distribution = .fillEqually

        let dockTile = self.makeToggleTile(
            title: "Плавающий таббар",
            isOn: AuraGramAppearance.floatingDockEnabled,
            palette: palette
        ) { newValue in
            AuraGramAppearance.floatingDockEnabled = newValue
        }
        let chatsTile = self.makeNavTile(icon: "bubble.left.and.bubble.right.fill", title: "Чаты и папки", palette: palette) { [weak self] in
            self?.env.onOpenSection(.chats)
        }
        row1.addArrangedSubview(dockTile)
        row1.addArrangedSubview(chatsTile)
        self.bentoStack.addArrangedSubview(row1)

        let row2 = UIStackView()
        row2.axis = .horizontal
        row2.spacing = 12
        row2.distribution = .fillEqually

        let privacyTile = self.makeNavTile(icon: "shield.fill", title: "Приватность", palette: palette) { [weak self] in
            self?.env.onOpenSection(.privacy)
        }
        let animTile = self.makeToggleTile(
            title: "Анимации",
            isOn: AuraGramAppearance.animationsEnabled,
            palette: palette
        ) { newValue in
            AuraGramAppearance.animationsEnabled = newValue
        }
        row2.addArrangedSubview(privacyTile)
        row2.addArrangedSubview(animTile)
        self.bentoStack.addArrangedSubview(row2)

        // 4. Inline Appearance Palette + 3-style pill card
        self.bentoStack.addArrangedSubview(self.makeAppearanceCard(palette: palette))

        // 5. "Разделы" Bento Grid (only native AuraGram sections, no TG Settings)
        let sectionsHeading = AuraGramUI.label("Разделы", size: 18, weight: .bold, color: palette.primaryText)
        let headingWrap = UIView()
        headingWrap.translatesAutoresizingMaskIntoConstraints = false
        sectionsHeading.translatesAutoresizingMaskIntoConstraints = false
        headingWrap.addSubview(sectionsHeading)
        NSLayoutConstraint.activate([
            sectionsHeading.topAnchor.constraint(equalTo: headingWrap.topAnchor, constant: 6),
            sectionsHeading.bottomAnchor.constraint(equalTo: headingWrap.bottomAnchor),
            sectionsHeading.leadingAnchor.constraint(equalTo: headingWrap.leadingAnchor, constant: 4),
            sectionsHeading.trailingAnchor.constraint(equalTo: headingWrap.trailingAnchor)
        ])
        self.bentoStack.addArrangedSubview(headingWrap)

        // Asymmetric hero row: tall "Оформление" left, stacked "Приватность" + "Таббар и вид" right
        let heroRow = UIStackView()
        heroRow.axis = .horizontal
        heroRow.spacing = 12
        heroRow.distribution = .fillEqually

        let appearanceHero = self.makeHeroCard(icon: "bolt.fill", title: "Оформление", background: palette.cardElevated, textColor: palette.primaryText, palette: palette) { [weak self] in
            self?.env.onOpenSection(.appearance)
        }
        let rightStack = UIStackView()
        rightStack.axis = .vertical
        rightStack.spacing = 12
        rightStack.distribution = .fillEqually
        let privacyPill = self.makeGridCard(icon: "lock.shield.fill", title: "Приватность", background: palette.card, textColor: palette.primaryText, palette: palette) { [weak self] in
            self?.env.onOpenSection(.privacy)
        }
        let tabBarPill = self.makeGridCard(icon: "dock.rectangle", title: "Таббар и вид", background: palette.mintTile, textColor: palette.mintTileText, palette: palette) { [weak self] in
            self?.env.onOpenSection(.tabBar)
        }
        rightStack.addArrangedSubview(privacyPill)
        rightStack.addArrangedSubview(tabBarPill)
        heroRow.addArrangedSubview(appearanceHero)
        heroRow.addArrangedSubview(rightStack)
        heroRow.heightAnchor.constraint(equalToConstant: 144).isActive = true
        self.bentoStack.addArrangedSubview(heroRow)

        // Full-width "Мои бейджи"
        self.bentoStack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(icon: "rosette", title: "Мои бейджи", subtitle: "Значки, рамки, градиенты, НФТ и промокоды", palette: palette, onTap: { [weak self] in
                self?.env.onOpenSection(.badges)
            })
        ], palette: palette))

        if AuraGramCosmetics.isAdmin(username: self.env.username) {
            self.bentoStack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(icon: "crown.fill", title: "Админ-панель AuraGram", subtitle: "Выдача бейджей, рамок, градиентов, NFT и промокодов", palette: palette, onTap: { [weak self] in
                    self?.env.onOpenSection(.admin)
                })
            ], palette: palette))
        }

        // 2-column sections grid (all native AuraGram settings)
        let gridPairs: [(String, String, UIColor, UIColor, () -> Void, String, String, UIColor, UIColor, () -> Void)] = [
            (
                "textformat.size", "Шрифты", palette.card, palette.primaryText, { [weak self] in self?.env.onOpenSection(.fonts) },
                "textformat", "Цвет ника", palette.card, palette.primaryText, { [weak self] in
                    guard let self else { return }
                    showColorPicker(title: "Цвет ника", initialHex: AuraGramAppearance.nicknameColorHex, env: self.env) { hex in
                        AuraGramAppearance.nicknameColorHex = hex
                    }
                }
            ),
            (
                "bubble.left.and.bubble.right.fill", "Чаты", palette.card, palette.primaryText, { [weak self] in self?.env.onOpenSection(.chats) },
                "photo.on.rectangle.angled", "Медиа", palette.activeTile, palette.activeTileText, { [weak self] in self?.env.onOpenSection(.media) }
            ),
            (
                "gift.fill", "Промокод", palette.mintTile, palette.mintTileText, { [weak self] in self?.env.onOpenSection(.badges) },
                "slider.horizontal.3", "Дополнительно", palette.card, palette.primaryText, { [weak self] in self?.env.onOpenSection(.advanced) }
            )
        ]

        for pair in gridPairs {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 12
            row.distribution = .fillEqually
            row.heightAnchor.constraint(equalToConstant: 66).isActive = true
            row.addArrangedSubview(self.makeGridCard(icon: pair.0, title: pair.1, background: pair.2, textColor: pair.3, palette: palette, action: pair.4))
            row.addArrangedSubview(self.makeGridCard(icon: pair.5, title: pair.6, background: pair.7, textColor: pair.8, palette: palette, action: pair.9))
            self.bentoStack.addArrangedSubview(row)
        }

        // 8. Creators footer block
        let creatorsHeader = AuraGramUI.label("Создатели Aura", size: 15, weight: .semibold, color: palette.secondaryText)
        let creatorsWrap = UIView()
        creatorsWrap.translatesAutoresizingMaskIntoConstraints = false
        creatorsHeader.translatesAutoresizingMaskIntoConstraints = false
        creatorsWrap.addSubview(creatorsHeader)
        NSLayoutConstraint.activate([
            creatorsHeader.topAnchor.constraint(equalTo: creatorsWrap.topAnchor, constant: 6),
            creatorsHeader.bottomAnchor.constraint(equalTo: creatorsWrap.bottomAnchor),
            creatorsHeader.leadingAnchor.constraint(equalTo: creatorsWrap.leadingAnchor, constant: 4),
            creatorsHeader.trailingAnchor.constraint(equalTo: creatorsWrap.trailingAnchor)
        ])
        self.bentoStack.addArrangedSubview(creatorsWrap)

        let creatorsRow = UIStackView()
        creatorsRow.axis = .horizontal
        creatorsRow.spacing = 10
        creatorsRow.distribution = .fillEqually
        creatorsRow.addArrangedSubview(self.makeCreatorCard(name: "янки", handle: "@itz_yuanqi", palette: palette) { [weak self] in
            self?.env.onOpenURL("https://t.me/itz_yuanqi")
        })
        creatorsRow.addArrangedSubview(self.makeCreatorCard(name: "снежный -w-", handle: "@aurasnowy", palette: palette) { [weak self] in
            self?.env.onOpenURL("https://t.me/aurasnowy")
        })
        self.bentoStack.addArrangedSubview(creatorsRow)
        self.bentoStack.addArrangedSubview(self.makeCreatorCard(name: "Создатель", handle: "@yuanqisup", palette: palette) { [weak self] in
            self?.env.onOpenURL("https://t.me/yuanqisup")
        })

        let footer = AuraGramUI.label("AuraGram 1.0 · Telegram iOS 13.5 · GPLv3", size: 12, weight: .medium, color: palette.mutedText, lines: 0, align: .center)
        self.bentoStack.addArrangedSubview(footer)

        self.applySearchFilter()
    }

    private func makeBrandHeader(palette: AuraGramThemePalette) -> UIView {
        let holder = UIView()
        holder.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(named: "AuraGramLogo.jpg"))
        iconView.contentMode = .scaleAspectFill
        iconView.clipsToBounds = true
        iconView.layer.cornerRadius = 14
        iconView.layer.cornerCurve = .continuous
        iconView.backgroundColor = palette.cardElevated
        iconView.translatesAutoresizingMaskIntoConstraints = false
        if iconView.image == nil {
            let letter = AuraGramUI.label("A", size: 22, weight: .bold, color: palette.accent, lines: 1, align: .center)
            letter.translatesAutoresizingMaskIntoConstraints = false
            iconView.addSubview(letter)
            NSLayoutConstraint.activate([
                letter.centerXAnchor.constraint(equalTo: iconView.centerXAnchor),
                letter.centerYAnchor.constraint(equalTo: iconView.centerYAnchor)
            ])
        }

        let nameLabel = AuraGramUI.label("AuraGram", size: 20, weight: .bold, color: palette.primaryText, lines: 1)
        let subLabel = AuraGramUI.label("Версия 1.0 · янки и снежный -w-", size: 13, weight: .medium, color: palette.secondaryText, lines: 1)
        subLabel.adjustsFontSizeToFitWidth = true
        subLabel.minimumScaleFactor = 0.85

        let textStack = UIStackView(arrangedSubviews: [nameLabel, subLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        holder.addSubview(iconView)
        holder.addSubview(textStack)
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: holder.leadingAnchor, constant: 4),
            iconView.topAnchor.constraint(equalTo: holder.topAnchor, constant: 4),
            iconView.bottomAnchor.constraint(equalTo: holder.bottomAnchor, constant: -4),
            iconView.widthAnchor.constraint(equalToConstant: 48),
            iconView.heightAnchor.constraint(equalToConstant: 48),

            textStack.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            textStack.trailingAnchor.constraint(equalTo: holder.trailingAnchor, constant: -4),
            textStack.centerYAnchor.constraint(equalTo: iconView.centerYAnchor)
        ])
        return holder
    }

    /// Cosmetics passport right under the brand header: the only place outside the
    /// "Мои бейджи" page where the collected badge, nickname and visual NFT are drawn.
    private func makePassportCard(palette: AuraGramThemePalette) -> UIView {
        let card = AuraGramUI.makeCard(palette: palette, radius: 26)
        let passport = AuraGramPassportView(
            displayName: self.env.userDisplayName,
            profile: AuraGramCosmetics.profile(for: self.env.username),
            palette: palette
        )
        card.addSubview(passport)
        NSLayoutConstraint.activate([
            passport.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            passport.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            passport.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            passport.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14)
        ])
        card.isUserInteractionEnabled = true
        card.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(self.openCosmeticsPage)))
        return card
    }

    @objc private func openCosmeticsPage() {
        self.env.onOpenSection(.badges)
    }

    private func makeSquareTile(icon: String, title: String, background: UIColor, textColor: UIColor, iconColor: UIColor, palette: AuraGramThemePalette, action: @escaping () -> Void) -> UIControl {
        let tile = UIControl()
        tile.backgroundColor = background
        tile.layer.cornerRadius = 20
        tile.layer.cornerCurve = .continuous
        tile.layer.borderWidth = 0.5
        tile.layer.borderColor = palette.border.cgColor
        tile.translatesAutoresizingMaskIntoConstraints = false
        tile.heightAnchor.constraint(equalToConstant: 86).isActive = true

        let iconView = UIImageView(image: AuraGramUI.iconImage(icon, pointSize: 18, weight: .semibold))
        iconView.tintColor = iconColor
        iconView.contentMode = .scaleAspectFit
        iconView.isUserInteractionEnabled = false
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let label = AuraGramUI.label(title, size: 14, weight: .bold, color: textColor, lines: 1)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.78
        label.isUserInteractionEnabled = false
        label.translatesAutoresizingMaskIntoConstraints = false

        tile.addSubview(iconView)
        tile.addSubview(label)
        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: tile.topAnchor, constant: 16),
            iconView.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 14),
            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalToConstant: 22),

            label.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -10),
            label.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -14)
        ])
        tile.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return tile
    }

    private func makeToggleTile(title: String, isOn: Bool, palette: AuraGramThemePalette, onChange: @escaping (Bool) -> Void) -> UIView {
        let card = AuraGramUI.makeCard(palette: palette, radius: 22, background: isOn ? palette.activeTile : palette.card)
        card.heightAnchor.constraint(equalToConstant: 92).isActive = true

        let label = AuraGramUI.label(title, size: 15, weight: .bold, color: isOn ? palette.activeTileText : palette.primaryText, lines: 2)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.82
        label.translatesAutoresizingMaskIntoConstraints = false

        let toggle = AuraGramSwitch(frame: .zero)
        toggle.onTintColor = palette.cardElevated
        toggle.offTrackColor = palette.cardElevated
        toggle.setOn(isOn, animated: false)
        toggle.onValueChanged = { [weak card, weak label] newVal in
            onChange(newVal)
            UIView.animate(withDuration: 0.25) {
                card?.backgroundColor = newVal ? palette.activeTile : palette.card
                label?.textColor = newVal ? palette.activeTileText : palette.primaryText
            }
        }

        card.addSubview(toggle)
        card.addSubview(label)
        NSLayoutConstraint.activate([
            toggle.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            toggle.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            label.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            label.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14)
        ])
        return card
    }

    private func makeNavTile(icon: String, title: String, palette: AuraGramThemePalette, action: @escaping () -> Void) -> UIControl {
        let tile = UIControl()
        tile.backgroundColor = palette.card
        tile.layer.cornerRadius = 22
        tile.layer.cornerCurve = .continuous
        tile.layer.borderWidth = 0.5
        tile.layer.borderColor = palette.border.cgColor
        tile.translatesAutoresizingMaskIntoConstraints = false
        tile.heightAnchor.constraint(equalToConstant: 92).isActive = true

        let iconView = UIImageView(image: AuraGramUI.iconImage(icon, pointSize: 20, weight: .semibold))
        iconView.tintColor = palette.primaryText
        iconView.contentMode = .scaleAspectFit
        iconView.isUserInteractionEnabled = false
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let label = AuraGramUI.label(title, size: 15, weight: .bold, color: palette.primaryText, lines: 2)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.82
        label.isUserInteractionEnabled = false
        label.translatesAutoresizingMaskIntoConstraints = false

        tile.addSubview(iconView)
        tile.addSubview(label)
        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: tile.topAnchor, constant: 16),
            iconView.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 16),
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),

            label.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -14),
            label.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -14)
        ])
        tile.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return tile
    }

    private func makeAppearanceCard(palette: AuraGramThemePalette) -> UIView {
        let card = AuraGramUI.makeCard(palette: palette, radius: 22)

        let headerTap = UIControl()
        headerTap.translatesAutoresizingMaskIntoConstraints = false
        let aaLabel = AuraGramUI.label("Аа", size: 16, weight: .bold, color: palette.primaryText, lines: 1)
        let titleLabel = AuraGramUI.label("Оформление", size: 16, weight: .bold, color: palette.primaryText, lines: 1)
        let chevron = UIImageView(image: AuraGramUI.iconImage("chevron.right", pointSize: 13, weight: .semibold))
        chevron.tintColor = palette.mutedText
        chevron.translatesAutoresizingMaskIntoConstraints = false
        aaLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        headerTap.addSubview(aaLabel)
        headerTap.addSubview(titleLabel)
        headerTap.addSubview(chevron)
        headerTap.addAction(UIAction { [weak self] _ in self?.env.onOpenSection(.appearance) }, for: .touchUpInside)

        // Swatches row
        let swatchesRow = UIStackView()
        swatchesRow.axis = .horizontal
        swatchesRow.distribution = .equalSpacing
        swatchesRow.translatesAutoresizingMaskIntoConstraints = false
        let currentAccent = AuraGramAppearance.hexString(from: AuraGramAppearance.effectiveAccent)
        for hex in AuraGramAppearance.presetAccentHexes {
            let dot = UIButton(type: .system)
            dot.backgroundColor = AuraGramAppearance.color(fromHex: hex) ?? palette.accent
            dot.layer.cornerRadius = 15
            dot.layer.borderWidth = currentAccent == hex ? 2.5 : 0
            dot.layer.borderColor = UIColor.white.cgColor
            dot.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                dot.widthAnchor.constraint(equalToConstant: 30),
                dot.heightAnchor.constraint(equalToConstant: 30)
            ])
            dot.addAction(UIAction { [weak self] _ in
                AuraGramAppearance.accentHex = hex
                self?.env.onThemeChanged()
            }, for: .touchUpInside)
            swatchesRow.addArrangedSubview(dot)
        }

        // 3-segment style pill
        let pillContainer = UIView()
        pillContainer.backgroundColor = palette.cardElevated
        pillContainer.layer.cornerRadius = 18
        pillContainer.layer.cornerCurve = .continuous
        pillContainer.translatesAutoresizingMaskIntoConstraints = false

        let pillStack = UIStackView()
        pillStack.axis = .horizontal
        pillStack.spacing = 4
        pillStack.distribution = .fillEqually
        pillStack.translatesAutoresizingMaskIntoConstraints = false
        pillContainer.addSubview(pillStack)

        let styles: [(AuraGramAppearanceStyle, String)] = [
            (.material3, "Material 3"),
            (.liquidGlass, "Стекло"),
            (.nothing, "Nothing")
        ]
        for (style, title) in styles {
            let selected = AuraGramAppearance.style == style
            let btn = UIButton(type: .system)
            btn.setTitle(title, for: .normal)
            btn.titleLabel?.font = AuraGramUI.font(13, weight: .bold)
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.titleLabel?.minimumScaleFactor = 0.8
            btn.backgroundColor = selected ? palette.mintTile : .clear
            btn.setTitleColor(selected ? palette.mintTileText : palette.secondaryText, for: .normal)
            btn.layer.cornerRadius = 15
            btn.layer.cornerCurve = .continuous
            btn.addAction(UIAction { [weak self] _ in
                AuraGramAppearance.style = style
                self?.env.onThemeChanged()
            }, for: .touchUpInside)
            pillStack.addArrangedSubview(btn)
        }

        card.addSubview(headerTap)
        card.addSubview(swatchesRow)
        card.addSubview(pillContainer)

        NSLayoutConstraint.activate([
            headerTap.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            headerTap.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            headerTap.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            headerTap.heightAnchor.constraint(equalToConstant: 24),

            aaLabel.leadingAnchor.constraint(equalTo: headerTap.leadingAnchor),
            aaLabel.centerYAnchor.constraint(equalTo: headerTap.centerYAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: aaLabel.trailingAnchor, constant: 10),
            titleLabel.centerYAnchor.constraint(equalTo: headerTap.centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: headerTap.trailingAnchor),
            chevron.centerYAnchor.constraint(equalTo: headerTap.centerYAnchor),

            swatchesRow.topAnchor.constraint(equalTo: headerTap.bottomAnchor, constant: 16),
            swatchesRow.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            swatchesRow.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),

            pillContainer.topAnchor.constraint(equalTo: swatchesRow.bottomAnchor, constant: 16),
            pillContainer.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            pillContainer.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            pillContainer.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            pillContainer.heightAnchor.constraint(equalToConstant: 36),

            pillStack.topAnchor.constraint(equalTo: pillContainer.topAnchor, constant: 3),
            pillStack.bottomAnchor.constraint(equalTo: pillContainer.bottomAnchor, constant: -3),
            pillStack.leadingAnchor.constraint(equalTo: pillContainer.leadingAnchor, constant: 3),
            pillStack.trailingAnchor.constraint(equalTo: pillContainer.trailingAnchor, constant: -3)
        ])
        return card
    }

    private func makeHeroCard(icon: String, title: String, background: UIColor, textColor: UIColor, palette: AuraGramThemePalette, action: @escaping () -> Void) -> UIControl {
        let card = UIControl()
        card.backgroundColor = background
        card.layer.cornerRadius = 22
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = palette.border.cgColor
        card.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: AuraGramUI.iconImage(icon, pointSize: 24, weight: .semibold))
        iconView.tintColor = textColor
        iconView.contentMode = .scaleAspectFit
        iconView.isUserInteractionEnabled = false
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let label = AuraGramUI.label(title, size: 17, weight: .bold, color: textColor, lines: 2)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.85
        label.isUserInteractionEnabled = false
        label.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(iconView)
        card.addSubview(label)
        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            iconView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26),

            label.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            label.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18)
        ])
        card.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return card
    }

    private func makeGridCard(icon: String, title: String, background: UIColor, textColor: UIColor, palette: AuraGramThemePalette, action: @escaping () -> Void) -> UIControl {
        let card = UIControl()
        card.backgroundColor = background
        card.layer.cornerRadius = 20
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = palette.border.cgColor
        card.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: AuraGramUI.iconImage(icon, pointSize: 17, weight: .semibold))
        iconView.tintColor = textColor
        iconView.contentMode = .scaleAspectFit
        iconView.isUserInteractionEnabled = false
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let label = AuraGramUI.label(title, size: 14, weight: .bold, color: textColor, lines: 2)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.8
        label.isUserInteractionEnabled = false
        label.translatesAutoresizingMaskIntoConstraints = false

        let chevron = UIImageView(image: AuraGramUI.iconImage("chevron.right", pointSize: 12, weight: .semibold))
        chevron.tintColor = textColor.withAlphaComponent(0.65)
        chevron.contentMode = .scaleAspectFit
        chevron.isUserInteractionEnabled = false
        chevron.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(iconView)
        card.addSubview(label)
        card.addSubview(chevron)
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            iconView.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 20),
            iconView.heightAnchor.constraint(equalToConstant: 20),

            chevron.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            chevron.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            chevron.widthAnchor.constraint(equalToConstant: 10),
            chevron.heightAnchor.constraint(equalToConstant: 14),

            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
            label.trailingAnchor.constraint(lessThanOrEqualTo: chevron.leadingAnchor, constant: -6),
            label.centerYAnchor.constraint(equalTo: card.centerYAnchor)
        ])
        card.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return card
    }

    private func makeCreatorCard(name: String, handle: String, palette: AuraGramThemePalette, action: @escaping () -> Void) -> UIControl {
        let card = UIControl()
        card.backgroundColor = palette.card
        card.layer.cornerRadius = 18
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = palette.border.cgColor
        card.translatesAutoresizingMaskIntoConstraints = false

        let nameLabel = AuraGramUI.label(name, size: 14, weight: .bold, color: palette.primaryText, lines: 1)
        nameLabel.adjustsFontSizeToFitWidth = true
        nameLabel.minimumScaleFactor = 0.85
        let handleLabel = AuraGramUI.label(handle, size: 12, weight: .semibold, color: palette.activeTile, lines: 1)

        let stack = UIStackView(arrangedSubviews: [nameLabel, handleLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14)
        ])
        card.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return card
    }

    @objc private func searchChanged() {
        self.applySearchFilter()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    private func applySearchFilter() {
        let query = (self.searchField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self.searchResultsStack.arrangedSubviews.forEach {
            self.searchResultsStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        guard !query.isEmpty else {
            self.searchResultsStack.isHidden = true
            self.bentoStack.isHidden = false
            return
        }
        self.searchResultsStack.isHidden = false
        self.bentoStack.isHidden = true

        let palette = AuraGramThemePalette.current()
        var catalog: [AuraGramSearchEntry] = [
            AuraGramSearchEntry(icon: "paintpalette.fill", title: "Оформление", subtitle: "Дизайн-система, акцент, форма аватара, рамка", keywords: "оформление дизайн материал liquid glass nothing акцент форма", action: { [weak self] in self?.env.onOpenSection(.appearance) }),
            AuraGramSearchEntry(icon: "textformat.size", title: "Шрифты клиента", subtitle: AuraGramAppearance.fontChoice.title, keywords: "шрифт моноширинный nothing manrope rounded serif", action: { [weak self] in self?.env.onOpenSection(.fonts) }),
            AuraGramSearchEntry(icon: "dock.rectangle", title: "Таббар и вид", subtitle: "Плавающий таббар, подписи, компактность", keywords: "таббар панель нижняя подпись dock анимация", action: { [weak self] in self?.env.onOpenSection(.tabBar) }),
            AuraGramSearchEntry(icon: "lock.shield.fill", title: "Приватность (Режим призрака)", subtitle: "Скрыть онлайн, прочтение, печатает, антиудаление", keywords: "приватность призрак онлайн чтение печатает истории антиудаление звонки", action: { [weak self] in self?.env.onOpenSection(.privacy) }),
            AuraGramSearchEntry(icon: "bubble.left.and.bubble.right.fill", title: "Чаты и папки", subtitle: "Карточки чатов, капсулы, порядок вкладок, секунды", keywords: "чаты папки карточки секунды каналы истории", action: { [weak self] in self?.env.onOpenSection(.chats) }),
            AuraGramSearchEntry(icon: "photo.on.rectangle.angled", title: "Медиа и анимации", subtitle: "HD фото, автозапуск GIF, спойлеры, кэш", keywords: "медиа кэш фото видео gif стикеры", action: { [weak self] in self?.env.onOpenSection(.media) }),
            AuraGramSearchEntry(icon: "rosette", title: "Мои бейджи, рамки и NFT", subtitle: "Значки, градиент ника, НФТ и промокод", keywords: "аккаунт бейджи значки рамка градиент ника nft нфт промокод", action: { [weak self] in self?.env.onOpenSection(.badges) }),
            AuraGramSearchEntry(icon: "slider.horizontal.3", title: "Дополнительно и о моде", subtitle: "Экспорт настроек, сброс, первый вход, создатели", keywords: "дополнительно сброс экспорт версия создатели лицензия вход", action: { [weak self] in self?.env.onOpenSection(.advanced) })
        ]
        if AuraGramCosmetics.isAdmin(username: self.env.username) {
            catalog.append(AuraGramSearchEntry(icon: "crown.fill", title: "Админ-панель AuraGram", subtitle: "Выдача бейджей, рамок, NFT и промокодов", keywords: "админ admin бейджи промокоды nft рамка", action: { [weak self] in self?.env.onOpenSection(.admin) }))
        }

        let matches = catalog.filter {
            $0.title.lowercased().contains(query) || $0.subtitle.lowercased().contains(query) || $0.keywords.contains(query)
        }
        if matches.isEmpty {
            let emptyCard = AuraGramUI.makeCard(palette: palette, radius: 20)
            let lbl = AuraGramUI.label("Ничего не найдено по запросу «\(query)»", size: 15, weight: .medium, color: palette.secondaryText, lines: 0, align: .center)
            lbl.translatesAutoresizingMaskIntoConstraints = false
            emptyCard.addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.topAnchor.constraint(equalTo: emptyCard.topAnchor, constant: 18),
                lbl.bottomAnchor.constraint(equalTo: emptyCard.bottomAnchor, constant: -18),
                lbl.leadingAnchor.constraint(equalTo: emptyCard.leadingAnchor, constant: 16),
                lbl.trailingAnchor.constraint(equalTo: emptyCard.trailingAnchor, constant: -16)
            ])
            self.searchResultsStack.addArrangedSubview(emptyCard)
        } else {
            let rows = matches.map { entry in
                AuraGramRowView(icon: entry.icon, title: entry.title, subtitle: entry.subtitle, palette: palette, onTap: entry.action)
            }
            self.searchResultsStack.addArrangedSubview(makeGroupedCard(rows: rows, palette: palette))
        }
    }
}

final class AuraGramSectionPageView: UIView {
    private let section: AuraGramDestinationID
    private let backdrop = AuraGramBackdropView()
    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private var env: AuraGramSettingsEnvironment
    private var selectedBadgeTab: Int = 0
    private var marketTab: Int = 0
    private var appearanceObserver: NSObjectProtocol?

    init(section: AuraGramDestinationID, environment: AuraGramSettingsEnvironment) {
        self.section = section
        self.env = environment
        super.init(frame: .zero)
        self.setupLayout()
        self.rebuild()
        self.appearanceObserver = NotificationCenter.default.addObserver(forName: AuraGramAppearance.changed, object: nil, queue: .main) { [weak self] note in
            if note.userInfo?[AuraGramAppearance.toggleChangeKey] as? Bool == true {
                return
            }
            self?.rebuild()
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let observer = self.appearanceObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func updateEnvironment(_ environment: AuraGramSettingsEnvironment) {
        self.env = environment
        self.rebuild()
    }

    private func setupLayout() {
        self.backdrop.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.backdrop)

        self.scrollView.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.alwaysBounceVertical = true
        self.scrollView.showsVerticalScrollIndicator = false
        self.addSubview(self.scrollView)

        self.stack.axis = .vertical
        self.stack.spacing = 14
        self.stack.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.addSubview(self.stack)

        let safe = self.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            self.backdrop.topAnchor.constraint(equalTo: self.topAnchor),
            self.backdrop.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            self.backdrop.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            self.backdrop.trailingAnchor.constraint(equalTo: self.trailingAnchor),

            self.scrollView.topAnchor.constraint(equalTo: safe.topAnchor),
            self.scrollView.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            self.scrollView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            self.scrollView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),

            self.stack.topAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.topAnchor, constant: 10),
            self.stack.bottomAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.bottomAnchor, constant: -32),
            self.stack.leadingAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            self.stack.trailingAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            self.stack.widthAnchor.constraint(equalTo: self.scrollView.frameLayoutGuide.widthAnchor, constant: -32)
        ])
    }

    private func sectionMeta() -> (title: String, subtitle: String) {
        switch self.section {
        case .appearance:
            return ("Оформление", "Дизайн-система, акцент, форма и шрифт")
        case .badges:
            return ("Мои бейджи", "Бейджи, рамки, градиент ника и НФТ")
        case .market:
            return ("Рынок AuraGram", "Коллекции, Aura Premium и звёзды Aura")
        case .privacy:
            return ("Приватность", "Реальный режим призрака AuraGram")
        case .chats:
            return ("Чаты", "Карточки чатов, папки и поведение")
        case .media:
            return ("Медиа и анимации", "Качество, автоплей и кэш мода")
        case .tabBar:
            return ("Вид и таббар", "Плавающий таббар, подписи, анимация")
        case .fonts:
            return ("Шрифт клиента", "Шрифт меняется во всём AuraGram")
        case .admin:
            return ("Админ-панель", "@yuanqisup · @itz_yuanqi · @aurasnowy · управление модом")
        case .advanced:
            return ("О моде и сброс", "Версия, создатели, экспорт настроек")
        }
    }

    private func addSectionHeader(_ text: String, palette: AuraGramThemePalette) {
        let lbl = AuraGramUI.label(text, size: 14, weight: .bold, color: palette.activeTile)
        let wrap = UIView()
        wrap.translatesAutoresizingMaskIntoConstraints = false
        lbl.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(lbl)
        NSLayoutConstraint.activate([
            lbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 4),
            lbl.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            lbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 4),
            lbl.trailingAnchor.constraint(equalTo: wrap.trailingAnchor)
        ])
        self.stack.addArrangedSubview(wrap)
    }

    func rebuild() {
        let palette = AuraGramThemePalette.current()
        self.backdrop.applyPalette(palette)
        self.stack.arrangedSubviews.forEach {
            self.stack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        // Photo-style header: circular back arrow + large bold title + subtitle
        let meta = self.sectionMeta()
        let headerRow = UIView()
        headerRow.translatesAutoresizingMaskIntoConstraints = false
        let backBtn = AuraGramUI.circleButton(systemName: "arrow.left", palette: palette, accessibilityLabel: "Назад")
        backBtn.addAction(UIAction { [weak self] _ in self?.env.onPop() }, for: .touchUpInside)
        let titleLabel = AuraGramUI.label(meta.title, size: 28, weight: .bold, color: palette.primaryText, lines: 1)
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.8
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        headerRow.addSubview(backBtn)
        headerRow.addSubview(titleLabel)
        NSLayoutConstraint.activate([
            backBtn.leadingAnchor.constraint(equalTo: headerRow.leadingAnchor),
            backBtn.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: backBtn.trailingAnchor, constant: 14),
            titleLabel.trailingAnchor.constraint(equalTo: headerRow.trailingAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: backBtn.centerYAnchor),
            headerRow.heightAnchor.constraint(equalToConstant: 44)
        ])
        self.stack.addArrangedSubview(headerRow)

        let subtitleLabel = AuraGramUI.label(meta.subtitle, size: 15, weight: .semibold, color: palette.secondaryText)
        let subWrap = UIView()
        subWrap.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subWrap.addSubview(subtitleLabel)
        NSLayoutConstraint.activate([
            subtitleLabel.topAnchor.constraint(equalTo: subWrap.topAnchor),
            subtitleLabel.bottomAnchor.constraint(equalTo: subWrap.bottomAnchor, constant: -2),
            subtitleLabel.leadingAnchor.constraint(equalTo: subWrap.leadingAnchor, constant: 4),
            subtitleLabel.trailingAnchor.constraint(equalTo: subWrap.trailingAnchor)
        ])
        self.stack.addArrangedSubview(subWrap)

        switch self.section {
        case .appearance:
            self.buildAppearancePage(palette: palette)
        case .badges:
            self.buildBadgesPage(palette: palette)
        case .market:
            self.buildMarketPage(palette: palette)
        case .privacy:
            self.buildPrivacyPage(palette: palette)
        case .chats:
            self.buildChatsPage(palette: palette)
        case .media:
            self.buildMediaPage(palette: palette)
        case .tabBar:
            self.buildTabBarPage(palette: palette)
        case .fonts:
            self.buildFontsPage(palette: palette)
        case .admin:
            self.buildAdminPage(palette: palette)
        case .advanced:
            self.buildAdvancedPage(palette: palette)
        }
    }

    // MARK: - Оформление
    private func buildMarketPage(palette: AuraGramThemePalette) {
        let username = self.env.username ?? AuraGramCosmetics.activeUsername
        let wallet = AuraGramMarket.wallet(for: username)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(icon: "star.circle.fill", title: "Звёзды Aura", subtitle: "Внутренняя валюта AuraGram", rightText: "\(wallet.balance) ✦", palette: palette),
            AuraGramRowView(icon: "gift.fill", title: "Активировать промокод", subtitle: "Получить награду от создателей", palette: palette, onTap: { [weak self] in
                self?.presentAuraRewardInput(username: username)
            })
        ], palette: palette))
        let tabs = UISegmentedControl(items: ["Коллекции", "Premium", "История"])
        tabs.selectedSegmentIndex = self.marketTab
        tabs.addAction(UIAction { [weak self, weak tabs] _ in
            self?.marketTab = tabs?.selectedSegmentIndex ?? 0
            self?.rebuild()
        }, for: .valueChanged)
        self.stack.addArrangedSubview(tabs)
        if self.marketTab == 2 {
            let rows: [UIView] = wallet.history.reversed().map { entry in
                AuraGramRowView(icon: entry.amount < 0 ? "bag.fill" : "gift.fill", title: entry.title,
                    rightText: "\(entry.amount > 0 ? "+" : "")\(entry.amount) ✦", showChevron: false, palette: palette)
            }
            self.stack.addArrangedSubview(makeGroupedCard(rows: rows.isEmpty ? [AuraGramUI.label("Операций пока нет", size: 15, weight: .medium, color: palette.secondaryText)] : rows, palette: palette))
        } else {
            let offers = AuraGramMarket.offers.filter { self.marketTab == 1 ? $0.premium : !$0.premium }
            var row: UIStackView?
            for (index, offer) in offers.enumerated() {
                if index % 2 == 0 {
                    let newRow = UIStackView()
                    newRow.axis = .horizontal
                    newRow.distribution = .fillEqually
                    newRow.spacing = 12
                    self.stack.addArrangedSubview(newRow)
                    row = newRow
                }
                let column = UIStackView()
                column.axis = .vertical
                column.spacing = 8
                let nft = wallet.ownedNFTs[offer.id] ?? AuraGramVisualNFT(id: "preview-" + offer.id, name: offer.title, number: 0, symbolName: offer.symbol, backdropHex: "#151C30", accentHex: offer.color, rarity: offer.premium ? "Aura Premium" : "Aura Collection")
                let card = AuraGramNFTView(nft: nft, palette: palette)
                column.addArrangedSubview(card)
                let owned = offer.premium ? (wallet.premium || AuraGramCosmetics.profile(for: username).fakePremium) : wallet.ownedNFTs[offer.id] != nil
                let button = UIButton(type: .system)
                button.backgroundColor = owned ? palette.cardElevated : palette.accent
                button.tintColor = .white
                button.layer.cornerRadius = 16
                button.heightAnchor.constraint(equalToConstant: 44).isActive = true
                button.setTitle(owned ? (offer.premium ? "Активен" : "Надеть") : "\(offer.price) ✦ Aura", for: .normal)
                button.addAction(UIAction { [weak self] _ in
                    guard let self else { return }
                    if let nft = wallet.ownedNFTs[offer.id] {
                        AuraGramCosmetics.updateProfile(for: username) { $0.activeNFTId = nft.id }
                        return
                    }
                    if owned { return }
                    self.env.onPresent(AuraGramModalAlertController(title: offer.title, message: "Покупка за \(offer.price) звёзд Aura. Это локальный предмет AuraGram.", actions: [
                        (title: "Отмена", isPrimary: false, isDestructive: false, handler: {}),
                        (title: "Купить за \(offer.price) ✦", isPrimary: true, isDestructive: false, handler: {
                            do { try AuraGramMarket.purchase(offer.id, for: username) }
                            catch { showInfoSheet(title: "Покупка", message: error.localizedDescription, env: self.env) }
                        })
                    ]))
                }, for: .touchUpInside)
                column.addArrangedSubview(button)
                row?.addArrangedSubview(column)
            }
            if offers.count % 2 != 0 { row?.addArrangedSubview(UIView()) }
        }
        if AuraGramCosmetics.isAdmin(username: username) {
            self.addSectionHeader("Создателям", palette: palette)
            self.stack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(icon: "star.fill", title: "Выдать звёзды Aura", subtitle: "В локальный кошелёк профиля", palette: palette, onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminTargetPicker(title: "Кому выдать звёзды?") { target in
                        self.env.onPresent(AuraGramModalAlertController(title: "Награда @\(target)", message: "Количество звёзд Aura", actions: [100, 500, 1000].map { amount in
                            (title: "\(amount) ✦ Aura", isPrimary: false, isDestructive: false, handler: {
                                do { try AuraGramMarket.grant(amount, to: target, by: username) }
                                catch { showInfoSheet(title: "Награда", message: error.localizedDescription, env: self.env) }
                            })
                        } + [(title: "Отмена", isPrimary: false, isDestructive: false, handler: {})]))
                    }
                }),
                AuraGramRowView(icon: "qrcode", title: "Создать промокод Aura", subtitle: "500 звёзд Aura · один раз на профиль", palette: palette, onTap: { [weak self] in
                    guard let self else { return }
                    do {
                        let code = try AuraGramMarket.createPromo(amount: 500, by: username)
                        UIPasteboard.general.string = code
                        showInfoSheet(title: "Промокод скопирован", message: "Получатель активирует его в рынке AuraGram. Код даёт локальные звёзды Aura и не имеет денежной стоимости.", env: self.env)
                    } catch { showInfoSheet(title: "Промокод", message: error.localizedDescription, env: self.env) }
                })
            ], palette: palette))
        }
        self.stack.addArrangedSubview(AuraGramUI.label("Без реальных платежей. Предметы и баланс хранятся на этом устройстве. Aura Premium открывает рамки и градиенты AuraGram; возможности подписки Telegram не меняются.", size: 12, weight: .regular, color: palette.mutedText))
    }

    private func presentAuraRewardInput(username: String) {
        let alert = UIAlertController(title: "Промокод Aura", message: "Вставь код награды создателя", preferredStyle: .alert)
        alert.addTextField { field in field.placeholder = "AURA-…"; field.autocapitalizationType = .none; field.autocorrectionType = .no }
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        alert.addAction(UIAlertAction(title: "Активировать", style: .default, handler: { [weak self, weak alert] _ in
            guard let self else { return }
            do { try AuraGramMarket.redeem(alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "", for: username) }
            catch { showInfoSheet(title: "Промокод", message: error.localizedDescription, env: self.env) }
        }))
        self.env.onPresent(alert)
    }

    private func buildAppearancePage(palette: AuraGramThemePalette) {
        self.addSectionHeader("Язык интерфейса мода", palette: palette)
        let modLangTitle: String
        switch AuraGramAppearance.modLanguage {
        case "en": modLangTitle = "English"
        case "uk": modLangTitle = "Українська"
        case "kk": modLangTitle = "Қазақша"
        default: modLangTitle = "Русский"
        }
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "globe",
                title: "Язык настроек мода",
                rightText: modLangTitle,
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    let modal = AuraGramModalAlertController(
                        title: "Язык мода AuraGram",
                        message: "Выберите предпочитаемый язык интерфейса мода.",
                        actions: [
                            (title: "Русский", isPrimary: AuraGramAppearance.modLanguage == "ru", isDestructive: false, handler: { AuraGramAppearance.modLanguage = "ru" }),
                            (title: "English", isPrimary: AuraGramAppearance.modLanguage == "en", isDestructive: false, handler: { AuraGramAppearance.modLanguage = "en" }),
                            (title: "Українська", isPrimary: AuraGramAppearance.modLanguage == "uk", isDestructive: false, handler: { AuraGramAppearance.modLanguage = "uk" }),
                            (title: "Қазақша", isPrimary: AuraGramAppearance.modLanguage == "kk", isDestructive: false, handler: { AuraGramAppearance.modLanguage = "kk" }),
                            (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
                        ]
                    )
                    self.env.onPresent(modal)
                }
            )
        ], palette: palette))

        self.addSectionHeader("Дизайн-система", palette: palette)
        let dsCard = AuraGramUI.makeCard(palette: palette, radius: 22)
        let dsTop = UIStackView()
        dsTop.axis = .horizontal
        dsTop.alignment = .center
        dsTop.spacing = 12
        dsTop.translatesAutoresizingMaskIntoConstraints = false

        let dsBadge = UIView()
        dsBadge.backgroundColor = palette.iconBadgeBackground
        dsBadge.layer.cornerRadius = 15
        dsBadge.translatesAutoresizingMaskIntoConstraints = false
        let dsIcon = UIImageView(image: AuraGramUI.iconImage("square.grid.2x2.fill", pointSize: 15, weight: .semibold))
        dsIcon.tintColor = palette.accent
        dsIcon.translatesAutoresizingMaskIntoConstraints = false
        dsBadge.addSubview(dsIcon)
        NSLayoutConstraint.activate([
            dsBadge.widthAnchor.constraint(equalToConstant: 32),
            dsBadge.heightAnchor.constraint(equalToConstant: 32),
            dsIcon.centerXAnchor.constraint(equalTo: dsBadge.centerXAnchor),
            dsIcon.centerYAnchor.constraint(equalTo: dsBadge.centerYAnchor)
        ])
        let dsTitle = AuraGramUI.label("Дизайн-система", size: 16, weight: .bold, color: palette.primaryText)
        dsTop.addArrangedSubview(dsBadge)
        dsTop.addArrangedSubview(dsTitle)

        let cardsRow = UIStackView()
        cardsRow.axis = .horizontal
        cardsRow.spacing = 10
        cardsRow.distribution = .fillEqually
        cardsRow.translatesAutoresizingMaskIntoConstraints = false
        cardsRow.addArrangedSubview(self.makeStylePreviewTile(style: .material3, palette: palette))
        cardsRow.addArrangedSubview(self.makeStylePreviewTile(style: .liquidGlass, palette: palette))
        cardsRow.addArrangedSubview(self.makeStylePreviewTile(style: .nothing, palette: palette))

        dsCard.addSubview(dsTop)
        dsCard.addSubview(cardsRow)
        NSLayoutConstraint.activate([
            dsTop.topAnchor.constraint(equalTo: dsCard.topAnchor, constant: 16),
            dsTop.leadingAnchor.constraint(equalTo: dsCard.leadingAnchor, constant: 16),
            dsTop.trailingAnchor.constraint(equalTo: dsCard.trailingAnchor, constant: -16),

            cardsRow.topAnchor.constraint(equalTo: dsTop.bottomAnchor, constant: 14),
            cardsRow.leadingAnchor.constraint(equalTo: dsCard.leadingAnchor, constant: 14),
            cardsRow.trailingAnchor.constraint(equalTo: dsCard.trailingAnchor, constant: -14),
            cardsRow.bottomAnchor.constraint(equalTo: dsCard.bottomAnchor, constant: -14),
            cardsRow.heightAnchor.constraint(equalToConstant: 126)
        ])
        self.stack.addArrangedSubview(dsCard)

        let currentAccent = AuraGramAppearance.hexString(from: AuraGramAppearance.effectiveAccent)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "paintpalette.fill",
                title: "Акцент",
                subtitle: "цвет акцента, пузыри и элементы интерфейса",
                infoText: "Выбранный акцент применяется к плавающему таббару, переключателям, пузырям и теме Telegram.",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    showColorPicker(title: "Акцент AuraGram", initialHex: currentAccent, env: self.env) { hex in
                        AuraGramAppearance.accentHex = hex
                        self.env.onThemeChanged()
                    }
                },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Акцент AuraGram", message: "Можно выбрать цвет на слайдерах или ввести точный HEX. Изменение сразу перекрасит тему Telegram и элементы AuraGram.", env: self.env)
                }
            ),
            AuraGramRowView(
                icon: "dock.rectangle",
                title: "Вид",
                subtitle: "плавающий таббар, подписи и отступы",
                infoText: "Управление нижним таббаром AuraGramDockView.",
                palette: palette,
                onTap: { [weak self] in self?.env.onOpenSection(.tabBar) },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Вид и таббар", message: "Плавающий таббар можно включать, скрывать подписи у активной вкладки, делать компактнее или вернуть штатный таббар Telegram.", env: self.env)
                }
            )
        ], palette: palette))

        let nickHex = AuraGramAppearance.nicknameColorHex
        let nickColor = AuraGramAppearance.color(fromHex: nickHex) ?? palette.accent
        let shapeTitle: String
        switch AuraGramAppearance.avatarShape {
        case "roundedSquare": shapeTitle = "Скруглённый квадрат"
        case "star": shapeTitle = "Звезда"
        case "hexagon": shapeTitle = "Шестиугольник"
        case "octagon": shapeTitle = "Восьмиугольник"
        default: shapeTitle = "Круг"
        }
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "textformat.size",
                title: "Шрифт во всём приложении",
                subtitle: AuraGramAppearance.fontChoice.title,
                palette: palette,
                onTap: { [weak self] in self?.env.onOpenSection(.fonts) }
            ),
            AuraGramRowView(
                icon: "person.crop.square",
                title: "Форма аватара",
                subtitle: shapeTitle,
                infoText: "Применяет маску формы аватара в чатах, списке диалогов и профилях.",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    let modal = AuraGramModalAlertController(
                        title: "Форма аватара",
                        message: "Выберите форму аватара (обновляется в списке чатов, чатах и профиле).",
                        actions: [
                            (title: "Круг", isPrimary: AuraGramAppearance.avatarShape == "circle", isDestructive: false, handler: { AuraGramAppearance.avatarShape = "circle" }),
                            (title: "Скруглённый квадрат", isPrimary: AuraGramAppearance.avatarShape == "roundedSquare", isDestructive: false, handler: { AuraGramAppearance.avatarShape = "roundedSquare" }),
                            (title: "Звезда", isPrimary: AuraGramAppearance.avatarShape == "star", isDestructive: false, handler: { AuraGramAppearance.avatarShape = "star" }),
                            (title: "Шестиугольник", isPrimary: AuraGramAppearance.avatarShape == "hexagon", isDestructive: false, handler: { AuraGramAppearance.avatarShape = "hexagon" }),
                            (title: "Восьмиугольник", isPrimary: AuraGramAppearance.avatarShape == "octagon", isDestructive: false, handler: { AuraGramAppearance.avatarShape = "octagon" }),
                            (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
                        ]
                    )
                    self.env.onPresent(modal)
                },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Форма аватара", message: "Маска формы применяется к аватаркам в чатах, общем списке и профилях.", env: self.env)
                }
            ),
            AuraGramRowView(
                icon: "textformat",
                title: "Цвет ника",
                rightText: nickHex,
                rightColorPreview: nickColor,
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    showColorPicker(title: "Цвет ника", initialHex: nickHex, env: self.env) { hex in
                        AuraGramAppearance.nicknameColorHex = hex
                    }
                }
            )
        ], palette: palette))
    }

    private func makeStylePreviewTile(style: AuraGramAppearanceStyle, palette: AuraGramThemePalette) -> UIControl {
        let selected = AuraGramAppearance.style == style
        let tile = UIControl()
        tile.backgroundColor = palette.cardElevated
        tile.layer.cornerRadius = 18
        tile.layer.cornerCurve = .continuous
        tile.layer.borderWidth = selected ? 2.0 : 0.75
        tile.layer.borderColor = (selected ? palette.accent : palette.border).cgColor
        tile.translatesAutoresizingMaskIntoConstraints = false

        let artwork = UIView()
        artwork.isUserInteractionEnabled = false
        artwork.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(artwork)

        switch style {
        case .material3:
            let pill = UIView()
            pill.backgroundColor = UIColor(red: 0.44, green: 0.62, blue: 0.98, alpha: 1)
            pill.layer.cornerRadius = 18
            pill.translatesAutoresizingMaskIntoConstraints = false
            let thumb = UIView()
            thumb.backgroundColor = .white
            thumb.layer.cornerRadius = 13
            thumb.translatesAutoresizingMaskIntoConstraints = false
            pill.addSubview(thumb)
            artwork.addSubview(pill)
            NSLayoutConstraint.activate([
                pill.centerXAnchor.constraint(equalTo: artwork.centerXAnchor),
                pill.centerYAnchor.constraint(equalTo: artwork.centerYAnchor),
                pill.widthAnchor.constraint(equalToConstant: 64),
                pill.heightAnchor.constraint(equalToConstant: 36),
                thumb.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 5),
                thumb.centerYAnchor.constraint(equalTo: pill.centerYAnchor),
                thumb.widthAnchor.constraint(equalToConstant: 26),
                thumb.heightAnchor.constraint(equalToConstant: 26)
            ])
        case .liquidGlass:
            let pill = UIView()
            pill.backgroundColor = UIColor(red: 0.23, green: 0.34, blue: 0.50, alpha: 0.85)
            pill.layer.cornerRadius = 18
            pill.layer.borderWidth = 2
            pill.layer.borderColor = UIColor(white: 0.86, alpha: 0.88).cgColor
            pill.translatesAutoresizingMaskIntoConstraints = false
            let thumb = UIView()
            thumb.backgroundColor = UIColor(white: 0.93, alpha: 1)
            thumb.layer.cornerRadius = 13
            thumb.translatesAutoresizingMaskIntoConstraints = false
            pill.addSubview(thumb)
            artwork.addSubview(pill)
            NSLayoutConstraint.activate([
                pill.centerXAnchor.constraint(equalTo: artwork.centerXAnchor),
                pill.centerYAnchor.constraint(equalTo: artwork.centerYAnchor),
                pill.widthAnchor.constraint(equalToConstant: 64),
                pill.heightAnchor.constraint(equalToConstant: 36),
                thumb.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 5),
                thumb.centerYAnchor.constraint(equalTo: pill.centerYAnchor),
                thumb.widthAnchor.constraint(equalToConstant: 26),
                thumb.heightAnchor.constraint(equalToConstant: 26)
            ])
        case .nothing:
            let square = UIView()
            square.backgroundColor = .black
            square.layer.cornerRadius = 14
            square.layer.cornerCurve = .continuous
            square.translatesAutoresizingMaskIntoConstraints = false
            artwork.addSubview(square)
            let grid = UIStackView()
            grid.axis = .vertical
            grid.spacing = 6
            grid.translatesAutoresizingMaskIntoConstraints = false
            for r in 0..<3 {
                let row = UIStackView()
                row.axis = .horizontal
                row.spacing = 6
                for c in 0..<3 {
                    let dot = UIView()
                    dot.backgroundColor = (r == 0 && c == 2) ? UIColor(red: 0.89, green: 0.14, blue: 0.16, alpha: 1) : .white
                    dot.layer.cornerRadius = 4
                    dot.translatesAutoresizingMaskIntoConstraints = false
                    NSLayoutConstraint.activate([
                        dot.widthAnchor.constraint(equalToConstant: 8),
                        dot.heightAnchor.constraint(equalToConstant: 8)
                    ])
                    row.addArrangedSubview(dot)
                }
                grid.addArrangedSubview(row)
            }
            square.addSubview(grid)
            NSLayoutConstraint.activate([
                square.centerXAnchor.constraint(equalTo: artwork.centerXAnchor),
                square.centerYAnchor.constraint(equalTo: artwork.centerYAnchor),
                square.widthAnchor.constraint(equalToConstant: 60),
                square.heightAnchor.constraint(equalToConstant: 60),
                grid.centerXAnchor.constraint(equalTo: square.centerXAnchor),
                grid.centerYAnchor.constraint(equalTo: square.centerYAnchor)
            ])
        }

        let nameLabel = AuraGramUI.label(style.title, size: 12, weight: selected ? .bold : .semibold, color: selected ? palette.primaryText : palette.secondaryText, lines: 1, align: .center)
        nameLabel.adjustsFontSizeToFitWidth = true
        nameLabel.minimumScaleFactor = 0.8
        nameLabel.isUserInteractionEnabled = false
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        tile.addSubview(nameLabel)
        NSLayoutConstraint.activate([
            artwork.topAnchor.constraint(equalTo: tile.topAnchor, constant: 10),
            artwork.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 6),
            artwork.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -6),
            artwork.bottomAnchor.constraint(equalTo: nameLabel.topAnchor, constant: -6),

            nameLabel.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 6),
            nameLabel.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -6),
            nameLabel.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -10)
        ])

        tile.addAction(UIAction { [weak self] _ in
            AuraGramAppearance.style = style
            self?.env.onThemeChanged()
        }, for: .touchUpInside)
        return tile
    }

    // MARK: - Мои бейджи, рамки, градиенты и НФТ
    private func buildBadgesPage(palette: AuraGramThemePalette) {
        let profile = AuraGramCosmetics.profile(for: self.env.username)

        let pillsRow = UIStackView()
        pillsRow.axis = .horizontal
        pillsRow.spacing = 8
        pillsRow.translatesAutoresizingMaskIntoConstraints = false

        let tabTitles = ["Мои значки", "Получить", "НФТ и эффекты"]
        for (idx, title) in tabTitles.enumerated() {
            let active = self.selectedBadgeTab == idx
            var config = UIButton.Configuration.plain()
            config.baseForegroundColor = active ? palette.primaryText : palette.secondaryText
            config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)
            config.background.backgroundColor = active ? palette.cardElevated : palette.card
            config.background.cornerRadius = 18
            config.background.strokeColor = active ? palette.accent : palette.border
            config.background.strokeWidth = 0.5
            var titleAttr = AttributedString(title)
            titleAttr.font = AuraGramUI.font(13, weight: .bold)
            config.attributedTitle = titleAttr
            let btn = UIButton(configuration: config)
            btn.addAction(UIAction { [weak self] _ in
                self?.selectedBadgeTab = idx
                self?.rebuild()
            }, for: .touchUpInside)
            pillsRow.addArrangedSubview(btn)
        }
        let spacer = UIView()
        pillsRow.addArrangedSubview(spacer)
        self.stack.addArrangedSubview(pillsRow)

        // Hero passport: frame ring, gradient nickname, badge and the active NFT.
        let nickColor: UIColor
        if let grad = AuraGramCosmetics.gradients.first(where: { $0.id == profile.activeGradientId }), grad.id != "solid",
           let c1 = AuraGramAppearance.color(fromHex: grad.startHex) {
            nickColor = c1
        } else {
            nickColor = AuraGramAppearance.color(fromHex: AuraGramAppearance.nicknameColorHex) ?? palette.accent
        }

        let previewCard = AuraGramUI.makeCard(palette: palette, radius: 24)
        let passport = AuraGramPassportView(displayName: self.env.userDisplayName, profile: profile, palette: palette)
        previewCard.addSubview(passport)
        NSLayoutConstraint.activate([
            passport.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 16),
            passport.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -16),
            passport.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 14),
            passport.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -14)
        ])
        self.stack.addArrangedSubview(previewCard)

        if self.selectedBadgeTab == 0 {
            let unlockedBadges = AuraGramCosmetics.badges.filter { profile.unlockedBadges.contains($0.id) }
            if unlockedBadges.isEmpty {
                self.stack.addArrangedSubview(makeGroupedCard(rows: [
                    AuraGramRowView(
                        icon: "sparkles",
                        title: "У тебя пока нет значков",
                        subtitle: "Активируй промокод во вкладке «Получить»",
                        palette: palette,
                        onTap: { [weak self] in
                            self?.selectedBadgeTab = 1
                            self?.rebuild()
                        }
                    )
                ], palette: palette))
            } else {
                let rows = unlockedBadges.map { b in
                    AuraGramRowView(
                        icon: b.iconName,
                        title: b.title,
                        subtitle: profile.activeBadgeId == b.id ? "Активен в профиле" : "Нажми, чтобы надеть",
                        rightText: profile.activeBadgeId == b.id ? "Надет" : nil,
                        palette: palette,
                        onTap: { [weak self] in
                            guard let self else { return }
                            AuraGramCosmetics.updateProfile(for: self.env.username) { p in
                                p.activeBadgeId = (p.activeBadgeId == b.id) ? nil : b.id
                            }
                        }
                    )
                }
                self.addSectionHeader("Открытые значки", palette: palette)
                self.stack.addArrangedSubview(makeGroupedCard(rows: rows, palette: palette))
            }

            let activeFrame = AuraGramCosmetics.frames.first(where: { $0.id == profile.activeFrameId })?.title ?? "Без рамки"
            let activeGradient = AuraGramCosmetics.gradients.first(where: { $0.id == profile.activeGradientId })?.title ?? "Свой цвет ника"

            self.addSectionHeader("Оформление профиля", palette: palette)
            self.stack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(
                    icon: "circle.dashed",
                    title: "Рамка аватара",
                    rightText: activeFrame,
                    palette: palette,
                    onTap: { [weak self] in
                        guard let self else { return }
                        let available = AuraGramCosmetics.frames.filter { $0.id == "none" || profile.unlockedFrames.contains($0.id) }
                        var actions = available.map { frame in
                            (title: frame.title, isPrimary: profile.activeFrameId == frame.id, isDestructive: false, handler: {
                                AuraGramCosmetics.updateProfile(for: self.env.username) { p in
                                    p.activeFrameId = frame.id == "none" ? nil : frame.id
                                }
                            })
                        }
                        actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                        self.env.onPresent(AuraGramModalAlertController(title: "Рамка аватара", message: "Доступные рамки на аккаунте", actions: actions))
                    }
                ),
                AuraGramRowView(
                    icon: "textformat.alt",
                    title: "Градиент ника",
                    rightText: activeGradient,
                    palette: palette,
                    onTap: { [weak self] in
                        guard let self else { return }
                        let available = AuraGramCosmetics.gradients.filter { $0.id == "solid" || profile.unlockedGradients.contains($0.id) }
                        var actions = available.map { grad in
                            (title: grad.title, isPrimary: profile.activeGradientId == grad.id, isDestructive: false, handler: {
                                AuraGramCosmetics.updateProfile(for: self.env.username) { p in
                                    p.activeGradientId = grad.id == "solid" ? nil : grad.id
                                }
                            })
                        }
                        actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                        self.env.onPresent(AuraGramModalAlertController(title: "Градиент ника", message: "Выбери градиент для отображения имени", actions: actions))
                    }
                ),
                AuraGramRowView(
                    icon: "paintpalette.fill",
                    title: "Сплошной цвет ника",
                    subtitle: "текущий цвет: \(AuraGramAppearance.nicknameColorHex)",
                    rightColorPreview: nickColor,
                    palette: palette,
                    onTap: { [weak self] in
                        guard let self else { return }
                        showColorPicker(title: "Цвет ника", initialHex: AuraGramAppearance.nicknameColorHex, env: self.env) { hex in
                            AuraGramAppearance.nicknameColorHex = hex
                        }
                    }
                )
            ], palette: palette))
        } else if self.selectedBadgeTab == 1 {
            let hint = AuraGramUI.label("У тебя пока нет значков. Как их получить", size: 14, weight: .semibold, color: palette.secondaryText)
            let hintWrap = UIView()
            hintWrap.translatesAutoresizingMaskIntoConstraints = false
            hint.translatesAutoresizingMaskIntoConstraints = false
            hintWrap.addSubview(hint)
            NSLayoutConstraint.activate([
                hint.topAnchor.constraint(equalTo: hintWrap.topAnchor, constant: 4),
                hint.bottomAnchor.constraint(equalTo: hintWrap.bottomAnchor),
                hint.leadingAnchor.constraint(equalTo: hintWrap.leadingAnchor, constant: 4),
                hint.trailingAnchor.constraint(equalTo: hintWrap.trailingAnchor)
            ])
            self.stack.addArrangedSubview(hintWrap)

            let badgeRows = AuraGramCosmetics.badges.map { badge in
                AuraGramRowView(
                    icon: badge.iconName,
                    title: badge.title,
                    subtitle: badge.subtitle,
                    infoText: badge.details,
                    palette: palette,
                    onTap: { [weak self] in
                        guard let self else { return }
                        showInfoSheet(title: badge.title, message: "\(badge.details)\n\nПодробнее в канале @auragrammod.", env: self.env)
                    },
                    onInfoTap: { [weak self] in
                        guard let self else { return }
                        showInfoSheet(title: badge.title, message: badge.details, env: self.env)
                    }
                )
            }
            self.stack.addArrangedSubview(makeGroupedCard(rows: badgeRows, palette: palette))

            self.stack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(
                    icon: "paperplane.fill",
                    title: "Канал @auragrammod",
                    subtitle: "новости клиента, обновления и анонсы бейджей",
                    infoText: "Официальный канал AuraGram в Telegram.",
                    palette: palette,
                    onTap: { [weak self] in self?.env.onOpenURL("https://t.me/auragrammod") },
                    onInfoTap: { [weak self] in
                        guard let self else { return }
                        showInfoSheet(title: "Канал AuraGram", message: "В канале @auragrammod публикуются сборки, промокоды и новости бейджей.", env: self.env)
                    }
                ),
                AuraGramRowView(
                    icon: "gift.fill",
                    title: "Подарочный код",
                    subtitle: "введи промокод и получи бейдж, рамку, градиент или NFT",
                    infoText: "Поддерживает универсальные коды AG-... и именные промокоды из админ-панели.",
                    palette: palette,
                    onTap: { [weak self] in
                        guard let self else { return }
                        self.presentPromoRedeemModal(palette: palette)
                    },
                    onInfoTap: { [weak self] in
                        guard let self else { return }
                        showInfoSheet(title: "Подарочный код", message: "Активирует бейджи, рамки аватара, градиенты ника и визуальные NFT от @yuanqisup, @aurasnowy и @itz_yuanqi.", env: self.env)
                    }
                )
            ], palette: palette))
        } else {
            self.addSectionHeader("Визуальные NFT · локальный профиль", palette: palette)
            if profile.visualNFTs.isEmpty {
                self.stack.addArrangedSubview(makeGroupedCard(rows: [
                    AuraGramRowView(
                        icon: "diamond.fill",
                        title: "Пока нет визуальных NFT",
                        subtitle: "Выдаются админами или по промокоду",
                        palette: palette,
                        onTap: { [weak self] in self?.presentPromoRedeemModal(palette: palette) }
                    )
                ], palette: palette))
            } else {
                self.stack.addArrangedSubview(self.makeNFTGrid(profile: profile, palette: palette))
                let hint = AuraGramUI.label(
                    "Нажми на карточку, чтобы поставить NFT активным. Экземпляр хранится в этом клиенте на этом устройстве.",
                    size: 12,
                    weight: .medium,
                    color: palette.mutedText,
                    lines: 0
                )
                hint.translatesAutoresizingMaskIntoConstraints = false
                self.stack.addArrangedSubview(hint)
            }

            self.addSectionHeader("Эффекты профиля", palette: palette)
            self.stack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(
                    icon: "star.fill",
                    title: "Визуальный Telegram Premium ★",
                    subtitle: "звезда в паспорте профиля",
                    rightText: profile.fakePremium ? "Вкл" : "Выкл",
                    showChevron: false,
                    palette: palette
                ),
                AuraGramRowView(
                    icon: "sparkles",
                    title: "Частицы вокруг профиля",
                    rightText: self.particlesTitle(profile.particlesEffect),
                    showChevron: false,
                    palette: palette
                ),
                AuraGramRowView(
                    icon: "star.circle.fill",
                    title: "Визуальный баланс Stars",
                    subtitle: "число в паспорте, реальный баланс не меняется",
                    rightText: profile.fakeStarsDisplay.map { "\($0) ★" } ?? "Стандартный",
                    showChevron: false,
                    palette: palette
                )
            ], palette: palette))
        }

        let footer = AuraGramUI.label("AuraGram 1.0 · Telegram iOS 13.5\nСоздатели: @yuanqisup, @itz_yuanqi и @aurasnowy · GPLv3", size: 12, weight: .semibold, color: palette.mutedText, lines: 0, align: .center)
        self.stack.addArrangedSubview(footer)
    }

    /// Two-column grid of visual NFT cards. Tapping a card makes it active.
    private func makeNFTGrid(profile: AuraGramUserCosmeticsProfile, palette: AuraGramThemePalette) -> UIView {
        let rows = UIStackView()
        rows.axis = .vertical
        rows.spacing = 12
        rows.translatesAutoresizingMaskIntoConstraints = false
        var index = 0
        while index < profile.visualNFTs.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 12
            row.distribution = .fillEqually
            row.translatesAutoresizingMaskIntoConstraints = false
            for _ in 0..<2 {
                if index < profile.visualNFTs.count {
                    let nft = profile.visualNFTs[index]
                    let card = AuraGramNFTView(nft: nft, palette: palette)
                    card.isActive = profile.activeNFTId == nft.id
                    card.addAction(UIAction { [weak self] _ in
                        guard let self else { return }
                        AuraGramCosmetics.updateProfile(for: self.env.username) { updated in
                            updated.activeNFTId = nft.id
                        }
                        self.rebuild()
                    }, for: .touchUpInside)
                    row.addArrangedSubview(card)
                } else {
                    row.addArrangedSubview(UIView())
                }
                index += 1
            }
            rows.addArrangedSubview(row)
        }
        return rows
    }

    private func particlesTitle(_ value: String) -> String {
        switch value {
        case "sparkles": return "Искры"
        case "snow": return "Снег"
        case "matrix": return "Матрица"
        case "hearts": return "Сердечки"
        default: return "Нет"
        }
    }

    private func presentPromoRedeemModal(palette: AuraGramThemePalette) {
        let field = UITextField()
        field.placeholder = "AG-XXXXXX-XXXX"
        field.backgroundColor = palette.cardElevated
        field.textColor = palette.primaryText
        field.font = AuraGramUI.font(16, weight: .semibold, monospaced: true)
        field.textAlignment = .center
        field.layer.cornerRadius = 14
        field.autocorrectionType = .no
        field.autocapitalizationType = .allCharacters
        field.translatesAutoresizingMaskIntoConstraints = false
        field.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let modal = AuraGramModalAlertController(
            title: "Активация промокода",
            message: "Введи код от @yuanqisup, @aurasnowy или @itz_yuanqi.",
            bodyView: field,
            actions: [
                (title: "Активировать", isPrimary: true, isDestructive: false, handler: { [weak self] in
                    guard let self else { return }
                    switch AuraGramCosmetics.redeemPromoCode(field.text ?? "") {
                    case let .success(msg):
                        showInfoSheet(title: "Код активирован!", message: msg, env: self.env)
                        self.rebuild()
                    case let .failure(err):
                        showInfoSheet(title: "Ошибка промокода", message: err.localizedDescription, env: self.env)
                    }
                }),
                (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
            ]
        )
        self.env.onPresent(modal)
    }

    // MARK: - Приватность (реальные хуки TelegramCore / TelegramUI)
    private func buildPrivacyPage(palette: AuraGramThemePalette) {
        self.addSectionHeader("Режим призрака AuraGram", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            self.modToggleRow(key: "hideOnline", icon: "eye.slash.fill", title: "Скрывать статус «в сети»", subtitle: "принудительно отправляет offline вместо online", info: "Перехватывает updateStatus в TelegramCore и не даёт клиенту отправлять статус online.", palette: palette),
            self.modToggleRow(key: "hideRead", icon: "checkmark.circle", title: "Не отправлять прочтение", subtitle: "читать сообщения и посты без синих галочек", info: "Блокирует отправку messages.readHistory, channels.readHistory и readMessageContents.", palette: palette),
            self.modToggleRow(key: "hideTyping", icon: "ellipsis.bubble", title: "Скрывать «печатает...»", subtitle: "не передавать набор текста, запись голоса и видео", info: "Блокирует отправку messages.setTyping и setEncryptedTyping.", palette: palette),
            self.modToggleRow(key: "ghostStories", icon: "circle.dashed.inset.filled", title: "Смотреть истории незаметно", subtitle: "скрывает просмотр историй от автора", info: "Блокирует отправку stories.readStories в TelegramCore.", palette: palette),
            self.modToggleRow(key: "antiDelete", icon: "trash.slash", title: "Сохранять удалённые сообщения", subtitle: "сохраняет удалённые собеседником сообщения с пометкой", info: "Игнорирует серверное удаление сообщений и помечает их как удалённые.", palette: palette),
            self.modToggleRow(key: "confirmCalls", icon: "phone.badge.checkmark", title: "Подтверждать звонки", subtitle: "спрашивает подтверждение перед началом вызова", info: "Предотвращает случайные звонки в чате и профиле.", palette: palette)
        ], palette: palette))
    }

    // MARK: - Чаты (только настройки мода)
    private func buildChatsPage(palette: AuraGramThemePalette) {
        self.addSectionHeader("Оформление списка чатов", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "rectangle.grid.1x2.fill",
                title: "Карточки чатов в списке",
                subtitle: "скруглённые блоки с отступами в стиле AuraGram",
                infoText: "Рисует каждый чат отдельной скруглённой карточкой с отступами и скрывает разделители.",
                switchInitial: AuraGramAppearance.chatCardsEnabled,
                palette: palette,
                onToggle: { val in AuraGramAppearance.chatCardsEnabled = val },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Карточки чатов", message: "Оформляет список чатов отдельными скруглёнными карточками без сплошных полос-разделителей.", env: self.env)
                }
            ),
            AuraGramRowView(
                icon: "capsule.fill",
                title: "Акцентные капсулы папок",
                subtitle: "подсвечивать выбранную папку цветом акцента",
                infoText: "Окрашивает активную папку в верхней панели в ваш акцентный цвет.",
                switchInitial: AuraGramAppearance.chatPillFoldersEnabled,
                palette: palette,
                onToggle: { val in AuraGramAppearance.chatPillFoldersEnabled = val },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Капсулы папок", message: "Применяет цвет акцента к активной капсуле папок чатов сверху.", env: self.env)
                }
            ),
            AuraGramRowView(
                icon: "rectangle.stack.fill",
                title: "Чаты первой вкладкой",
                subtitle: "открывать список чатов слева (после перезапуска)",
                infoText: "Реальная настройка порядка вкладок в TelegramRootController.",
                switchInitial: AuraGramAppearance.chatsFirstTab,
                palette: palette,
                onToggle: { val in AuraGramAppearance.chatsFirstTab = val },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Чаты первой вкладкой", message: "Управляет позицией вкладки чатов в корневом таббаре AuraGram.", env: self.env)
                }
            )
        ], palette: palette))

        self.addSectionHeader("Удобство и поведение", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            self.modToggleRow(key: "secondsTime", icon: "clock.fill", title: "Время с секундами", subtitle: "показывать секунды в метках сообщений", info: "Добавляет секунды к времени сообщений.", palette: palette),
            self.modToggleRow(key: "noNextChannel", icon: "arrow.down.to.line", title: "Отключить переход к каналу", subtitle: "не перелистывать на следующий канал внизу", info: "Отключает переключение на следующий канал по свайпу вниз.", palette: palette),
            self.modToggleRow(key: "hideStories", icon: "circle.dashed", title: "Скрывать истории в списке", subtitle: "компактная шапка списка чатов", info: "Скрывает полосу историй в списке чатов.", palette: palette),
            self.modToggleRow(key: "disableSwipeNext", icon: "hand.raised.slash.fill", title: "Отключить свайп назад в медиа", subtitle: "предотвращает случайное закрытие фото", info: "Сохраняет параметр жеста закрытия медиа.", palette: palette)
        ], palette: palette))
    }

    // MARK: - Медиа и анимации (только настройки мода)
    private func buildMediaPage(palette: AuraGramThemePalette) {
        self.addSectionHeader("Параметры медиа мода", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            self.modToggleRow(key: "highQualityPhoto", icon: "photo.fill", title: "Фото в высоком качестве", subtitle: "предпочитать максимальное разрешение при отправке", info: "Устанавливает высокий профиль сжатия фото.", palette: palette),
            self.modToggleRow(key: "autoplayGif", icon: "play.rectangle.fill", title: "Автовоспроизведение GIF", subtitle: "плавное воспроизведение в ленте чата", info: "Автоматически проигрывает GIF и видео без лишнего тапа.", palette: palette),
            self.modToggleRow(key: "confirmStickers", icon: "face.smiling.fill", title: "Подтверждать отправку стикеров", subtitle: "защита от случайного тапа по стикеру", info: "Запрашивает подтверждение перед отправкой стикера.", palette: palette),
            self.modToggleRow(key: "autoRevealSpoiler", icon: "eye.fill", title: "Раскрывать спойлеры текста", subtitle: "автоматически показывать скрытый текст", info: "Удобно при просмотре длинных постов со спойлерами.", palette: palette)
        ], palette: palette))

        self.addSectionHeader("Локальное обслуживание", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "trash.fill",
                title: "Очистить кэш мода AuraGram",
                subtitle: "очищает сетевой кэш URLCache без выхода из аккаунта",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    URLCache.shared.removeAllCachedResponses()
                    showInfoSheet(title: "Кэш очищен", message: "Локальный сетевой кэш URLCache очищен.", env: self.env)
                }
            )
        ], palette: palette))
    }

    // MARK: - Вид и таббар
    private func buildTabBarPage(palette: AuraGramThemePalette) {
        self.addSectionHeader("Нижний таббар AuraGramDockView", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "dock.rectangle",
                title: "Плавающий таббар",
                subtitle: "двухсекционная панель AuraGram вместо штатной",
                infoText: "Мгновенно переключает нижний док AuraGram и стандартный таббар Telegram.",
                switchInitial: AuraGramAppearance.floatingDockEnabled,
                palette: palette,
                onToggle: { val in AuraGramAppearance.floatingDockEnabled = val },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Плавающий таббар", message: "При выключении возвращается штатная нижняя панель Telegram. Изменение применяется мгновенно.", env: self.env)
                }
            ),
            AuraGramRowView(
                icon: "character.textbox",
                title: "Подпись активной вкладки",
                subtitle: "показывать название рядом с выбранной иконкой",
                infoText: "Скрытие подписи делает капсулу вкладок максимально компактной.",
                switchInitial: AuraGramAppearance.showTabLabels,
                palette: palette,
                onToggle: { val in AuraGramAppearance.showTabLabels = val },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Подпись вкладки", message: "Когда включено — активная вкладка расширяется и показывает название; когда выключено — отображаются только иконки.", env: self.env)
                }
            ),
            AuraGramRowView(
                icon: "arrow.down.to.line.compact",
                title: "Компактный отступ снизу",
                subtitle: "опустить плавающую панель ближе к краю",
                infoText: "Уменьшает нижний отступ панели с 12 pt до 6 pt.",
                switchInitial: AuraGramAppearance.compactDock,
                palette: palette,
                onToggle: { val in AuraGramAppearance.compactDock = val },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Компактный отступ", message: "Смещает панель чуть ниже на экранах с полосой Home.", env: self.env)
                }
            ),
            AuraGramRowView(
                icon: "waveform.path",
                title: "Плавные анимации",
                subtitle: "пружинные переходы док-панели и окон мода",
                infoText: "Уважает системную настройку «Уменьшение движения».",
                switchInitial: AuraGramAppearance.animationsEnabled,
                palette: palette,
                onToggle: { val in AuraGramAppearance.animationsEnabled = val },
                onInfoTap: { [weak self] in
                    guard let self else { return }
                    showInfoSheet(title: "Анимации", message: "Отключает пружинное перемещение таббара и плавные переходы диалогов мода.", env: self.env)
                }
            )
        ], palette: palette))
    }

    // MARK: - Шрифт клиента
    private func buildFontsPage(palette: AuraGramThemePalette) {
        let previewCard = AuraGramUI.makeCard(palette: palette, radius: 22)
        let sampleTitle = AuraGramUI.label("Мой стиль — мой Telegram", size: 20, weight: .bold, color: palette.primaryText, lines: 1, align: .center)
        let sampleBody = AuraGramUI.label("Привет! Шрифт применяется ко всем сообщениям, заголовкам, чатам и настройкам.", size: 14, weight: .regular, color: palette.secondaryText, lines: 0, align: .center)
        let previewStack = UIStackView(arrangedSubviews: [sampleTitle, sampleBody])
        previewStack.axis = .vertical
        previewStack.spacing = 6
        previewStack.translatesAutoresizingMaskIntoConstraints = false
        previewCard.addSubview(previewStack)
        NSLayoutConstraint.activate([
            previewStack.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 18),
            previewStack.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -18),
            previewStack.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 16),
            previewStack.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -16)
        ])
        self.stack.addArrangedSubview(previewCard)

        self.addSectionHeader("Глобальный шрифт (везде в клиенте)", palette: palette)
        let fontRows = AuraGramFontChoice.allCases.map { choice in
            AuraGramRowView(
                icon: choice == .monospaced ? "terminal.fill" : "textformat",
                title: choice.title,
                rightText: AuraGramAppearance.fontChoice == choice ? "Выбран" : nil,
                palette: palette,
                onTap: { [weak self] in
                    AuraGramAppearance.fontChoice = choice
                    self?.env.onThemeChanged()
                }
            )
        }
        self.stack.addArrangedSubview(makeGroupedCard(rows: fontRows, palette: palette))
    }

    // MARK: - Админ-панель (@yuanqisup · @itz_yuanqi · @aurasnowy)
    private func buildAdminPage(palette: AuraGramThemePalette) {
        guard AuraGramCosmetics.isAdmin(username: self.env.username) else {
            self.stack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(
                    icon: "lock.fill",
                    title: "Доступ ограничен",
                    subtitle: "Админ-панель доступна только @yuanqisup, @itz_yuanqi и @aurasnowy.",
                    showChevron: false,
                    palette: palette
                )
            ], palette: palette))
            return
        }

        let currentProfile = AuraGramCosmetics.profile(for: self.env.username)

        self.addSectionHeader("Выдача косметики и НФТ (локальный профиль этого устройства)", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "rosette",
                title: "Выдать бейдж",
                subtitle: "Developer, Supporter, Bug Hunter, Менеджер, Фишка-дел, Медийка",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminTargetPicker(title: "Кому выдать бейдж?") { targetUser in
                        var actions = AuraGramCosmetics.badges.map { badge in
                            (title: badge.title, isPrimary: false, isDestructive: false, handler: {
                                AuraGramCosmetics.updateProfile(for: targetUser) { p in
                                    if !p.unlockedBadges.contains(badge.id) { p.unlockedBadges.append(badge.id) }
                                    p.activeBadgeId = badge.id
                                }
                                showInfoSheet(title: "Бейдж выдан", message: "«\(badge.title)» сохранён в локальном профиле @\(targetUser).", env: self.env)
                            })
                        }
                        actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                        self.env.onPresent(AuraGramModalAlertController(title: "Выбор бейджа", message: "Получатель: @\(targetUser)", actions: actions))
                    }
                }
            ),
            AuraGramRowView(
                icon: "circle.dashed",
                title: "Выдать рамку аватара",
                subtitle: "Ангельское свечение, Неон, Золото, Nothing Crimson и др.",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminTargetPicker(title: "Кому выдать рамку?") { targetUser in
                        var actions = AuraGramCosmetics.frames.filter { $0.id != "none" }.map { frame in
                            (title: frame.title, isPrimary: false, isDestructive: false, handler: {
                                AuraGramCosmetics.updateProfile(for: targetUser) { p in
                                    if !p.unlockedFrames.contains(frame.id) { p.unlockedFrames.append(frame.id) }
                                    p.activeFrameId = frame.id
                                }
                                showInfoSheet(title: "Рамка выдана", message: "Рамка «\(frame.title)» сохранена в локальном профиле @\(targetUser).", env: self.env)
                            })
                        }
                        actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                        self.env.onPresent(AuraGramModalAlertController(title: "Выбор рамки", message: "Получатель: @\(targetUser)", actions: actions))
                    }
                }
            ),
            AuraGramRowView(
                icon: "textformat.alt",
                title: "Выдать градиент для ника",
                subtitle: "Северное сияние, Закат, Золото, Nothing Red и др.",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminTargetPicker(title: "Кому выдать градиент?") { targetUser in
                        var actions = AuraGramCosmetics.gradients.filter { $0.id != "solid" }.map { grad in
                            (title: grad.title, isPrimary: false, isDestructive: false, handler: {
                                AuraGramCosmetics.updateProfile(for: targetUser) { p in
                                    if !p.unlockedGradients.contains(grad.id) { p.unlockedGradients.append(grad.id) }
                                    p.activeGradientId = grad.id
                                }
                                showInfoSheet(title: "Градиент выдан", message: "Градиент «\(grad.title)» выдан @\(targetUser).", env: self.env)
                            })
                        }
                        actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                        self.env.onPresent(AuraGramModalAlertController(title: "Выбор градиента", message: "Получатель: @\(targetUser)", actions: actions))
                    }
                }
            ),
            AuraGramRowView(
                icon: "diamond.fill",
                title: "Выдать визуальный NFT (только для мода)",
                subtitle: "Plush Pepe, Durov's Cap, Astral Shard или свой кастомный NFT",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminTargetPicker(title: "Кому выдать NFT?") { targetUser in
                        var actions = AuraGramCosmetics.nftTemplates.map { tpl in
                            (title: "\(tpl.name) #\(tpl.number)", isPrimary: false, isDestructive: false, handler: {
                                let granted = AuraGramVisualNFT(
                                    id: "\(tpl.id)-\(Int.random(in: 100...9999))",
                                    name: tpl.name,
                                    number: Int.random(in: 1...999),
                                    symbolName: tpl.symbolName,
                                    backdropHex: tpl.backdropHex,
                                    accentHex: tpl.accentHex,
                                    rarity: tpl.rarity
                                )
                                AuraGramCosmetics.updateProfile(for: targetUser) { p in
                                    p.visualNFTs.append(granted)
                                    p.activeNFTId = granted.id
                                }
                                showInfoSheet(title: "NFT выдан!", message: "\(granted.name) #\(granted.number) добавлен в локальный профиль @\(targetUser) на этом устройстве.", env: self.env)
                            })
                        }
                        actions.append((title: "Создать свой NFT...", isPrimary: true, isDestructive: false, handler: {
                            self.presentCustomNFTCreator(for: targetUser, palette: palette)
                        }))
                        actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                        self.env.onPresent(AuraGramModalAlertController(title: "Выбор визуального NFT", message: "Только клиенты AuraGram · @\(targetUser)", actions: actions))
                    }
                }
            )
        ], palette: palette))

        self.addSectionHeader("Генератор промокодов", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "qrcode",
                title: "Создать кросс-клиентский промокод",
                subtitle: "самодостаточный код, активируется на любом устройстве",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminPromoGenerator(palette: palette)
                }
            ),
            AuraGramRowView(
                icon: "plus.rectangle.on.folder.fill",
                title: "Создать именной промокод (локально)",
                subtitle: "например AURA-VIP или SNOWY-2026 на всё сразу",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    let field = UITextField()
                    field.placeholder = "SNOWY-VIP"
                    field.backgroundColor = palette.cardElevated
                    field.textColor = palette.primaryText
                    field.font = AuraGramUI.font(16, weight: .bold, monospaced: true)
                    field.textAlignment = .center
                    field.layer.cornerRadius = 14
                    field.autocapitalizationType = .allCharacters
                    field.translatesAutoresizingMaskIntoConstraints = false
                    field.heightAnchor.constraint(equalToConstant: 44).isActive = true
                    let modal = AuraGramModalAlertController(
                        title: "Именной промокод",
                        message: "Выдаст набор: Developer + Ангельское свечение + Aurora градиент + Plush Pepe NFT + Premium ★",
                        bodyView: field,
                        actions: [
                            (title: "Создать код", isPrimary: true, isDestructive: false, handler: {
                                let raw = (field.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                                let code = raw.isEmpty ? "AURA-VIP-\(Int.random(in: 100...999))" : raw
                                AuraGramCosmetics.registerCustomPromo(AuraGramPromoReward(
                                    code: code,
                                    badgeId: "developer",
                                    frameId: "angel",
                                    gradientId: "aurora",
                                    nftTemplateId: "pepe",
                                    fakePremium: true,
                                    particlesEffect: "sparkles",
                                    titleText: "Aura VIP"
                                ))
                                UIPasteboard.general.string = code
                                showInfoSheet(title: "Промокод создан", message: "Код \(code) сохранён и скопирован в буфер обмена.", env: self.env)
                            }),
                            (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
                        ]
                    )
                    self.env.onPresent(modal)
                }
            )
        ], palette: palette))

        self.addSectionHeader("Разные приколы и спецэффекты (только клиенты мода)", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "star.fill",
                title: "Визуальный Telegram Premium ★",
                subtitle: "значок звезды и престижа в карточках мода",
                switchInitial: currentProfile.fakePremium,
                palette: palette,
                onToggle: { [weak self] on in
                    guard let self else { return }
                    AuraGramCosmetics.updateProfile(for: self.env.username) { $0.fakePremium = on }
                }
            ),
            AuraGramRowView(
                icon: "sparkles",
                title: "Эффект частиц на профиле",
                rightText: self.particlesTitle(currentProfile.particlesEffect),
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    let effects = ["none", "sparkles", "snow", "matrix", "hearts"]
                    var actions = effects.map { fx in
                        (title: self.particlesTitle(fx), isPrimary: currentProfile.particlesEffect == fx, isDestructive: false, handler: {
                            AuraGramCosmetics.updateProfile(for: self.env.username) { $0.particlesEffect = fx }
                        })
                    }
                    actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                    self.env.onPresent(AuraGramModalAlertController(title: "Частицы вокруг профиля", message: "Выбор сохраняется в локальном профиле. Отрисовка частиц в паспорте ещё не подключена.", actions: actions))
                }
            ),
            AuraGramRowView(
                icon: "tag.fill",
                title: "Кастомный титул под ником",
                rightText: currentProfile.customTitle ?? "Нет",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    let field = UITextField()
                    field.text = currentProfile.customTitle
                    field.placeholder = "Создатель AuraGram"
                    field.backgroundColor = palette.cardElevated
                    field.textColor = palette.primaryText
                    field.font = AuraGramUI.font(15, weight: .semibold)
                    field.textAlignment = .center
                    field.layer.cornerRadius = 14
                    field.translatesAutoresizingMaskIntoConstraints = false
                    field.heightAnchor.constraint(equalToConstant: 44).isActive = true
                    let modal = AuraGramModalAlertController(
                        title: "Титул под ником",
                        message: "Отображается в карточках профиля у клиентов мода.",
                        bodyView: field,
                        actions: [
                            (title: "Сохранить", isPrimary: true, isDestructive: false, handler: {
                                let t = field.text?.trimmingCharacters(in: .whitespacesAndNewlines)
                                AuraGramCosmetics.updateProfile(for: self.env.username) { $0.customTitle = (t?.isEmpty == false) ? t : nil }
                            }),
                            (title: "Сбросить", isPrimary: false, isDestructive: true, handler: {
                                AuraGramCosmetics.updateProfile(for: self.env.username) { $0.customTitle = nil }
                            }),
                            (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
                        ]
                    )
                    self.env.onPresent(modal)
                }
            ),
            AuraGramRowView(
                icon: "star.circle.fill",
                title: "Фейковый баланс Stars ★",
                rightText: currentProfile.fakeStarsDisplay.map { "\($0)" } ?? "Выкл",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    let presets = [777, 1337, 99999, 1000000]
                    var actions = presets.map { num in
                        (title: "\(num) ★", isPrimary: false, isDestructive: false, handler: {
                            AuraGramCosmetics.updateProfile(for: self.env.username) { $0.fakeStarsDisplay = num }
                        })
                    }
                    actions.append((title: "Отключить", isPrimary: false, isDestructive: true, handler: {
                        AuraGramCosmetics.updateProfile(for: self.env.username) { $0.fakeStarsDisplay = nil }
                    }))
                    actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                    self.env.onPresent(AuraGramModalAlertController(title: "Визуальные Stars", message: "Шуточный баланс Stars (только визуал).", actions: actions))
                }
            )
        ], palette: palette))
    }

    private func presentAdminTargetPicker(title: String, onPicked: @escaping (String) -> Void) {
        let palette = AuraGramThemePalette.current()
        let selfName = AuraGramCosmetics.normalizeUsername(self.env.username) ?? "aurasnowy"
        let field = UITextField()
        field.text = "@\(selfName)"
        field.placeholder = "@username"
        field.backgroundColor = palette.cardElevated
        field.textColor = palette.primaryText
        field.font = AuraGramUI.font(15, weight: .semibold)
        field.textAlignment = .center
        field.layer.cornerRadius = 14
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.translatesAutoresizingMaskIntoConstraints = false
        field.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let modal = AuraGramModalAlertController(
            title: title,
            message: "Укажи @username получателя или оставь свой аккаунт.",
            bodyView: field,
            actions: [
                (title: "Выбрать", isPrimary: true, isDestructive: false, handler: {
                    let clean = AuraGramCosmetics.normalizeUsername(field.text) ?? selfName
                    onPicked(clean)
                }),
                (title: "Себе (@\(selfName))", isPrimary: false, isDestructive: false, handler: {
                    onPicked(selfName)
                }),
                (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
            ]
        )
        self.env.onPresent(modal)
    }

    private func presentCustomNFTCreator(for targetUser: String, palette: AuraGramThemePalette) {
        let nameField = UITextField()
        nameField.placeholder = "Название NFT (напр. Crystal Cat)"
        nameField.backgroundColor = palette.cardElevated
        nameField.textColor = palette.primaryText
        nameField.font = AuraGramUI.font(15, weight: .semibold)
        nameField.textAlignment = .center
        nameField.layer.cornerRadius = 14
        nameField.translatesAutoresizingMaskIntoConstraints = false
        nameField.heightAnchor.constraint(equalToConstant: 42).isActive = true

        let numField = UITextField()
        numField.placeholder = "Номер (напр. 777)"
        numField.keyboardType = .numberPad
        numField.backgroundColor = palette.cardElevated
        numField.textColor = palette.primaryText
        numField.font = AuraGramUI.font(15, weight: .semibold)
        numField.textAlignment = .center
        numField.layer.cornerRadius = 14
        numField.translatesAutoresizingMaskIntoConstraints = false
        numField.heightAnchor.constraint(equalToConstant: 42).isActive = true

        let body = UIStackView(arrangedSubviews: [nameField, numField])
        body.axis = .vertical
        body.spacing = 10

        let modal = AuraGramModalAlertController(
            title: "Создать свой NFT",
            message: "Появится в локальном профиле @\(targetUser) в паспорте «Настроек мода» на этом устройстве.",
            bodyView: body,
            actions: [
                (title: "Выдать NFT", isPrimary: true, isDestructive: false, handler: { [weak self] in
                    guard let self else { return }
                    let nftName = (nameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let number = Int(numField.text ?? "") ?? Int.random(in: 1...999)
                    let nft = AuraGramVisualNFT(
                        id: "custom-\(Int.random(in: 1000...99999))",
                        name: nftName.isEmpty ? "Aura Relic" : nftName,
                        number: max(1, number),
                        symbolName: "sparkles",
                        backdropHex: "#192338",
                        accentHex: AuraGramAppearance.hexString(from: AuraGramAppearance.effectiveAccent),
                        rarity: "Custom Admin · 1/1"
                    )
                    AuraGramCosmetics.updateProfile(for: targetUser) { p in
                        p.visualNFTs.append(nft)
                        p.activeNFTId = nft.id
                    }
                    showInfoSheet(title: "Кастомный NFT выдан", message: "\(nft.name) #\(nft.number) добавлен для @\(targetUser).", env: self.env)
                }),
                (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
            ]
        )
        self.env.onPresent(modal)
    }

    private func presentAdminPromoGenerator(palette: AuraGramThemePalette) {
        var bIdx: Int? = 0
        var fIdx: Int? = 1
        var gIdx: Int? = 1
        var nIdx: Int? = 0
        var fakePrem = true

        let body = UIStackView()
        body.axis = .vertical
        body.spacing = 8

        let pickerInfo = AuraGramUI.label("Набор 1: Developer + Ангельское свечение + Aurora + Plush Pepe NFT\nНабор 2: Supporter + Неон + Золото + Durov's Cap NFT\nНабор 3: All Badges Pack (Bug Hunter + Nothing Crimson + Dot Bot)", size: 13, weight: .medium, color: palette.secondaryText, lines: 0, align: .left)
        body.addArrangedSubview(pickerInfo)

        let issueCode: () -> Void = {
            let code = AuraGramCosmetics.generateUniversalPromo(
                badgeIdx: bIdx,
                frameIdx: fIdx,
                gradientIdx: gIdx,
                nftIdx: nIdx,
                fakePremium: fakePrem,
                particlesIdx: 1
            )
            UIPasteboard.general.string = code
            showInfoSheet(title: "Промокод готов!", message: "Универсальный код:\n\n\(code)\n\nСкопирован в буфер. Его можно активировать на любом iPhone с AuraGram.", env: self.env)
        }

        let modal = AuraGramModalAlertController(
            title: "Создать промокод AG",
            message: "Локальные подарочные коды работают без сервера и не имеют денежной стоимости.",
            bodyView: body,
            actions: [
                (title: "Код: Developer + Pepe NFT", isPrimary: true, isDestructive: false, handler: {
                    bIdx = 0; fIdx = 1; gIdx = 1; nIdx = 0; fakePrem = true
                    issueCode()
                }),
                (title: "Код: Supporter + Durov's Cap", isPrimary: false, isDestructive: false, handler: {
                    bIdx = 1; fIdx = 2; gIdx = 3; nIdx = 1; fakePrem = true
                    issueCode()
                }),
                (title: "Код: Nothing Bot + Crimson", isPrimary: false, isDestructive: false, handler: {
                    bIdx = 4; fIdx = 4; gIdx = 4; nIdx = 5; fakePrem = true
                    issueCode()
                }),
                (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
            ]
        )
        self.env.onPresent(modal)
    }

    // MARK: - Дополнительно / О моде
    private func buildAdvancedPage(palette: AuraGramThemePalette) {
        self.addSectionHeader("О клиенте AuraGram", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "info.circle.fill",
                title: "AuraGram 1.0 · Telegram iOS 13.5",
                subtitle: self.env.isPersonalTest ? "Режим: Personal iPhone Test (без App Group)" : "Стандартная сборка клиента",
                showChevron: false,
                palette: palette
            ),
            AuraGramRowView(
                icon: "paperplane.fill",
                title: "Канал @auragrammod",
                subtitle: "открыть официальный канал проекта",
                palette: palette,
                onTap: { [weak self] in self?.env.onOpenURL("https://t.me/auragrammod") }
            ),
            AuraGramRowView(
                icon: "person.2.fill",
                title: "Создатели AuraGram",
                subtitle: "@yuanqisup · @itz_yuanqi · @aurasnowy · GNU GPLv3",
                showChevron: false,
                palette: palette
            )
        ], palette: palette))

        self.addSectionHeader("Управление настройками", palette: palette)
        let onboardingRow = AuraGramRowView(
            icon: "wand.and.stars",
            title: "Сбросить статус первого входа",
            subtitle: "снова покажет приветствие при входе или добавлении аккаунта",
            palette: palette,
            onTap: { [weak self] in
                guard let self else { return }
                AuraGramAppearance.onboardingCompleted = false
                showInfoSheet(title: "Онбординг сброшен", message: "Экран первого входа и настройки стиля снова откроется при выходе или добавлении нового аккаунта.", env: self.env)
            }
        )
        let exportRow = AuraGramRowView(
            icon: "square.and.arrow.up",
            title: "Экспорт настроек JSON",
            subtitle: "сохранить локальные параметры оформления и мода",
            palette: palette
        )
        exportRow.onTap = { [weak self, weak exportRow] in
            guard let self, let sourceView = exportRow else { return }
            self.env.onShareText(AuraGramAppearance.exportJSON(), sourceView)
        }
        let resetRow = AuraGramRowView(
            icon: "arrow.counterclockwise",
            title: "Сбросить настройки мода",
            subtitle: "вернуть стиль Liquid Glass, таббар и тумблеры по умолчанию",
            palette: palette,
            onTap: { [weak self] in
                guard let self else { return }
                let modal = AuraGramModalAlertController(
                    title: "Сбросить настройки AuraGram?",
                    message: "Все локальные параметры мода, цвета и тумблеры вернутся к исходным.",
                    actions: [
                        (title: "Сбросить", isPrimary: false, isDestructive: true, handler: { [weak self] in
                            AuraGramAppearance.resetAll()
                            self?.env.onThemeChanged()
                        }),
                        (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
                    ]
                )
                self.env.onPresent(modal)
            }
        )
        self.stack.addArrangedSubview(makeGroupedCard(rows: [onboardingRow, exportRow, resetRow], palette: palette))
    }

    private func modToggleRow(key: String, icon: String, title: String, subtitle: String, info: String, palette: AuraGramThemePalette) -> AuraGramRowView {
        return AuraGramRowView(
            icon: icon,
            title: title,
            subtitle: subtitle,
            infoText: info,
            switchInitial: AuraGramAppearance.modBool(key),
            palette: palette,
            onToggle: { value in AuraGramAppearance.setModBool(key, value) },
            onInfoTap: { [weak self] in
                guard let self else { return }
                showInfoSheet(title: title, message: info, env: self.env)
            }
        )
    }
}
