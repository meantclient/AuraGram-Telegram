// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit

public enum AuraGramAppearanceStyle: String, CaseIterable {
    case liquidGlass
    case material3
    case nothing

    public var title: String {
        switch self {
        case .liquidGlass: return "Liquid Glass"
        case .material3: return "Material 3"
        case .nothing: return "Nothing UI"
        }
    }

    public var accent: UIColor {
        switch self {
        case .liquidGlass: return UIColor(red: 0.35, green: 0.53, blue: 1.0, alpha: 1.0)
        case .material3: return UIColor(red: 0.35, green: 0.53, blue: 1.0, alpha: 1.0)
        case .nothing: return UIColor(red: 0.89, green: 0.16, blue: 0.20, alpha: 1.0)
        }
    }

    public var defaultAccentHex: String {
        switch self {
        case .liquidGlass: return "#5987FF"
        case .material3: return "#5987FF"
        case .nothing: return "#E42A34"
        }
    }

    public var panel: UIColor {
        switch self {
        case .liquidGlass: return UIColor(white: 0.07, alpha: 0.76)
        case .material3: return UIColor(red: 0.08, green: 0.10, blue: 0.15, alpha: 0.96)
        case .nothing: return UIColor(white: 0.0, alpha: 0.98)
        }
    }
}

public enum AuraGramFontChoice: String, CaseIterable {
    case auto
    case system
    case rounded
    case monospaced
    case serif
    case minecraft

    public var title: String {
        switch self {
        case .auto: return "По стилю (Nothing = Mono)"
        case .system: return "Стандартный iOS"
        case .rounded: return "Manrope / Rounded"
        case .monospaced: return "Nothing / Mono"
        case .serif: return "Lora / Serif"
        case .minecraft: return "Minecraft"
        }
    }
}

public enum AuraGramAppearance {
    public static let changed = Notification.Name("AuraGramAppearanceChanged")
    public static let toggleChangeKey = "isToggleOnly"

    private static func postChange(isToggleOnly: Bool = false) {
        NotificationCenter.default.post(name: self.changed, object: nil, userInfo: isToggleOnly ? [self.toggleChangeKey: true] : nil)
    }

    private enum Keys {
        static let style = "auragram.appearance.style"
        static let accentHex = "auragram.appearance.accentHex"
        static let fontDesign = "auragram.font.design"
        static let modLanguage = "auragram.mod.language"
        static let floatingDock = "auragram.dock.enabled"
        static let showTabLabels = "auragram.dock.labels"
        static let compactDock = "auragram.dock.compact"
        static let animationsEnabled = "auragram.motion.enabled"
        static let chatsFirstTab = "auragram.chats.firstTab"
        static let chatCardsEnabled = "auragram.chats.cards"
        static let chatPillFoldersEnabled = "auragram.chats.pillFolders"
        static let avatarShape = "auragram.appearance.avatarShape"
        static let onboardingCompleted = "auragram.onboarding.completed"
        static let nicknameColorHex = "auragram.profile.nickColor"
        static let selectedBadgeId = "auragram.profile.badgeId"
        static let modPrefix = "auragram.mod."
    }

    private static let managedKeys: [String] = [
        Keys.style,
        Keys.accentHex,
        Keys.fontDesign,
        Keys.modLanguage,
        Keys.floatingDock,
        Keys.showTabLabels,
        Keys.compactDock,
        Keys.animationsEnabled,
        Keys.chatsFirstTab,
        Keys.chatCardsEnabled,
        Keys.chatPillFoldersEnabled,
        Keys.avatarShape,
        Keys.nicknameColorHex,
        Keys.selectedBadgeId
    ]

    public static let presetAccentHexes: [String] = [
        "#5987FF",
        "#14B8A6",
        "#F43F5E",
        "#F59E0B",
        "#E42A34"
    ]

    public static var style: AuraGramAppearanceStyle {
        get {
            return UserDefaults.standard.string(forKey: Keys.style).flatMap(AuraGramAppearanceStyle.init(rawValue:)) ?? .liquidGlass
        }
        set {
            guard newValue != self.style else { return }
            UserDefaults.standard.set(newValue.rawValue, forKey: Keys.style)
            self.postChange()
        }
    }

    public static var fontChoice: AuraGramFontChoice {
        get {
            return UserDefaults.standard.string(forKey: Keys.fontDesign).flatMap(AuraGramFontChoice.init(rawValue:)) ?? .auto
        }
        set {
            guard newValue != self.fontChoice else { return }
            UserDefaults.standard.set(newValue.rawValue, forKey: Keys.fontDesign)
            self.postChange()
        }
    }

    public static var modLanguage: String {
        get {
            return UserDefaults.standard.string(forKey: Keys.modLanguage) ?? "ru"
        }
        set {
            guard newValue != self.modLanguage else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.modLanguage)
            self.postChange()
        }
    }

    public static var accentHex: String? {
        get {
            let value = UserDefaults.standard.string(forKey: Keys.accentHex)?.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let value, self.uint32(fromHex: value) != nil else { return nil }
            return value.uppercased()
        }
        set {
            let normalized = newValue.flatMap { self.uint32(fromHex: $0) != nil ? ($0.hasPrefix("#") ? $0.uppercased() : "#\($0.uppercased())") : nil }
            guard normalized != self.accentHex else { return }
            if let normalized {
                UserDefaults.standard.set(normalized, forKey: Keys.accentHex)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.accentHex)
            }
            self.postChange()
        }
    }

    public static var effectiveAccent: UIColor {
        if let hex = self.accentHex, let custom = self.color(fromHex: hex) {
            return custom
        }
        return self.style.accent
    }

    public static var effectiveAccentUInt32: UInt32 {
        if let hex = self.accentHex, let value = self.uint32(fromHex: hex) {
            return value
        }
        return self.uint32(fromHex: self.style.defaultAccentHex) ?? 0x5987FF
    }

    public static var floatingDockEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: Keys.floatingDock) == nil { return true }
            return UserDefaults.standard.bool(forKey: Keys.floatingDock)
        }
        set {
            guard newValue != self.floatingDockEnabled else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.floatingDock)
            self.postChange(isToggleOnly: true)
        }
    }

    public static var showTabLabels: Bool {
        get {
            if UserDefaults.standard.object(forKey: Keys.showTabLabels) == nil { return true }
            return UserDefaults.standard.bool(forKey: Keys.showTabLabels)
        }
        set {
            guard newValue != self.showTabLabels else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.showTabLabels)
            self.postChange(isToggleOnly: true)
        }
    }

    public static var compactDock: Bool {
        get { return UserDefaults.standard.bool(forKey: Keys.compactDock) }
        set {
            guard newValue != self.compactDock else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.compactDock)
            self.postChange(isToggleOnly: true)
        }
    }

    public static var animationsEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: Keys.animationsEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: Keys.animationsEnabled)
        }
        set {
            guard newValue != self.animationsEnabled else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.animationsEnabled)
            self.postChange(isToggleOnly: true)
        }
    }

    public static var chatsFirstTab: Bool {
        get {
            if UserDefaults.standard.object(forKey: Keys.chatsFirstTab) == nil { return true }
            return UserDefaults.standard.bool(forKey: Keys.chatsFirstTab)
        }
        set {
            guard newValue != self.chatsFirstTab else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.chatsFirstTab)
            self.postChange(isToggleOnly: true)
        }
    }

    // Separate opt-in keeps existing custom choices intact on upgrade.
    public static var customChats: Bool {
        get { modBool("customChatStyle") }
        set {
            UserDefaults.standard.set(newValue, forKey: Keys.modPrefix + "customChatStyle")
            postChange()
        }
    }

    public static var chatCardsEnabled: Bool {
        get {
            guard customChats else { return false }
            if UserDefaults.standard.object(forKey: Keys.chatCardsEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: Keys.chatCardsEnabled)
        }
        set {
            guard newValue != self.chatCardsEnabled else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.chatCardsEnabled)
            self.postChange(isToggleOnly: true)
        }
    }

    public static var chatPillFoldersEnabled: Bool {
        get {
            guard customChats else { return false }
            if UserDefaults.standard.object(forKey: Keys.chatPillFoldersEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: Keys.chatPillFoldersEnabled)
        }
        set {
            guard newValue != self.chatPillFoldersEnabled else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.chatPillFoldersEnabled)
            self.postChange(isToggleOnly: true)
        }
    }

    public static var avatarShape: String {
        get { return UserDefaults.standard.string(forKey: Keys.avatarShape) ?? "circle" }
        set {
            guard newValue != self.avatarShape else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.avatarShape)
            NotificationCenter.default.post(name: self.changed, object: nil)
        }
    }

    public static var onboardingCompleted: Bool {
        get { return UserDefaults.standard.bool(forKey: Keys.onboardingCompleted) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.onboardingCompleted) }
    }

    public static var nicknameColorHex: String {
        get {
            let value = UserDefaults.standard.string(forKey: Keys.nicknameColorHex)
            if let value, self.uint32(fromHex: value) != nil {
                return value.hasPrefix("#") ? value.uppercased() : "#\(value.uppercased())"
            }
            return "#6F9FF4"
        }
        set {
            guard let _ = self.uint32(fromHex: newValue) else { return }
            let normalized = newValue.hasPrefix("#") ? newValue.uppercased() : "#\(newValue.uppercased())"
            guard normalized != self.nicknameColorHex else { return }
            UserDefaults.standard.set(normalized, forKey: Keys.nicknameColorHex)
            NotificationCenter.default.post(name: self.changed, object: nil)
        }
    }

    public static var selectedBadgeId: String {
        get { return UserDefaults.standard.string(forKey: Keys.selectedBadgeId) ?? "auragram" }
        set {
            guard newValue != self.selectedBadgeId else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.selectedBadgeId)
            NotificationCenter.default.post(name: self.changed, object: nil)
        }
    }

    public static func modBool(_ key: String, defaultValue: Bool = false) -> Bool {
        let storageKey = Keys.modPrefix + key
        if UserDefaults.standard.object(forKey: storageKey) == nil { return key == "emojiGlow" || defaultValue }
        return UserDefaults.standard.bool(forKey: storageKey)
    }

    public static func setModBool(_ key: String, _ value: Bool) {
        let storageKey = Keys.modPrefix + key
        guard value != self.modBool(key) else { return }
        UserDefaults.standard.set(value, forKey: storageKey)
        self.postChange(isToggleOnly: true)
    }

    public static func resetAll() {
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("auragram.choice.") { UserDefaults.standard.removeObject(forKey: key) }
        for key in self.managedKeys {
            UserDefaults.standard.removeObject(forKey: key)
        }
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix(Keys.modPrefix) {
            UserDefaults.standard.removeObject(forKey: key)
        }
        NotificationCenter.default.post(name: self.changed, object: nil)
    }

    // A shared theme cannot change authentication, privacy, payments or profile grants.
    private static let visualLimits = [
        "enter": 3, "bubbles": 3, "wall": 3, "cardShape": 2, "cardTone": 2,
        "glowColor": 2, "dateStyle": 1, "profile": 2, "glassTone": 2,
        "dockIcon": 2, "dockTint": 2, "dockOrder": 2, "dockSpacing": 2, "dockSpeed": 2
    ]
    private static let visualFlags = ["emojiGlow", "unreadGlow", "parallax"]

    private struct Theme: Codable {
        let version: Int?
        let style: String
        let accentHex: String
        let font: String?
        let shape: String?
        let floatingDockEnabled: Bool?
        let showTabLabels: Bool?
        let compactDock: Bool?
        let animationsEnabled: Bool?
        let chatsFirstTab: Bool?
        let cards: Bool?
        let folders: Bool?
        let choices: [String: Int]?
        let modToggles: [String: Bool]?
    }

    public static func exportJSON() -> String {
        var choices: [String: Int] = [:]
        for (key, limit) in visualLimits { choices[key] = min(limit, max(0, AuraOptions.choice(key))) }
        var flags: [String: Bool] = [:]
        for key in visualFlags { flags[key] = modBool(key) }
        let theme = Theme(version: 1, style: style.rawValue, accentHex: accentHex ?? style.defaultAccentHex,
            font: fontChoice.rawValue, shape: avatarShape, floatingDockEnabled: floatingDockEnabled,
            showTabLabels: showTabLabels, compactDock: compactDock, animationsEnabled: animationsEnabled,
            chatsFirstTab: chatsFirstTab, cards: chatCardsEnabled, folders: chatPillFoldersEnabled,
            choices: choices, modToggles: flags)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(theme) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }

    @discardableResult
    public static func importTheme(_ text: String) -> Bool {
        guard text.utf8.count <= 32768,
              let theme = try? JSONDecoder().decode(Theme.self, from: Data(text.utf8)),
              (theme.version ?? 1) == 1, AuraGramAppearanceStyle(rawValue: theme.style) != nil,
              uint32(fromHex: theme.accentHex) != nil else { return false }
        if let font = theme.font, AuraGramFontChoice(rawValue: font) == nil { return false }
        if let shape = theme.shape, !["circle","flower", "roundedSquare", "star", "hexagon", "octagon"].contains(shape) { return false }
        let choices = theme.choices ?? [:]
        for (name, value) in choices {
            guard let limit = visualLimits[name], (0...limit).contains(value) else { return false }
        }
        let defaults = UserDefaults.standard
        defaults.set(theme.style, forKey: Keys.style)
        defaults.set(theme.accentHex.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Keys.accentHex)
        if let font = theme.font { defaults.set(font, forKey: Keys.fontDesign) }
        if let shape = theme.shape { defaults.set(shape, forKey: Keys.avatarShape) }
        let flags: [String: Bool?] = [
            Keys.floatingDock: theme.floatingDockEnabled, Keys.showTabLabels: theme.showTabLabels,
            Keys.compactDock: theme.compactDock, Keys.animationsEnabled: theme.animationsEnabled,
            Keys.chatsFirstTab: theme.chatsFirstTab, Keys.chatCardsEnabled: theme.cards,
            Keys.chatPillFoldersEnabled: theme.folders
        ]
        for (key, value) in flags { if let value { defaults.set(value, forKey: key) } }
        for (key, value) in choices { defaults.set(value, forKey: "auragram.choice." + key) }
        for key in visualFlags {
            if let value = theme.modToggles?[key] { defaults.set(value, forKey: Keys.modPrefix + key) }
        }
        postChange()
        return true
    }

    public static func uint32(fromHex hex: String?) -> UInt32? {
        guard var trimmed = hex?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        if trimmed.hasPrefix("#") { trimmed.removeFirst() }
        guard trimmed.count == 6 else { return nil }
        var value: UInt64 = 0
        guard Scanner(string: trimmed).scanHexInt64(&value) else { return nil }
        let hexChars = CharacterSet(charactersIn: "0123456789abcdefABCDEF")
        guard trimmed.unicodeScalars.allSatisfy({ hexChars.contains($0) }) else { return nil }
        return UInt32(value & 0xFFFFFF)
    }

    public static func color(fromHex hex: String?) -> UIColor? {
        guard let rgb = self.uint32(fromHex: hex) else { return nil }
        return UIColor(
            red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1.0
        )
    }

    public static func hexString(from color: UIColor) -> String {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(round(r * 255)), Int(round(g * 255)), Int(round(b * 255)))
    }
}
