// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit
#if !AURAGRAM_PREVIEW
import TabBarUI
#endif
#if !AURAGRAM_PREVIEW
import TelegramPresentationData
import TelegramCore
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
    var onOpenCloudGifts: (Bool) -> Void = { _ in }
    var onOpenProxy: () -> Void = {}
    var automaticProxy = false
    var onAutomaticProxy: (Bool) -> Void = { _ in }
    var onFindProxy: () -> Void = {}
    var onOpenMAX: () -> Void = {}
    var onCommunity: (Bool) -> Void = { _ in }
    var onRedeem: (String,@escaping (String?) -> Void) -> Void = { _,done in done("Нужен вход в AuraGram.") }
    var onSound: (String) -> Void = { _ in }
    var onVideoWall: () -> Void = {}
    var onBanner: () -> Void = {}
    var onUpdates: () -> Void = {}
    var onTelegramStars: () -> Void = {}
    var cloudId: Int64 = 0

    var canCreate: Bool {
        guard let username, AuraGramCosmetics.isAdmin(username: username) else { return false }
        #if AURAGRAM_PREVIEW
        return true
        #else
        return AuraGramCloudGifts.hasCreatorSession(cloudId)
        #endif
    }

    var linked: Bool {
        #if AURAGRAM_PREVIEW
        return true
        #else
        return AuraGramCloudGifts.isConnected(accountId: cloudId)
        #endif
    }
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
    private var quickUpdates: [(Bool) -> Void] = []
    private var env: AuraGramSettingsEnvironment
    private var appearanceObserver: NSObjectProtocol?

    init(environment: AuraGramSettingsEnvironment) {
        self.env = environment
        super.init(frame: .zero)
        self.setupLayout()
        self.rebuild()
        self.appearanceObserver = NotificationCenter.default.addObserver(forName: AuraGramAppearance.changed, object: nil, queue: .main) { [weak self] note in
            if note.userInfo?[AuraGramAppearance.toggleChangeKey] as? Bool == true {
                self?.quickUpdates.forEach { $0(true) }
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
        self.quickUpdates.removeAll()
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

        self.bentoStack.addArrangedSubview(self.makeAppearanceCard(palette: palette))
        func group(_ title: String, _ rows: [UIView]) {
            let caption = AuraGramUI.label(title, size: 15, weight: .semibold, color: palette.secondaryText)
            self.bentoStack.addArrangedSubview(caption)
            self.bentoStack.addArrangedSubview(makeGroupedCard(rows: rows, palette: palette))
        }
        func heading(_ title: String) {
            self.bentoStack.addArrangedSubview(AuraGramUI.label(title, size: 15, weight: .bold, color: palette.secondaryText))
        }
        func link(_ icon: String, _ title: String, _ page: AuraGramDestinationID, small: Bool = false, tinted: Bool = false) -> UIView {
            return self.tile(icon, title, palette, small: small, tinted: tinted) { [weak self] in self?.env.onOpenSection(page) }
        }
        heading("Быстрые настройки")
        self.tiles([
            link("paintpalette.fill", "Интерфейс", .appearance),
            link("lock.shield.fill", "Приватность", .privacy, tinted: true)
        ], leading: 0.56)
        self.tiles([
            link("bubble.left.and.bubble.right.fill", "Чаты и папки", .chats, tinted: true),
            self.tile("sun.max.fill", "Свечение непрочитанных", palette, key: "unreadGlow")
        ], leading: 0.44)
        self.tiles([
            link("photo.fill", "Медиа", .media, small: true),
            link("textformat.size", "Шрифт", .fonts, small: true),
            link("dock.rectangle", "Таббар", .tabBar, small: true)
        ])
        self.tiles([
            self.tile("arrow.down.circle.fill", "Обновления", palette) { [weak self] in self?.env.onUpdates() },
            link("slider.horizontal.3", "Дополнительно", .advanced)
        ], leading: 0.46)
        heading("Мой профиль")
        self.tiles([
            link("sparkles", "Визуал", .visual, tinted: true),
            link("rosette", "Оформление профиля", .badges)
        ], leading: 0.44)
        self.bentoStack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(icon: "person.crop.circle.fill", title: "Мой Aura ID", subtitle: "Статус, достижения, витрина и новости", palette: palette, onTap: { [weak self] in
                self?.env.onCommunity(false)
            })
        ], palette: palette))
        if self.env.canCreate {
            heading("Для создателей")
            self.bentoStack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(icon:"crown.fill",title:"Панель создателя",subtitle:"Aura ID, рекомендации, коллекции и новости",palette:palette,onTap:{ [weak self] in self?.env.onCommunity(true) })
            ], palette: palette))
            self.tiles([
                self.tile("gift.fill", "Выдать подарок", palette, tinted: true) { [weak self] in self?.env.onOpenCloudGifts(true) },
                link("ticket.fill", "Промокоды и примерка", .admin)
            ], leading: 0.46)
        }
        group("Связь", [
            AuraGramRowView(icon: "network", title: "Telegram без VPN", subtitle: "При сбое — публичный прокси. Его владелец видит IP.", showChevron: false, switchInitial: self.env.automaticProxy, palette: palette, onToggle: { [weak self] enabled in
                self?.env.onAutomaticProxy(enabled)
            }),
            AuraGramRowView(icon: "server.rack", title: "Мои прокси", subtitle: "Сменить, добавить или отключить", palette: palette, onTap: { [weak self] in
                self?.env.onOpenProxy()
            })
        ])
        group("AuraGram", [
            AuraGramRowView(icon: "paperplane.fill", title: "Канал проекта", rightText: "@auragrammod", palette: palette, onTap: { [weak self] in
                self?.env.onOpenURL("https://t.me/auragrammod")
            })
        ])
        heading("Создатели")
        self.tiles([
            self.creatorCard("янки", handle: "itz_yuanqi", tint: .systemIndigo, palette: palette),
            self.creatorCard("снежный -w-", handle: "aurasnowy", tint: .systemTeal, palette: palette)
        ])
        self.bentoStack.addArrangedSubview(self.creatorCard("yuanqisup", handle: "yuanqisup", tint: .systemBlue, palette: palette, wide: true))
        self.applySearchFilter()
    }

    private func creatorCard(_ name: String, handle: String, tint: UIColor, palette: AuraGramThemePalette, wide: Bool = false) -> UIView {
        let control = UIControl()
        control.backgroundColor = palette.card
        control.layer.cornerRadius = 22
        control.layer.cornerCurve = .continuous
        control.accessibilityLabel = name + ", создатель, @" + handle
        control.isAccessibilityElement = true
        control.accessibilityTraits = .link
        control.addAction(UIAction { [weak self] _ in
            self?.env.onOpenURL("https://t.me/" + handle)
        }, for: .touchUpInside)

        let ice = UIColor(red: 178 / 255.0, green: 229 / 255.0, blue: 247 / 255.0, alpha: 1)
        let portrait = AuraGramUI.label(String(name.prefix(1)).uppercased(), size: 23, weight: .heavy, color: .white, align: .center)
        portrait.backgroundColor = tint.withAlphaComponent(0.7)
        portrait.layer.cornerRadius = 23
        portrait.clipsToBounds = true
        let title = AuraGramUI.label(name, size: 16, weight: .bold, color: ice, lines: 0, align: .center)
        let username = AuraGramUI.label("@" + handle, size: 13, weight: .medium, color: ice, align: .center)
        username.adjustsFontSizeToFitWidth = true
        username.minimumScaleFactor = 0.75
        let crown = UIImageView(image: UIImage(systemName: "crown.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)))
        crown.tintColor = .systemYellow
        let role = AuraGramUI.label("Создатель", size: 12, weight: .semibold, color: palette.secondaryText)
        let badge = UIStackView(arrangedSubviews: [crown, role])
        badge.spacing = 4
        badge.alignment = .center
        let text = UIStackView(arrangedSubviews: [title, username, badge])
        text.axis = .vertical
        text.spacing = 4
        text.alignment = wide ? .leading : .center
        let content = UIStackView(arrangedSubviews: [portrait, text])
        content.isUserInteractionEnabled = false
        content.axis = wide ? .horizontal : .vertical
        content.spacing = 10
        content.alignment = .center
        content.translatesAutoresizingMaskIntoConstraints = false
        control.addSubview(content)
        NSLayoutConstraint.activate([
            portrait.widthAnchor.constraint(equalToConstant: 46),
            portrait.heightAnchor.constraint(equalToConstant: 46),
            content.topAnchor.constraint(equalTo: control.topAnchor, constant: 14),
            content.bottomAnchor.constraint(equalTo: control.bottomAnchor, constant: -14),
            content.leadingAnchor.constraint(equalTo: control.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: control.trailingAnchor, constant: -12)
        ])
        return control
    }

    // Each row has its own proportions. Label constraints grow the whole row on smaller phones.
    private func tiles(_ items: [UIView], leading: CGFloat? = nil) {
        let line = UIStackView(arrangedSubviews: items)
        line.axis = .horizontal
        line.spacing = 10
        if let leading, items.count == 2 {
            items[0].widthAnchor.constraint(equalTo: line.widthAnchor, multiplier: leading, constant: -line.spacing * leading).isActive = true
        } else {
            line.distribution = .fillEqually
        }
        self.bentoStack.addArrangedSubview(line)
    }

    private func tile(_ icon: String, _ text: String, _ palette: AuraGramThemePalette, key: String? = nil,
                      small: Bool = false, tinted: Bool = false, action: (() -> Void)? = nil) -> UIView {
        let button = UIControl()
        button.layer.cornerRadius = small ? 19 : 23
        button.layer.cornerCurve = .continuous
        button.layer.borderWidth = 0.5
        button.layer.borderColor = palette.border.cgColor
        button.isAccessibilityElement = true
        button.accessibilityLabel = text
        button.accessibilityTraits = .button
        let image = UIImageView(image: AuraGramUI.iconImage(icon, pointSize: small ? 17 : 20))
        image.contentMode = .scaleAspectFit
        let label = AuraGramUI.label(text, size: small ? 13 : 15, weight: .bold, color: palette.primaryText)
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let margin: CGFloat = small ? 12 : 15
        for child in [image, label] {
            child.translatesAutoresizingMaskIntoConstraints = false
            child.isUserInteractionEnabled = false
            button.addSubview(child)
        }
        NSLayoutConstraint.activate([
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: small ? 82 : 102),
            image.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: margin),
            image.topAnchor.constraint(equalTo: button.topAnchor, constant: margin),
            image.widthAnchor.constraint(equalToConstant: small ? 21 : 24),
            image.heightAnchor.constraint(equalTo: image.widthAnchor),
            label.leadingAnchor.constraint(equalTo: image.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -margin + 3),
            label.topAnchor.constraint(greaterThanOrEqualTo: image.bottomAnchor, constant: small ? 10 : 14),
            label.bottomAnchor.constraint(equalTo: button.bottomAnchor, constant: -margin)
        ])
        image.tintColor = palette.accent
        button.backgroundColor = tinted ? palette.mintTile : palette.card
        if let key {
            let toggle = AuraGramSwitch(frame: .zero)
            toggle.isUserInteractionEnabled = false
            toggle.isAccessibilityElement = false
            toggle.onTintColor = palette.activeTileText.withAlphaComponent(0.76)
            toggle.offTrackColor = palette.cardElevated
            button.addSubview(toggle)
            NSLayoutConstraint.activate([
                toggle.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -12),
                toggle.centerYAnchor.constraint(equalTo: image.centerYAnchor)
            ])
            button.accessibilityIdentifier = "aura.quick." + key
            let sync: (Bool) -> Void = { [weak button, weak toggle, weak label, weak image] animated in
                let on = AuraGramAppearance.modBool(key)
                toggle?.setOn(on, animated: animated)
                button?.accessibilityValue = on ? "Включено" : "Выключено"
                button?.backgroundColor = on ? palette.activeTile : palette.card
                label?.textColor = on ? palette.activeTileText : palette.primaryText
                image?.tintColor = on ? palette.activeTileText : palette.accent
            }
            sync(false)
            self.quickUpdates.append(sync)
            button.addAction(UIAction { _ in
                AuraGramAppearance.setModBool(key, !AuraGramAppearance.modBool(key))
            }, for: .touchUpInside)
        } else {
            if !small {
                let arrow = UIImageView(image: AuraGramUI.iconImage("chevron.right", pointSize: 12))
                arrow.tintColor = palette.secondaryText
                arrow.translatesAutoresizingMaskIntoConstraints = false
                button.addSubview(arrow)
                NSLayoutConstraint.activate([
                    arrow.centerYAnchor.constraint(equalTo: image.centerYAnchor),
                    arrow.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -margin)
                ])
            }
            button.addAction(UIAction { _ in action?() }, for: .touchUpInside)
        }
        button.addAction(UIAction { [weak button] _ in button?.alpha = 0.68 }, for: [.touchDown, .touchDragEnter])
        button.addAction(UIAction { [weak button] _ in button?.alpha = 1 }, for: [.touchUpInside, .touchCancel, .touchUpOutside, .touchDragExit])
        return button
    }

    private func makeAppearanceCard(palette: AuraGramThemePalette) -> UIView {
        let card = AuraGramUI.makeCard(palette: palette, radius: 25)
        let gear = AuraGramUI.circleButton(systemName: "gearshape.fill", palette: palette, accessibilityLabel: "Оформление")
        gear.addAction(UIAction { [weak self] _ in self?.env.onOpenSection(.appearance) }, for: .touchUpInside)
        let title = UIButton(type: .system)
        title.setTitle("Интерфейс", for: .normal)
        title.contentHorizontalAlignment = .left
        title.titleLabel?.font = AuraGramUI.font(20,weight:.heavy)
        title.titleLabel?.adjustsFontSizeToFitWidth = true
        title.setTitleColor(palette.primaryText, for:.normal)
        title.addAction(UIAction { [weak self] _ in self?.env.onOpenSection(.appearance) },for:.touchUpInside)
        let dots = UIStackView()
        dots.spacing = 4
        for color in ["#B2E6B2","#D9C1EA","#B5DAF4","#E5D19B"] {
            let dot = UIView()
            dot.layer.cornerRadius = 4
            dot.backgroundColor = AuraGramAppearance.color(fromHex:color)
            dot.widthAnchor.constraint(equalToConstant:8).isActive = true
            dot.heightAnchor.constraint(equalToConstant:8).isActive = true
            dots.addArrangedSubview(dot)
        }
        let preview = UIStackView(arrangedSubviews:[AuraGramUI.label("Aa",size:21,weight:.bold,color:palette.primaryText),dots])
        preview.axis = .vertical
        preview.alignment = .center
        preview.spacing = 3
        let header = UIStackView(arrangedSubviews:[title,preview,gear])
        header.alignment = .center
        header.spacing = 13
        let styles: [AuraGramAppearanceStyle] = [.material3,.liquidGlass,.nothing]
        let selector = UIStackView()
        selector.distribution = .fillEqually
        selector.layer.borderWidth = 0.9
        selector.layer.borderColor = palette.secondaryText.withAlphaComponent(0.7).cgColor
        selector.layer.cornerRadius = 22
        selector.clipsToBounds = true
        for style in styles {
            let selected = style == AuraGramAppearance.style
            let button = UIButton(type:.system)
            button.setTitle((selected ? "✓ " : "") + style.title,for:.normal)
            button.titleLabel?.font = AuraGramUI.font(13,weight:.bold)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.titleLabel?.minimumScaleFactor = 0.65
            button.setTitleColor(palette.primaryText,for:.normal)
            button.backgroundColor = selected ? palette.accent.withAlphaComponent(0.31) : .clear
            if selected { button.accessibilityTraits.insert(.selected) }
            button.layer.borderWidth = 0.35
            button.layer.borderColor = palette.secondaryText.withAlphaComponent(0.6).cgColor
            button.addAction(UIAction { [weak self] _ in
                if style == .liquidGlass { AuraGramAppearance.floatingDockEnabled = true }
                AuraGramAppearance.style = style
                self?.env.onThemeChanged()
            },for:.touchUpInside)
            selector.addArrangedSubview(button)
        }
        selector.heightAnchor.constraint(equalToConstant:44).isActive = true
        let content = UIStackView(arrangedSubviews:[header,selector])
        content.axis = .vertical
        content.spacing = 13
        content.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo:card.topAnchor,constant:15),
            content.bottomAnchor.constraint(equalTo:card.bottomAnchor,constant:-15),
            content.leadingAnchor.constraint(equalTo:card.leadingAnchor,constant:17),
            content.trailingAnchor.constraint(equalTo:card.trailingAnchor,constant:-17)
        ])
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
            AuraGramSearchEntry(icon: "person.crop.circle.fill", title: "Мой Aura ID", subtitle: "Статус, достижения, витрина и новости", keywords: "уровень профиль", action: { [weak self] in self?.env.onCommunity(false) }),
            AuraGramSearchEntry(icon: "arrow.down.circle.fill", title: "Обновления AuraStore", subtitle: "Проверить версию AuraGram", keywords: "версия обновить", action: { [weak self] in self?.env.onUpdates() }),
            AuraGramSearchEntry(icon: "paintpalette.fill", title: "Интерфейс", subtitle: "Дизайн-система, акцент и свечение", keywords: "оформление дизайн материал liquid glass nothing акцент форма", action: { [weak self] in self?.env.onOpenSection(.appearance) }),
            AuraGramSearchEntry(icon: "textformat.size", title: "Шрифты клиента", subtitle: AuraGramAppearance.fontChoice.title, keywords: "шрифт моноширинный nothing manrope rounded serif minecraft", action: { [weak self] in self?.env.onOpenSection(.fonts) }),
            AuraGramSearchEntry(icon: "dock.rectangle", title: "Таббар и вид", subtitle: "Плавающий таббар, подписи, компактность", keywords: "таббар панель нижняя подпись dock анимация", action: { [weak self] in self?.env.onOpenSection(.tabBar) }),
            AuraGramSearchEntry(icon: "lock.shield.fill", title: "Приватность (Режим призрака)", subtitle: "Скрыть онлайн, прочтение, печатает, антиудаление", keywords: "стример стримера трансляция экран приватность призрак онлайн чтение печатает истории антиудаление звонки", action: { [weak self] in self?.env.onOpenSection(.privacy) }),
            AuraGramSearchEntry(icon: "bubble.left.and.bubble.right.fill", title: "Чаты и папки", subtitle: "Карточки чатов, капсулы, порядок вкладок, секунды", keywords: "свечение непрочитанных чаты папки карточки секунды каналы истории", action: { [weak self] in self?.env.onOpenSection(.chats) }),
            AuraGramSearchEntry(icon: "photo.on.rectangle.angled", title: "Медиа и анимации", subtitle: "HD фото, автозапуск GIF, спойлеры, кэш", keywords: "медиа кэш фото видео gif стикеры", action: { [weak self] in self?.env.onOpenSection(.media) }),
            AuraGramSearchEntry(icon: "icloud.fill", title: "Синхронизация", subtitle: "Вход и публикация оформления", keywords: "облако подарки nft нфт профиль бот сервер", action: { [weak self] in self?.env.onOpenCloudGifts(false) }),
            AuraGramSearchEntry(icon: "network", title: "Telegram без VPN", subtitle: "Подобрать публичный прокси", keywords: "proxy прокси vpn впн подключение", action: { [weak self] in self?.env.onFindProxy() }),
            AuraGramSearchEntry(icon: "message.fill", title: "Добавить чат MAX", subtitle: "Чаты → Новое сообщение → Чаты MAX", keywords: "макс мах max общение переписка", action: { [weak self] in self?.env.onOpenMAX() }),
            AuraGramSearchEntry(icon: "server.rack", title: "Мои прокси", subtitle: "MTProto и SOCKS5", keywords: "proxy прокси vpn впн подключение", action: { [weak self] in self?.env.onOpenProxy() }),
            AuraGramSearchEntry(icon: "sparkles", title: "Визуал", subtitle: "NFT, Premium, звёзды и имена", keywords: "визуал telegram тг nft нфт прем премиум premium звезды звёзды stars подарки обозначать ауру тратить настоящие звезды покупки примерки", action: { [weak self] in self?.env.onOpenSection(.visual) }),
            AuraGramSearchEntry(icon: "rosette", title: "Оформление профиля", subtitle: "Значки, градиент и цвет ника", keywords: "аккаунт бейджи значки градиент ника цвет промокод рамка аватара частицы подпись титул баннер gif", action: { [weak self] in self?.env.onOpenSection(.badges) }),
            AuraGramSearchEntry(icon: "slider.horizontal.3", title: "Дополнительно и о моде", subtitle: "Экспорт настроек, сброс, первый вход, создатели", keywords: "дополнительно сброс импорт темы json экспорт версия создатели лицензия вход", action: { [weak self] in self?.env.onOpenSection(.advanced) })
        ]
        if self.env.canCreate {
            catalog.append(AuraGramSearchEntry(icon: "crown.fill", title: "Панель создателя", subtitle: "Aura ID, рекомендации, коллекции и новости", keywords: "админ admin выдача", action: { [weak self] in self?.env.onCommunity(true) }))
            catalog.append(AuraGramSearchEntry(icon: "gift.fill", title: "Выдать подарок", subtitle: "По ссылке Telegram · История и отзыв", keywords: "выдача подарки nft нфт админ отзыв", action: { [weak self] in self?.env.onOpenCloudGifts(true) }))
            catalog.append(AuraGramSearchEntry(icon: "crown.fill", title: "Промокоды и примерка", subtitle: "Создать код или примерить украшение", keywords: "админ admin бейджи промокоды nft рамка", action: { [weak self] in self?.env.onOpenSection(.admin) }))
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
    private weak var messagePreview: AuraArrivalPreview?
    private var env: AuraGramSettingsEnvironment
    private var selectedBadgeTab: Int = 0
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
            return ("Интерфейс", "Акцент, таббар, шрифт, движение")
        case .visual:
            return ("Визуал", "Premium, звёзды, подарки и имена")
        case .badges:
            return ("Оформление профиля", "Значки, градиент и цвет ника")
        case .privacy:
            return ("Приватность", "Доступ, демонстрация экрана и переписка")
        case .chats:
            return ("Чаты", "Карточки чатов, папки и поведение")
        case .media:
            return ("Медиа и анимации", "Качество, автоплей и кэш мода")
        case .tabBar:
            return ("Вид и таббар", "Плавающий таббар, подписи, анимация")
        case .fonts:
            return ("Шрифт клиента", "Шрифт меняется во всём AuraGram")
        case .admin:
            return ("Инструменты", "Промокоды и примерка оформления")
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
        backBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.env.onPop()
        }, for: .touchUpInside)
        let titleLabel = AuraGramUI.label(meta.title, size: 28, weight: .bold, color: palette.primaryText, lines: 1)
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.64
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
        case .visual:
            self.buildVisualPage(palette: palette)
        case .badges:
            self.buildBadgesPage(palette: palette)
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
    private func choose(_ key: String, _ title: String, _ choices: [String], palette: AuraGramThemePalette) {
        self.addSectionHeader(title,palette:palette)
        if key == "enter" {
            let view = AuraArrivalPreview(palette: palette)
            self.stack.addArrangedSubview(view)
            self.messagePreview = view
        }
        let preview = ["enter", "bubbles", "wall"].contains(key) ? self.messagePreview : nil
        let selector = AuraChoices(key: key, choices: choices, palette: palette)
        selector.select = { [weak self, weak preview] index in
            if index == 3 && (key == "inSound" || key == "outSound") {
                self?.env.onSound(key)
                return false
            }
            if AuraOptions.choice(key) != index { AuraOptions.set(key, index) }
            preview?.updateColors(animated: AuraOptions.motion)
            if key == "enter" { preview?.play() }
            if ["wall", "bubbles"].contains(key) { self?.env.onThemeChanged() }
            if key == "bubbles" { DispatchQueue.main.async { [weak self] in self?.rebuild() } }
            return true
        }
        self.stack.addArrangedSubview(selector)
    }

    private func emblem(_ badge: AuraGramBadgeInfo) {
        self.env.onPresent(AuraEmblemSheet(badge.title,badge.details,badge.iconName,AuraGramAppearance.color(fromHex:badge.colorHex) ?? .systemBlue))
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
            )
        ], palette: palette))

        if AuraGramAppearance.style == .liquidGlass {
            self.choose("glassTone","Стекло",["Обычно","Прозрачнее","Темнее"],palette:palette)
        }
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            self.modToggleRow(key: "emojiGlow", icon: "sparkles", title: "Мягкое свечение эмодзи", subtitle: "В сообщениях и реакциях", info: "Цвет подсветки реакции подбирается по эмодзи. Изменения видны при повторном открытии чата.", palette: palette)
        ], palette: palette))
    }

    private func profileControls(_ palette: AuraGramThemePalette) {
        self.choose("profile", "Отображение профиля", ["Обычный","Слева","Справа"],palette:palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows:[
            AuraGramRowView(icon:"photo.on.rectangle",title:"Баннер из галереи или файлов",subtitle:"Фото, видео или GIF",palette:palette,onTap:{ [weak self] in self?.env.onBanner() }),
            self.modToggleRow(key:"avatarPulse",icon:"hand.tap",title:"Отклик аватара",subtitle:"Пружина при касании",info:"Мягко уменьшает аватар во время касания.",palette:palette)
        ],palette:palette))
        let shapeTitle: String
        switch AuraGramAppearance.avatarShape {
        case "roundedSquare": shapeTitle = "Скруглённый квадрат"
        case "flower": shapeTitle = "Волна"
        case "star": shapeTitle = "Звезда"
        case "hexagon": shapeTitle = "Шестиугольник"
        case "octagon": shapeTitle = "Восьмиугольник"
        default: shapeTitle = "Круг"
        }
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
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
                            (title: "Волна", isPrimary: AuraGramAppearance.avatarShape == "flower", isDestructive: false, handler: { AuraGramAppearance.avatarShape = "flower" }),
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
            if style == .liquidGlass { AuraGramAppearance.floatingDockEnabled = true }
            AuraGramAppearance.style = style
            self?.env.onThemeChanged()
        }, for: .touchUpInside)
        return tile
    }

    // MARK: - Оформление и градиент ника
    private func buildBadgesPage(palette: AuraGramThemePalette) {

        let pillsRow = UIStackView()
        pillsRow.axis = .horizontal
        pillsRow.spacing = 8
        pillsRow.translatesAutoresizingMaskIntoConstraints = false

        let tabTitles = ["Оформление профиля", "Каталог"]
        for (idx, title) in tabTitles.enumerated() {
            let active = self.selectedBadgeTab == idx
            var config = UIButton.Configuration.plain()
            config.baseForegroundColor = active ? palette.primaryText : palette.secondaryText
            config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10)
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
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.titleLabel?.minimumScaleFactor = 0.78
            pillsRow.addArrangedSubview(btn)
        }
        pillsRow.distribution = .fillProportionally
        self.stack.addArrangedSubview(pillsRow)

        if self.selectedBadgeTab == 0 {
            self.buildDecorPage(palette: palette)
            self.stack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(icon: "gift.fill", title: "Подарочный код", subtitle: "Активировать промокод", palette: palette, onTap: { [weak self] in self?.presentPromoRedeemModal(palette: palette) }),
                AuraGramRowView(icon: "person.badge.shield.checkmark.fill", title: "Аккаунт", subtitle: self.env.linked ? "Подтверждён · Синхронизация" : "Подтвердить аккаунт", palette: palette, onTap: { [weak self] in self?.env.onOpenCloudGifts(false) })
            ], palette: palette))
        } else {
            let badgeRows = AuraGramCosmetics.badges.map { badge in
                AuraGramRowView(
                    icon: badge.iconName,
                    title: badge.title,
                    subtitle: badge.subtitle,
                    infoText: badge.details,
                    palette: palette,
                    onTap: { [weak self] in
                        guard let self else { return }
                        self.emblem(badge)
                    },
                    onInfoTap: { [weak self] in
                        guard let self else { return }
                        self.emblem(badge)
                    }
                )
            }
            self.stack.addArrangedSubview(makeGroupedCard(rows: badgeRows, palette: palette))
        }
    }

    private func buildDecorPage(palette: AuraGramThemePalette) {
        let profile = AuraGramCosmetics.profile(for: self.env.username)
        let nickColor: UIColor
        if let gradient = AuraGramCosmetics.gradients.first(where: { $0.id == profile.activeGradientId }) {
            nickColor = AuraGramAppearance.color(fromHex: gradient.startHex) ?? palette.primaryText
        } else {
            nickColor = self.nickTint(profile, palette: palette)
        }
            let name = AuraOptions.displayValues(self.env.cloudId, "aliases").first ?? self.env.username ?? self.env.userDisplayName
            let nick = AuraGramUI.label(name,size:22,weight:.heavy,color:nickColor,lines:1,align:.center)
            nick.adjustsFontSizeToFitWidth = true
            let preview = AuraGramUI.makeCard(palette:palette,radius:25)
            nick.minimumScaleFactor = 0.75
            nick.lineBreakMode = .byTruncatingTail
            let earned = UserDefaults.standard.stringArray(forKey:"auragram.earned.\(self.env.cloudId)") ?? []
            let badges = AuraProfileBadges()
            let equipped = AuraOptions.equipped(self.env.cloudId, selected: profile.activeBadgeId, issued: earned + Array(profile.unlockedBadges))
            let width = badges.configure(selected: nil, issued: equipped, premium: AuraOptions.visualPremium(self.env.cloudId), available: 112)
            let row = UIStackView(arrangedSubviews: [nick, badges])
            row.spacing = 4
            row.alignment = .center
            preview.addSubview(row)
            row.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                row.centerXAnchor.constraint(equalTo: preview.centerXAnchor),
                row.centerYAnchor.constraint(equalTo: preview.centerYAnchor),
                row.leadingAnchor.constraint(greaterThanOrEqualTo: preview.leadingAnchor, constant: 14),
                badges.widthAnchor.constraint(equalToConstant: width),
                badges.heightAnchor.constraint(equalToConstant: 38),
                preview.heightAnchor.constraint(equalToConstant: 92)
            ])
            self.stack.addArrangedSubview(preview)
            self.profileControls(palette)
        self.buildPersonalEffects(profile, palette: palette)
        if profile.particlesEffect == "snow" {
            self.choose("snowSpeed","Скорость снега",["Обычно","Медленно","Быстро"],palette:palette)
            self.choose("snowDensity","Густота снега",["Обычно","Редко","Густо"],palette:palette)
        }

            let unlockedBadges = AuraGramCosmetics.badges.filter { profile.unlockedBadges.contains($0.id) || earned.contains($0.id) }
            if unlockedBadges.isEmpty {
                self.stack.addArrangedSubview(makeGroupedCard(rows: [
                    AuraGramRowView(
                        icon: "sparkles",
                        title: "У тебя пока нет значков",
                        subtitle: "Введи подарочный код",
                        palette: palette,
                        onTap: { [weak self] in
                            self?.presentPromoRedeemModal(palette: palette)
                        }
                    )
                ], palette: palette))
            } else {
                let rows = unlockedBadges.map { b in
                    AuraGramRowView(
                        icon: b.iconName,
                        title: b.title,
                        subtitle: equipped.contains(b.id) ? "Активен в профиле" : "Нажми, чтобы надеть",
                        rightText: equipped.contains(b.id) ? "Надет" : nil,
                        infoText: b.details,
                        palette: palette,
                        onTap: { [weak self] in
                            guard let self else { return }
                            var next = equipped.filter { $0 != b.id }
                            if next.count == equipped.count { next.append(b.id) }
                            UserDefaults.standard.set(next, forKey: "auragram.equipped.\(self.env.cloudId)")
                            AuraGramCosmetics.updateProfile(for: self.env.username) { $0.activeBadgeId = next.first }
                            self.rebuild()
                        }, onInfoTap:{ [weak self] in self?.emblem(b) }
                    )
                }
                self.addSectionHeader("Открытые значки", palette: palette)
                self.stack.addArrangedSubview(makeGroupedCard(rows: rows, palette: palette))
            }


        self.addSectionHeader("Цвет и рамка", palette: palette)
        let activeFrame = AuraGramCosmetics.frames.first(where: { $0.id == profile.activeFrameId && earned.contains("frame." + $0.id) })?.title ?? "Без рамки"
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "circle.dashed",
                title: "Рамка аватара",
                rightText: activeFrame,
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    let available = AuraGramCosmetics.frames.filter { $0.id == "none" || earned.contains("frame." + $0.id) }
                    var actions = available.map { frame in
                        (title: frame.title, isPrimary: profile.activeFrameId == frame.id, isDestructive: false, handler: {
                            AuraGramCosmetics.updateProfile(for: self.env.username) { p in
                                p.activeFrameId = frame.id == "none" ? nil : frame.id
                                UserDefaults.standard.set(p.activeFrameId, forKey: "auragram.frame.\(self.env.cloudId)")
                            }
                        })
                    }
                    actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                    self.env.onPresent(AuraGramModalAlertController(title: "Рамка аватара", message: "Новые рамки открываются подарочным кодом", actions: actions))
                }
            ),
            self.nickPicker(palette)
        ], palette: palette))
    }

    private func nickTint(_ profile: AuraGramUserCosmeticsProfile, palette: AuraGramThemePalette) -> UIColor {
        if profile.solidNick == "sky" { return UIColor(red: 0.63, green: 0.83, blue: 1.0, alpha: 1) }
        return profile.solidNick == "white" ? .white : palette.primaryText
    }

    private func nickPicker(_ palette: AuraGramThemePalette) -> UIView {
        let profile = AuraGramCosmetics.profile(for: self.env.username)
        let colors: [(String?, String)] = [(nil,"Стандартный"), ("sky","Нежно-голубой"), ("white","Белый")]
        let earned = UserDefaults.standard.stringArray(forKey: "auragram.earned.\(self.env.cloudId)") ?? []
        let gradients = AuraGramCosmetics.gradients.filter { $0.id != "solid" && (profile.unlockedGradients.contains($0.id) || earned.contains("gradient." + $0.id)) }
        let selected = profile.activeGradientId ?? profile.solidNick
        let choices = colors + gradients.map { (Optional($0.id), $0.title) }
        let title = choices.first(where: { $0.0 == selected })?.1 ?? "Стандартный"
        return AuraGramRowView(icon: "paintpalette.fill", title: "Цвет ника", rightText: title,
            rightColorPreview: self.nickTint(profile, palette: palette), palette: palette, onTap: { [weak self] in
                guard let self else { return }
                var actions = choices.map { choice in
                    (title: choice.1, isPrimary: choice.0 == selected, isDestructive: false, handler: {
                        let solid = colors.contains(where: { $0.0 == choice.0 })
                        AuraGramCosmetics.updateProfile(for: self.env.username) {
                            $0.activeGradientId = solid ? nil : choice.0
                            $0.solidNick = solid ? choice.0 : nil
                        }
                    })
                }
                actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                self.env.onPresent(AuraGramModalAlertController(title: "Цвет ника", message: "Градиенты открываются подарочным кодом.", actions: actions))
            })
    }

    private func buildStarControls(_ profile: AuraGramUserCosmeticsProfile, palette: AuraGramThemePalette) {
        let account = self.env.cloudId
        let real = AuraStarMode.real(account)
        let mark = AuraOptions.markVisuals
        weak var premiumRow: AuraGramRowView?
        let premium = AuraGramRowView(
                icon: "star.fill",
                title: AuraOptions.markVisuals ? "Aura Premium" : "Telegram Premium",
                subtitle: AuraOptions.visualPremium(account) ? "Подключено" : "Звезда рядом с именем",
                switchInitial: AuraOptions.visualPremium(account),
                palette: palette,
                onToggle: { [weak self] on in
                    guard let self else { return }
                    guard self.env.cloudId == account else { return }
                    AuraOptions.setVisualPremium(account, on)
                    premiumRow?.updateLabels(subtitle: on ? "Подключено" : "Звезда рядом с именем")
                    AuraGramCosmetics.updateProfile(for: self.env.username) {
                        $0.fakePremium = on
                        $0.premiumOverride = on
                    }
                }
            )
        premiumRow = premium
        premium.accessibilityIdentifier = "aura.visual.premium"
        let marker = AuraGramRowView(
            icon: "sparkles", title: "Обозначать Ауру",
            subtitle: mark ? "Пометка на Premium, звёздах и подарках" : "Оформление Telegram",
            switchInitial: mark, palette: palette, onToggle: { [weak self] value in
                guard let self else { return }
                AuraGramAppearance.setModBool("hideAuraPrefix", !value)
                self.rebuild()
            })
        let payment = AuraGramRowView(
            icon: "star.circle.fill", title: "Тратить настоящие звёзды",
            subtitle: real ? "Оплата с баланса Telegram" : "Без списания звёзд Telegram",
            infoText: "Оплата звёздами", switchInitial: real, palette: palette,
            onToggle: { [weak self] enabled in
                guard let self else { return }
                if !enabled {
                    AuraStarMode.setReal(account, false)
                    self.rebuild()
                    return
                }
                // Restore the off state until an explicit, account-bound confirmation.
                self.rebuild()
                guard account > 0 else { return }
                self.env.onPresent(AuraGramModalAlertController(
                    title: "Разрешить оплату звёздами?",
                    message: "Подтверждённые покупки у ботов, в каналах и в магазине подарков будут списывать настоящие звёзды Telegram с этого аккаунта. Само включение бесплатно.",
                    actions: [
                        (title: "Разрешить оплату", isPrimary: true, isDestructive: false, handler: { [weak self] in
                            guard let self, self.env.cloudId == account else { return }
                            AuraStarMode.setReal(account, true)
                            self.rebuild()
                        }),
                        (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
                    ]))
            }, onInfoTap: { [weak self] in
                guard let self else { return }
                showInfoSheet(title: "Покупки за звёзды", message: "В режиме примерки заказы, подарки, платные реакции и сообщения не отправляются. Доступ к материалам и подпискам не меняется. Действующие подписки могут продлеваться автоматически. Настройка действует для этого аккаунта на этом устройстве.", env: self.env)
            })
        marker.accessibilityIdentifier = "aura.visual.mark"
        payment.accessibilityIdentifier = "aura.visual.pay"
        if let old = AuraGramCosmetics.profile(for: self.env.username).fakeStarsDisplay {
            AuraStarMode.setBalance(account, amount: Int64(old), onlyIfNew: true)
        }
        if !real {
            let edit: () -> Void = { [weak self] in
                guard let self, account > 0, self.env.cloudId == account else { return }
                let editor = AuraBalanceEditor(amount: AuraStarMode.balance(account), palette: palette)
                var actions: [(title: String, isPrimary: Bool, isDestructive: Bool, handler: (() -> Void)?)] = []
                if mark {
                    actions.append(("Оформить карту · Крафт", false, false, { [weak self] in
                        guard let self, self.env.cloudId == account else { return }
                        AuraCardStudio.open(account: account, host: self.window?.rootViewController) { [weak self] in self?.rebuild() }
                    }))
                }
                self.env.onPresent(AuraGramModalAlertController(title: mark ? "Баланс Ауры" : "Изменить сумму",
                    message: "Сумма для примерки подарков. Баланс Telegram не изменится.",
                    bodyView: editor, actions: actions + [
                        ("Сохранить", true, false, { [weak self] in
                            guard let self, self.env.cloudId == account, !AuraStarMode.real(account) else { return }
                            guard let value = editor.value else {
                                showInfoSheet(title: "Проверь сумму", message: "Введи целое число от 0 до 999 999 999.", env: self.env)
                                return
                            }
                            AuraStarMode.setBalance(account, amount: value)
                            guard AuraStarMode.balance(account) == value else {
                                showInfoSheet(title: "Не удалось сохранить", message: "Баланс остался прежним.", env: self.env)
                                return
                            }
                            self.rebuild()
                        }),
                        ("Отмена", false, false, nil)
                    ]))
            }
            if mark {
                let balance = AuraBalanceCard(account: account, amount: AuraStarMode.balance(account), marked: true, palette: palette)
                balance.accessibilityIdentifier = "aura.visual.balance"
                balance.addAction(UIAction { _ in edit() }, for: .touchUpInside)
                self.stack.addArrangedSubview(balance)
            } else {
                let amount = NumberFormatter.localizedString(from: NSNumber(value: AuraStarMode.balance(account)), number: .decimal)
                let stars = AuraGramRowView(icon: "star.fill", title: "Мои звёзды", subtitle: amount + " ★", palette: palette, onTap: { [weak self] in self?.env.onTelegramStars() })
                let pencil = AuraGramRowView(icon: "pencil", title: "Изменить сумму", subtitle: "Для примерки", palette: palette, onTap: edit)
                self.stack.addArrangedSubview(makeGroupedCard(rows: [stars, pencil], palette: palette))
            }
        } else if !mark {
            self.stack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(icon: "star.fill", title: "Мои звёзды", subtitle: "Баланс Telegram", palette: palette, onTap: { [weak self] in self?.env.onTelegramStars() })
            ], palette: palette))
        }
        self.stack.addArrangedSubview(makeGroupedCard(rows: [premium, marker, payment], palette: palette))
        let previews = AuraStarMode.previews(account)
        if let latest = previews.first {
            let recent = AuraGramRowView(icon: "clock.arrow.circlepath", title: "Мои примерки", subtitle: "\(latest.title) · \(latest.amount) ★", palette: palette, onTap: { [weak self] in
                guard let self else { return }
                let list = previews.map { "\($0.title)  ·  \($0.amount) ★" }.joined(separator: "\n")
                let body = UITextView()
                body.isEditable = false
                body.isSelectable = false
                body.textColor = palette.primaryText
                body.backgroundColor = .clear
                body.font = AuraGramUI.font(15,weight:.medium)
                body.text = list
                body.heightAnchor.constraint(equalToConstant: min(185, CGFloat(previews.count) * 24 + 24)).isActive = true
                self.env.onPresent(AuraGramModalAlertController(title: "Мои примерки", message: "Без списаний и отправки заказов", bodyView: body, actions: [
                    (title: "Готово", isPrimary: true, isDestructive: false, handler: nil),
                    (title: "Очистить список", isPrimary: false, isDestructive: true, handler: { [weak self] in
                        AuraStarMode.clear(account)
                        self?.rebuild()
                    })
                ]))
            })
            self.stack.addArrangedSubview(makeGroupedCard(rows: [recent], palette: palette))
        }
    }

    private func editDisplay(_ field: String, title: String, value: String, invalid: Bool = false) {
        let id = self.env.cloudId
        let phone = field == "phone"
        let hint = phone ? "Введи номер с кодом страны." : "До 8 имён через пробел или запятую."
        let dialog = AuraDialog(title: title, message: (invalid ? "Проверь формат. " : "") + hint + " Меняется только вид твоего профиля на этом устройстве.")
        dialog.addTextField { input in
            input.text = value
            input.placeholder = phone ? "+7…" : "@name, @name2"
            input.keyboardType = phone ? .phonePad : .asciiCapable
            input.autocapitalizationType = .none
            input.autocorrectionType = .no
        }
        dialog.addAction(AuraDialogAction(title: "Сохранить", style: .default) { [weak self, weak dialog] _ in
            guard let self, self.env.cloudId == id, let text = dialog?.textFields?.first?.text else { return }
            if !AuraOptions.saveDisplay(id, field, text) {
                self.editDisplay(field, title: title, value: text, invalid: true)
            }
        })
        if !value.isEmpty {
            dialog.addAction(AuraDialogAction(title: "Сбросить", style: .destructive) { _ in
                AuraOptions.saveDisplay(id, field, "")
            })
        }
        dialog.addAction(AuraDialogAction(title: "Отмена", style: .cancel))
        self.env.onPresent(dialog)
    }

    private func buildVisualPage(palette: AuraGramThemePalette) {
        let profile = AuraGramCosmetics.profile(for: self.env.username)
        self.buildStarControls(profile, palette: palette)
        let fields = [("phone","phone.fill","Номер телефона"), ("aliases","at","Имена пользователя"), ("collectibles","diamond.fill","Коллекционные имена")]
        let edits = fields.map { key, icon, title -> AuraGramRowView in
            let values = AuraOptions.displayValues(self.env.cloudId, key)
            let summary = key == "phone" && AuraOptions.hideNumber ? "••••••" : (values.first ?? "") + (values.count > 1 ? " +\(values.count - 1)" : "")
            return AuraGramRowView(icon: icon, title: title, rightText: values.isEmpty ? nil : summary, palette: palette, onTap: { [weak self] in
                self?.editDisplay(key, title: title, value: values.joined(separator: ", "))
            })
        }
        self.addSectionHeader("Данные профиля", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: edits, palette: palette))
        self.addSectionHeader("NFT и подарки", palette: palette)
        let gifts: [UIView] = [
            AuraGramRowView(icon: "gift.fill", title: "Подарки и синхронизация", subtitle: "Опубликовать или скрыть оформление", palette: palette, onTap: { [weak self] in
                self?.env.onOpenCloudGifts(false)
            })
        ]
        self.stack.addArrangedSubview(makeGroupedCard(rows: gifts, palette: palette))

        let account = self.env.cloudId
        let owned = AuraStarMode.purchases(account)
        if !owned.isEmpty {
            self.addSectionHeader("Визуальные покупки", palette: palette)
            let rows: [UIView] = owned.map { item in
                AuraGramRowView(icon: "gift.fill", title: item.title, rightText: "\(item.amount) ★", palette: palette, onTap: { [weak self] in
                    guard let self, self.env.cloudId == account else { return }
                    self.env.onPresent(AuraGramModalAlertController(title: item.title,
                        message: "Скрытый подарок можно вернуть. При удалении звёзды не возвращаются.", actions: [
                            (title: item.hidden == true ? "Показать в профиле" : "Скрыть из профиля", isPrimary: true, isDestructive: false, handler: { [weak self] in
                                AuraStarMode.setVisible(account, token: item.token, visible: item.hidden == true)
                                self?.rebuild()
                            }),
                            (title: "Удалить", isPrimary: false, isDestructive: true, handler: { [weak self] in
                                AuraStarMode.remove(account, token: item.token)
                                self?.rebuild()
                            }),
                            (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
                        ]))
                })
            }
            self.stack.addArrangedSubview(makeGroupedCard(rows: rows, palette: palette))
        }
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
        field.placeholder = "AURA-… или AG-…"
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
                    let code = (field.text ?? "").trimmingCharacters(in:.whitespacesAndNewlines).uppercased()
                    if code.hasPrefix("AURA-") && !(code.hasPrefix("AURA-VIP-") && self.env.canCreate) {
                        self.env.onRedeem(code) { [weak self] error in
                            guard let self else { return }
                            if error == nil { self.selectedBadgeTab = 0; self.rebuild() }
                            showInfoSheet(title:error == nil ? "Награда получена" : "Промокод",message:error ?? "Открой «Оформление профиля».",env:self.env)
                        }
                        return
                    }
                    guard self.env.canCreate else {
                        showInfoSheet(title: "Промокод", message: "Введи полный подарочный код, начиная с AURA-.", env: self.env)
                        return
                    }
                    switch AuraGramCosmetics.redeemPromoCode(code) {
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
        self.addSectionHeader("Защита экрана",palette:palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows:[
            self.modToggleRow(key:"hidePhone",icon:"phone.down",title:"Скрывать номер при показе экрана",subtitle:"Защита номера в профиле",info:"При демонстрации скрывает номер.",palette:palette),
            self.modToggleRow(key:"switcher",icon:"rectangle.stack.fill",title:"Защита в многозадачности",subtitle:"Закрывать приложение при сворачивании",info:"Скрывает содержимое в переключателе приложений.",palette:palette)
        ],palette:palette))
        self.choose("chatLockTime","Повторная блокировка при выходе из чата",["Сразу","30 с","2 мин"],palette:palette)
        self.addSectionHeader("Дополнительные настройки", palette: palette)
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
        let custom = AuraGramAppearance.customChats
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(icon: "paintbrush.fill", title: "Оформление чатов AuraGram",
                subtitle: custom ? "Карточки, обои и анимации" : "Сейчас используется обычный вид Telegram",
                showChevron: false, switchInitial: custom, palette: palette,
                onToggle: { [weak self] enabled in
                    AuraGramAppearance.customChats = enabled
                    self?.env.onThemeChanged()
                    NotificationCenter.default.post(name: AuraOptions.wallChanged, object: nil)
                })
        ], palette: palette))
        if custom {
            self.choose("enter","Новые сообщения",["Telegram","Плавно","Пружина","Вверх"],palette:palette)
            self.choose("bubbles","Исходящие сообщения",["Акцент","Градиент","Ночь","Океан"],palette:palette)
            if AuraOptions.choice("bubbles") == 1 {
                let rows = ["Начало градиента", "Конец градиента"].enumerated().map { index, title in
                    let color = String(format: "#%06X", AuraOptions.bubbleColors[index])
                    return AuraGramRowView(icon: "paintpalette.fill", title: title, rightText: color, palette: palette, onTap: { [weak self] in
                        guard let self else { return }
                        showColorPicker(title: title, initialHex: color, env: self.env) { [weak self] hex in
                            guard let rgb = UInt32(hex.replacingOccurrences(of: "#", with: ""), radix: 16) else { return }
                            AuraOptions.setGradient(index, rgb)
                            self?.env.onThemeChanged()
                            self?.rebuild()
                        }
                    })
                }
                self.stack.addArrangedSubview(makeGroupedCard(rows: rows, palette: palette))
            }
            self.choose("wall","Обои чата",["Тёмные","Север","Закат","Дымка"],palette:palette)
            self.addSectionHeader("Оформление списка чатов", palette: palette)
            let editor = AuraGramRowView(icon: "slider.horizontal.3", title: "Вид карточек",
                subtitle: "Углы, прозрачность, время и свечение", palette: palette, onTap: { [weak self] in
                    guard let self else { return }
                    self.env.onPresent(AuraDialog(title: "Вид карточек",
                        bodyView: AuraChatStyleEditor(palette: palette),
                        actions: [("Готово", true, false, nil)]))
                })
            editor.accessibilityIdentifier = "aura.chat.cards"
            self.stack.addArrangedSubview(makeGroupedCard(rows: [editor], palette: palette))
            self.stack.addArrangedSubview(makeGroupedCard(rows: [
                AuraGramRowView(
                    icon: "rectangle.grid.1x2.fill",
                    title: "Группировать чаты",
                    subtitle: "Закреплённые и остальные чаты в отдельных блоках",
                    infoText: "Объединяет чаты в блоки с тонкими разделителями.",
                    switchInitial: AuraGramAppearance.chatCardsEnabled,
                    palette: palette,
                    onToggle: { val in AuraGramAppearance.chatCardsEnabled = val },
                    onInfoTap: { [weak self] in
                        guard let self else { return }
                        showInfoSheet(title: "Карточки чатов", message: "Закреплённые чаты собраны в отдельный блок сверху. Порядок чатов сохраняется.", env: self.env)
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
                )
            ], palette: palette))

            self.stack.addArrangedSubview(makeGroupedCard(rows:[
                AuraGramRowView(icon:"video.fill", title:"Видеообои", subtitle:"Личные чаты · видео и затемнение", palette:palette, onTap:{ [weak self] in self?.env.onVideoWall() }),
                self.modToggleRow(key:"parallax",icon:"move.3d",title:"Живой фон",subtitle:"Плавное движение при наклоне",info:"Эффект отключается с уменьшением движения в iOS.",palette:palette)
            ],palette:palette))
        }
        self.addSectionHeader("Внутри диалога",palette:palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows:[
            self.modToggleRow(key:"revisions",icon:"pencil.and.list.clipboard",title:"История правок",subtitle:"На устройстве · только обычный текст",info:"Сохраняются замеченные версии открытых сообщений. Без секретных чатов, защищённых и исчезающих сообщений.",palette:palette)
        ],palette:palette))
        self.choose("delay","Таймер отмены текста",["Выкл.","3 с","5 с","10 с"],palette:palette)
        self.choose("outSound","Звук отправки в чате",["Стандарт","Капля","Звон","Файл…"],palette:palette)
        self.choose("inSound","Звук входящих в чате",["Стандарт","Капля","Звон","Файл…"],palette:palette)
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

        self.addSectionHeader("Хранилище", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "trash.fill",
                title: "Очистить кэш мода AuraGram",
                subtitle: "очищает сетевой кэш URLCache без выхода из аккаунта",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    URLCache.shared.removeAllCachedResponses()
                    showInfoSheet(title: "Кэш очищен", message: "Сетевой кэш очищен.", env: self.env)
                }
            )
        ], palette: palette))
    }

    // MARK: - Вид и таббар
    private func buildTabBarPage(palette: AuraGramThemePalette) {
        self.stack.addArrangedSubview(AuraDockPreview(frame: .zero))
        self.choose("dockIcon","Настройки в таббаре",["Шестерня","Ползунки","Звезда"],palette:palette)
        self.choose("dockTint","Цвет подложки",["Акцент","Индиго","Графит"],palette:palette)
        self.choose("dockOrder","Вкладка «Чаты»",["В конце","В центре","В начале"],palette:palette)
        self.choose("dockSpacing","Расстояние между иконками",["Обычное","Плотнее","Шире"],palette:palette)
        self.choose("dockSpeed","Анимация выбора",["Пружина","Быстро","Без движения"],palette:palette)
        self.addSectionHeader("Нижний таббар", palette: palette)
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
        guard self.env.canCreate else {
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

        self.addSectionHeader("Генератор промокодов", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "qrcode",
                title: "Примерить код на этом устройстве",
                subtitle: "Для выдачи другим открой «Панель создателя» → «Подарочный код»",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminPromoGenerator(palette: palette)
                }
            ),
            AuraGramRowView(
                icon: "plus.rectangle.on.folder.fill",
                title: "Создать тестовый код",
                subtitle: "Для проверки на этом телефоне",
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

        self.addSectionHeader("Примерка · видна только тебе", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
            AuraGramRowView(
                icon: "rosette",
                title: "Примерить бейдж",
                subtitle: "Developer, Supporter, Bug Hunter, Менеджер, Фишка-дел, Медийка",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminTargetPicker(title: "На ком примерить бейдж?") { targetUser in
                        var actions = AuraGramCosmetics.badges.map { badge in
                            (title: badge.title, isPrimary: false, isDestructive: false, handler: {
                                AuraGramCosmetics.updateProfile(for: targetUser) { p in
                                    if !p.unlockedBadges.contains(badge.id) { p.unlockedBadges.append(badge.id) }
                                    p.activeBadgeId = badge.id
                                }
                                showInfoSheet(title: "Бейдж выбран", message: "«\(badge.title)» сохранён в профиле @\(targetUser).", env: self.env)
                            })
                        }
                        actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                        self.env.onPresent(AuraGramModalAlertController(title: "Выбор бейджа", message: "Получатель: @\(targetUser)", actions: actions))
                    }
                }
            ),
            AuraGramRowView(
                icon: "textformat.alt",
                title: "Примерить градиент для ника",
                subtitle: "Северное сияние, Закат, Золото, Nothing Red и др.",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminTargetPicker(title: "На ком примерить градиент?") { targetUser in
                        var actions = AuraGramCosmetics.gradients.filter { $0.id != "solid" }.map { grad in
                            (title: grad.title, isPrimary: false, isDestructive: false, handler: {
                                AuraGramCosmetics.updateProfile(for: targetUser) { p in
                                    if !p.unlockedGradients.contains(grad.id) { p.unlockedGradients.append(grad.id) }
                                    p.activeGradientId = grad.id
                                }
                                showInfoSheet(title: "Градиент выбран", message: "Градиент «\(grad.title)» выбран @\(targetUser).", env: self.env)
                            })
                        }
                        actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                        self.env.onPresent(AuraGramModalAlertController(title: "Выбор градиента", message: "Получатель: @\(targetUser)", actions: actions))
                    }
                }
            ),
            AuraGramRowView(
                icon: "diamond.fill",
                title: "Примерить NFT",
                subtitle: "Plush Pepe, Durov's Cap, Astral Shard или свой кастомный NFT",
                palette: palette,
                onTap: { [weak self] in
                    guard let self else { return }
                    self.presentAdminTargetPicker(title: "На ком примерить NFT?") { targetUser in
                        guard self.env.canCreate else { return }
                        var actions = AuraGramCosmetics.nftTemplates.map { tpl in
                            (title: "\(tpl.name) #\(tpl.number)", isPrimary: false, isDestructive: false, handler: {
                                guard self.env.canCreate else { return }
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
                                showInfoSheet(title: "NFT выбран!", message: "\(granted.name) #\(granted.number) добавлен в предпросмотр @\(targetUser).", env: self.env)
                            })
                        }
                        actions.append((title: "Создать свой NFT...", isPrimary: true, isDestructive: false, handler: {
                            self.presentCustomNFTCreator(for: targetUser, palette: palette)
                        }))
                        actions.append((title: "Отмена", isPrimary: false, isDestructive: false, handler: {}))
                        self.env.onPresent(AuraGramModalAlertController(title: "Выбор визуального NFT", message: "Примерка · @\(targetUser)", actions: actions))
                    }
                }
            )
        ], palette: palette))

    }

    private func buildPersonalEffects(_ currentProfile: AuraGramUserCosmeticsProfile, palette: AuraGramThemePalette) {
        self.addSectionHeader("Эффекты профиля", palette: palette)
        self.stack.addArrangedSubview(makeGroupedCard(rows: [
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
                    self.env.onPresent(AuraGramModalAlertController(title: "Частицы вокруг профиля", message: "Эффект появится вокруг аватара в профиле Telegram.", actions: actions))
                }
            ),
            AuraGramRowView(
                icon: "tag.fill",
                title: "Подпись профиля",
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
                        message: "Короткая строка под бейджем.",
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
        guard self.env.canCreate else { return }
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
            message: "Примерка для @\(targetUser).",
            bodyView: body,
            actions: [
                (title: "Примерить NFT", isPrimary: true, isDestructive: false, handler: { [weak self] in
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
                    guard self.env.canCreate else { return }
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
            message: "Код открывает выбранные украшения в AuraGram.",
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
                title: "AuraGram 1.0 RC",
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
        let importRow = AuraGramRowView(icon: "square.and.arrow.down", title: "Импорт темы",
            subtitle: "Вставить оформление из JSON", palette: palette, onTap: { [weak self] in
                guard let self else { return }
                let input = UITextView()
                input.accessibilityLabel = "Тема в формате JSON"
                input.autocorrectionType = .no
                input.smartQuotesType = .no
                input.smartDashesType = .no
                input.keyboardType = .asciiCapable
                input.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
                input.layer.cornerRadius = 14
                input.backgroundColor = palette.cardElevated
                input.textColor = palette.primaryText
                input.heightAnchor.constraint(equalToConstant: 128).isActive = true
                self.env.onPresent(AuraDialog(title: "Импорт темы",
                    message: "Вставь JSON из экспорта. Изменятся оформление, движение и таббар. Платежи и приватность сохранятся.",
                    bodyView: input, actions: [
                        ("Применить", true, false, { [weak self] in
                            guard let self else { return }
                            guard AuraGramAppearance.importTheme(input.text ?? "") else {
                                showInfoSheet(title: "Тема не применена", message: "Проверь формат JSON и значения настроек.", env: self.env)
                                return
                            }
                            self.env.onThemeChanged()
                        }), ("Отмена", false, false, nil)
                    ]))
            })
        let exportRow = AuraGramRowView(
            icon: "square.and.arrow.up",
            title: "Экспорт темы",
            subtitle: "Поделиться оформлением в формате JSON",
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
                    message: "Настройки мода, цвета и переключатели вернутся к исходным.",
                    actions: [
                        (title: "Сбросить", isPrimary: false, isDestructive: true, handler: { [weak self] in
                            if let self { AuraStarMode.setReal(self.env.cloudId, false) }
                            AuraGramAppearance.resetAll()
                            self?.env.onThemeChanged()
                        }),
                        (title: "Отмена", isPrimary: false, isDestructive: false, handler: nil)
                    ]
                )
                self.env.onPresent(modal)
            }
        )
        self.stack.addArrangedSubview(makeGroupedCard(rows: [onboardingRow, importRow, exportRow, resetRow], palette: palette))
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
