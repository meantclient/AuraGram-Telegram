// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramPresentationData
#endif

/// Only the two platters intercept touches. Their gap and the surrounding page stay transparent.
final class AuraGramDockView: UIView {
    private struct LayoutKey: Equatable {
        let identities: [ObjectIdentifier]
        let titles: [String?]
        let selected: Int
        let maximumWidth: CGFloat
        let style: AuraGramAppearanceStyle
        let accentHex: String?
        let order: Int
        let spacing: Int
        let showLabels: Bool
        let reduceMotion: Bool
        let glassTone: Int
        let reduceTransparency: Bool
    }
    private final class ItemButton: UIControl {
        let icon = UIImageView()
        let label = UILabel()
        let badge = UILabel()
        var index = 0
        var action: ((Int) -> Void)?
        var repeatAction: ((Int) -> Void)?
        var holdAction: ((Int) -> Void)?
        private var lastTap: TimeInterval = 0

        override init(frame: CGRect) {
            super.init(frame: frame)
            self.icon.contentMode = .scaleAspectFit
            self.icon.isUserInteractionEnabled = false
            self.label.isUserInteractionEnabled = false
            self.label.numberOfLines = 1
            self.label.lineBreakMode = .byTruncatingTail
            self.badge.font = .systemFont(ofSize: 10, weight: .bold)
            self.badge.textAlignment = .center
            self.badge.textColor = .white
            self.badge.backgroundColor = .systemRed
            self.badge.layer.cornerRadius = 8
            self.badge.clipsToBounds = true
            self.badge.isUserInteractionEnabled = false
            self.addSubview(self.icon)
            self.addSubview(self.label)
            self.addSubview(self.badge)
            self.isAccessibilityElement = true
            self.clipsToBounds = true
            self.addTarget(self, action: #selector(self.pressed), for: .touchUpInside)
            let hold = UILongPressGestureRecognizer(target: self, action: #selector(self.held(_:)))
            self.addGestureRecognizer(hold)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
        @objc private func pressed() {
            let now = Date.timeIntervalSinceReferenceDate
            if now - self.lastTap < 0.3, let repeatAction = self.repeatAction {
                self.lastTap = 0
                repeatAction(self.index)
            } else {
                self.lastTap = now
                self.action?(self.index)
            }
        }
        @objc private func held(_ gesture: UILongPressGestureRecognizer) {
            if gesture.state == .began { self.holdAction?(self.index) }
        }
    }

    private let capsule = UIVisualEffectView()
    private let settings = UIVisualEffectView()
    private let selection = UIView()
    private var buttons: [ItemButton] = []
    private var items: [UITabBarItem] = []
    private var selected = 0
    private var hasLayout = false
    private var layoutKey: LayoutKey?
    private var maximumWidth: CGFloat = 340
    var selectedAction: ((Int, Bool) -> Void)?
    var repeatAction: ((Int) -> Void)?
    var reduceMotionOverride = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.backgroundColor = .clear
        for platter in [self.capsule, self.settings] {
            platter.overrideUserInterfaceStyle = .dark
            platter.clipsToBounds = true
            platter.layer.cornerRadius = 31
            platter.layer.borderWidth = 0.5
            self.addSubview(platter)
        }
        self.selection.layer.cornerRadius = 25
        self.capsule.contentView.addSubview(self.selection)
        self.accessibilityIdentifier = "auragram.dock"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !self.isHidden, self.alpha > 0.01, self.isUserInteractionEnabled else { return nil }
        for button in self.buttons.reversed() where !button.isHidden {
            if let hit = button.hitTest(button.convert(point, from: self), with: event) { return hit }
        }
        return nil
    }

    func frameForItem(at index: Int) -> CGRect? {
        guard self.buttons.indices.contains(index) else { return nil }
        return self.buttons[index].convert(self.buttons[index].bounds, to: self)
    }

    #if AURAGRAM_PREVIEW
    func geometryEvidence() -> [String: Any] {
        return [
            "capsuleWidth": self.capsule.bounds.width, "capsuleHeight": self.capsule.bounds.height,
            "settingsDiameter": self.settings.bounds.width,
            "gap": self.settings.frame.minX - self.capsule.frame.maxX,
            "selectionHeight": self.selection.bounds.height,
            "iconSizes": self.buttons.map { [$0.icon.bounds.width, $0.icon.bounds.height] },
            "selected": self.selected,
            "gapPassesTouches": self.hitTest(CGPoint(x: self.capsule.frame.maxX + 6, y: 31), with: nil) == nil
        ]
    }
    #endif

    @discardableResult
    func update(items: [UITabBarItem], selected: Int, maximumWidth: CGFloat, animated: Bool) -> CGSize {
        let oldSelected = self.selected
        self.selected = selected
        self.maximumWidth = maximumWidth
        let identityChanged = items.count != self.items.count || zip(items, self.items).contains(where: { $0.0 !== $0.1 })
        self.items = items
        if identityChanged {
            self.buttons.forEach { $0.removeFromSuperview() }
            self.buttons = items.indices.map { index in
                let button = ItemButton(frame: .zero)
                button.index = index
                button.action = { [weak self] index in
                    guard let self else { return }
                    // The owner resolves selection readiness; no local selection can get stuck on an unavailable tab.
                    self.selectedAction?(index, false)
                }
                button.holdAction = { [weak self] index in self?.selectedAction?(index, true) }
                button.repeatAction = { [weak self] index in self?.repeatAction?(index) }
                (index == items.count - 1 ? self.settings : self.capsule).contentView.addSubview(button)
                return button
            }
        }
        let style = AuraGramAppearance.style
        let accentHex = AuraGramAppearance.accentHex
        let accentColor: UIColor = AuraOptions.choice("dockTint") == 1 ? .systemIndigo : (AuraOptions.choice("dockTint") == 2 ? UIColor(white:0.31,alpha:1) : AuraGramAppearance.effectiveAccent)
        let gearName = AuraOptions.choice("dockIcon") == 1 ? "slider.horizontal.3" : (AuraOptions.choice("dockIcon") == 2 ? "star.fill" : "gearshape.fill")
        let showLabels = AuraGramAppearance.showTabLabels
        let order = AuraOptions.choice("dockOrder")
        let spacing = AuraOptions.choice("dockSpacing")
        let speed = AuraOptions.choice("dockSpeed")
        let motionDisabled = speed == 2 || self.reduceMotionOverride || UIAccessibility.isReduceMotionEnabled || !AuraGramAppearance.animationsEnabled
        let key = LayoutKey(identities: items.map { ObjectIdentifier($0) }, titles: items.map { $0.title }, selected: selected, maximumWidth: maximumWidth, style: style, accentHex: accentHex, order: order, spacing: spacing, showLabels: showLabels, reduceMotion: motionDisabled, glassTone: AuraOptions.choice("glassTone"), reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        let isGlass = style == .liquidGlass && !UIAccessibility.isReduceTransparencyEnabled
        let surfaceChanged = self.layoutKey?.style != key.style
            || self.layoutKey?.glassTone != key.glassTone
            || self.layoutKey?.reduceTransparency != key.reduceTransparency
        let panelColor: UIColor
        if isGlass {
            panelColor = UIColor.black.withAlphaComponent(key.glassTone == 1 ? 0.06 : (key.glassTone == 2 ? 0.45 : 0.18))
        } else {
            panelColor = key.reduceTransparency ? style.panel.withAlphaComponent(1) : style.panel
        }
        let highlight = isGlass ? accentColor.withAlphaComponent(0.65) : accentColor
        if surfaceChanged {
            let duration = self.layoutKey == nil || motionDisabled ? 0.0 : 0.28
            for platter in [self.capsule, self.settings] {
                if duration > 0 {
                    let fade = CATransition()
                    fade.type = .fade
                    fade.duration = duration
                    platter.layer.add(fade, forKey: "aura.surface")
                }
                if isGlass {
                    if #available(iOS 26.0, *) {
                        let glass = UIGlassEffect(style: key.glassTone == 1 ? .clear : .regular)
                        glass.isInteractive = true
                        platter.effect = glass
                    } else {
                        platter.effect = UIBlurEffect(style: key.glassTone == 1 ? .systemUltraThinMaterialDark : .systemThinMaterialDark)
                    }
                } else {
                    platter.effect = nil
                }
                platter.layer.borderWidth = isGlass ? 1 : 0.5
                platter.layer.borderColor = UIColor.white.withAlphaComponent(isGlass ? 0.32 : (style == .nothing ? 0.24 : 0.10)).cgColor
            }
            self.selection.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
            self.selection.layer.borderWidth = isGlass ? 0.75 : 0
        }
        self.capsule.contentView.backgroundColor = panelColor
        self.selection.backgroundColor = highlight
        self.settings.contentView.backgroundColor = selected == items.count - 1 ? highlight : panelColor

        let font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        let rounded = font.fontDescriptor.withDesign(style == .nothing ? .monospaced : .rounded) ?? font.fontDescriptor
        let labelFont = UIFont(descriptor: rounded, size: 15)
        let mainCount = max(0, items.count - 1)
        let activeInCapsule = selected >= 0 && selected < mainCount
        let desiredText = (activeInCapsule && showLabels) ? ceil((items[selected].title ?? "").size(withAttributes: [.font: labelFont]).width) : 0
        let cell: CGFloat = min(spacing == 1 ? 44 : (spacing == 2 ? 56 : 50), max(44, floor((maximumWidth - 86) / CGFloat(max(1,mainCount)))))
        let availableCapsule = max(cell * CGFloat(mainCount) + 12, maximumWidth - 74)
        let activeWidth = (activeInCapsule && showLabels) ? min(50 + desiredText + 8, max(cell, availableCapsule - 12 - cell * CGFloat(max(0, mainCount - 1)))) : cell
        let capsuleWidth = 12 + cell * CGFloat(mainCount) + (activeInCapsule ? activeWidth - cell : 0)
        let size = CGSize(width: capsuleWidth + 74, height: 62)
        // Text bounds are assigned immediately. Only positions/alpha animate, never glyph dimensions.
        var x: CGFloat = 6
        var targetFrames = Array(repeating: CGRect.zero, count: items.count)
        var activeFrame = CGRect.zero
        var indices = Array(0..<mainCount)
        // Reorder only the presentation. Keep the controller indices for actions and badges.
        if indices.count > 1 {
            let chats = AuraGramAppearance.chatsFirstTab ? indices.removeFirst() : indices.removeLast()
            let destination = order == 2 ? 0 : (order == 1 ? mainCount / 2 : indices.count)
            indices.insert(chats, at: destination)
        }
        if !items.isEmpty { indices.append(mainCount) }
        for index in indices {
            let button = self.buttons[index]
            let isSettings = index == items.count - 1
            let isSelected = index == selected
            let width: CGFloat = isSettings ? 62 : (isSelected ? activeWidth : cell)
            let target = CGRect(x: isSettings ? 0 : x, y: isSettings ? 0 : 6, width: width, height: isSettings ? 62 : 50)
            targetFrames[index] = target
            let symbol = isSettings ? UIImage(systemName: gearName) : (items[index].image ?? UIImage(systemName: "bubble.left.and.bubble.right"))
            button.icon.image = symbol?.withRenderingMode(.alwaysTemplate)
            button.icon.tintColor = .white
            button.label.text = items[index].title
            button.label.font = labelFont
            button.label.textColor = .white
            let labelWidth = ceil((items[index].title ?? "").size(withAttributes: [.font: labelFont]).width)
            button.label.bounds = CGRect(x: 0, y: 0, width: min(labelWidth, max(0, activeWidth - 49)), height: 22)
            button.icon.bounds = CGRect(x: 0, y: 0, width: 22, height: 22)
            let badgeText = items[index].badgeValue ?? ""
            button.badge.text = badgeText.count > 3 ? "99+" : badgeText
            button.badge.isHidden = badgeText.isEmpty
            button.badge.frame = CGRect(x: isSettings ? 36 : 28, y: isSettings ? 7 : 0, width: max(16, min(30, CGFloat(badgeText.count) * 6 + 8)), height: 16)
            button.accessibilityLabel = items[index].title
            button.accessibilityValue = items[index].accessibilityValue ?? items[index].badgeValue
            button.accessibilityTraits = isSelected ? [.button, .selected] : [.button]
            button.accessibilityIdentifier = "auragram.tab.\(index)"
            if !isSettings {
                if isSelected { activeFrame = target }
                x += width
            }
        }
        // Badge/image refreshes must not interrupt a selection animation already in flight.
        guard self.layoutKey != key else { return size }
        self.layoutKey = key
        self.buttons.forEach { $0.label.isHidden = !showLabels }
        let apply = {
            self.capsule.frame = CGRect(x: 0, y: 0, width: capsuleWidth, height: 62)
            self.settings.frame = CGRect(x: capsuleWidth + 12, y: 0, width: 62, height: 62)
            self.selection.frame = activeFrame
            self.selection.alpha = activeInCapsule ? 1 : 0
            for index in items.indices {
                let button = self.buttons[index]
                let isSettings = index == items.count - 1
                let showLabel = index == selected && !isSettings && showLabels && activeWidth >= 64
                button.bounds = CGRect(origin: .zero, size: targetFrames[index].size)
                button.center = CGPoint(x: targetFrames[index].midX, y: targetFrames[index].midY)
                button.icon.center = CGPoint(x: isSettings ? 31 : (showLabel ? min(25, cell / 2) : cell / 2), y: isSettings ? 31 : 25)
                button.label.center = CGPoint(x: 42 + button.label.bounds.width / 2, y: isSettings ? 31 : 25)
                button.label.alpha = showLabel ? 1 : 0
            }
        }
        let finishLabels = { [weak self] in
            guard let self, self.selected == selected else { return }
            for index in self.buttons.indices {
                self.buttons[index].label.isHidden = !showLabels || index != selected || index == self.buttons.count - 1
            }
        }
        if motionDisabled {
            let movingViews: [UIView] = [self, self.capsule, self.settings, self.selection] + self.buttons.flatMap({ [$0 as UIView, $0.icon, $0.label] })
            for view in movingViews {
                view.layer.removeAllAnimations()
            }
        }
        if animated && self.hasLayout && oldSelected != selected && !motionDisabled {
            UIView.animate(withDuration: speed == 1 ? 0.19 : 0.36, delay: 0, usingSpringWithDamping: 0.86, initialSpringVelocity: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: apply, completion: { _ in finishLabels() })
        } else {
            UIView.performWithoutAnimation(apply)
            finishLabels()
        }
        self.hasLayout = true
        return size
    }
}

/// Settings hosts the same control and geometry as the real tab bar.
public final class AuraDockPreview: UIView {
    private let dock = AuraGramDockView(frame: .zero)
    private let regular = UITabBar()
    private let items: [UITabBarItem] = {
        var entries = [("Контакты","person.2.fill"),("Звонки","phone.fill"),("Чаты","bubble.left.and.bubble.right.fill"),("Настройки","gearshape.fill")]
        if AuraGramAppearance.chatsFirstTab {
            let chats = entries.remove(at: 2)
            entries.insert(chats, at: 0)
        }
        return entries.enumerated().map { index, item in
            UITabBarItem(title: item.0, image: UIImage(systemName: item.1), tag: index)
        }
    }()
    private var selected = AuraGramAppearance.chatsFirstTab ? 0 : 2
    public override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        heightAnchor.constraint(equalToConstant: 94).isActive = true
        addSubview(regular)
        addSubview(dock)
        regular.items = items
        regular.selectedItem = items[selected]
        dock.selectedAction = { [weak self] index, _ in
            self?.selected = index
            self?.render(true)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: AuraGramAppearance.changed, object: nil)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func refresh() { setNeedsLayout() }
    public override func layoutSubviews() {
        super.layoutSubviews()
        render(false)
    }
    private func render(_ animated: Bool) {
        guard bounds.width > 0 else { return }
        regular.isHidden = AuraGramAppearance.floatingDockEnabled
        dock.isHidden = !regular.isHidden
        regular.frame = CGRect(x: 0, y: 22, width: bounds.width, height: 50)
        let size = dock.update(items: items, selected: selected, maximumWidth: bounds.width, animated: animated)
        dock.bounds = CGRect(origin: .zero, size: size)
        dock.center = CGPoint(x: bounds.midX, y: bounds.height - size.height / 2 - (AuraGramAppearance.compactDock ? 6 : 12))
    }
}
