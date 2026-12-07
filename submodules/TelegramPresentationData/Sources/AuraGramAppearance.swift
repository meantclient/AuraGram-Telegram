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
        case .liquidGlass: return UIColor(red: 0.16, green: 0.40, blue: 0.96, alpha: 1.0)
        case .material3: return UIColor(red: 0.404, green: 0.314, blue: 0.643, alpha: 1.0)
        case .nothing: return UIColor(red: 0.86, green: 0.12, blue: 0.16, alpha: 1.0)
        }
    }

    public var defaultAccentHex: String {
        switch self {
        case .liquidGlass: return "#5987FF"
        case .material3: return "#B49EFF"
        case .nothing: return "#E42A34"
        }
    }

    public var panel: UIColor {
        switch self {
        case .liquidGlass: return UIColor(white: 0.07, alpha: 0.76)
        case .material3: return UIColor(red: 0.14, green: 0.12, blue: 0.19, alpha: 0.98)
        case .nothing: return UIColor(white: 0.055, alpha: 0.98)
        }
    }
}

public enum AuraGramAppearance {
    public static let changed = Notification.Name("AuraGramAppearanceChanged")

    private enum Keys {
        static let style = "auragram.appearance.style"
        static let accentHex = "auragram.appearance.accentHex"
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
        "#486AA6",
        "#77A9FF",
        "#A39BFF",
        "#B2E5F7",
        "#C8C5DF"
    ]

    public static var style: AuraGramAppearanceStyle {
        get {
            return UserDefaults.standard.string(forKey: Keys.style).flatMap(AuraGramAppearanceStyle.init(rawValue:)) ?? .liquidGlass
        }
        set {
            guard newValue != self.style else { return }
            UserDefaults.standard.set(newValue.rawValue, forKey: Keys.style)
            NotificationCenter.default.post(name: self.changed, object: nil)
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
            NotificationCenter.default.post(name: self.changed, object: nil)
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
            NotificationCenter.default.post(name: self.changed, object: nil)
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
            NotificationCenter.default.post(name: self.changed, object: nil)
        }
    }

    public static var compactDock: Bool {
        get { return UserDefaults.standard.bool(forKey: Keys.compactDock) }
        set {
            guard newValue != self.compactDock else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.compactDock)
            NotificationCenter.default.post(name: self.changed, object: nil)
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
            NotificationCenter.default.post(name: self.changed, object: nil)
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
            NotificationCenter.default.post(name: self.changed, object: nil)
        }
    }

    public static var chatCardsEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: Keys.chatCardsEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: Keys.chatCardsEnabled)
        }
        set {
            guard newValue != self.chatCardsEnabled else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.chatCardsEnabled)
            NotificationCenter.default.post(name: self.changed, object: nil)
        }
    }

    public static var chatPillFoldersEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: Keys.chatPillFoldersEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: Keys.chatPillFoldersEnabled)
        }
        set {
            guard newValue != self.chatPillFoldersEnabled else { return }
            UserDefaults.standard.set(newValue, forKey: Keys.chatPillFoldersEnabled)
            NotificationCenter.default.post(name: self.changed, object: nil)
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
        if UserDefaults.standard.object(forKey: storageKey) == nil { return defaultValue }
        return UserDefaults.standard.bool(forKey: storageKey)
    }

    public static func setModBool(_ key: String, _ value: Bool) {
        let storageKey = Keys.modPrefix + key
        guard value != self.modBool(key) else { return }
        UserDefaults.standard.set(value, forKey: storageKey)
        NotificationCenter.default.post(name: self.changed, object: nil)
    }

    public static func resetAll() {
        for key in self.managedKeys {
            UserDefaults.standard.removeObject(forKey: key)
        }
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix(Keys.modPrefix) {
            UserDefaults.standard.removeObject(forKey: key)
        }
        NotificationCenter.default.post(name: self.changed, object: nil)
    }

    public static func exportJSON() -> String {
        var payload: [String: Any] = [
            "style": self.style.rawValue,
            "accentHex": self.accentHex ?? self.style.defaultAccentHex,
            "floatingDockEnabled": self.floatingDockEnabled,
            "showTabLabels": self.showTabLabels,
            "compactDock": self.compactDock,
            "animationsEnabled": self.animationsEnabled,
            "chatsFirstTab": self.chatsFirstTab,
            "nicknameColorHex": self.nicknameColorHex,
            "selectedBadgeId": self.selectedBadgeId
        ]
        var modToggles: [String: Bool] = [:]
        for (key, value) in UserDefaults.standard.dictionaryRepresentation() where key.hasPrefix(Keys.modPrefix) {
            if let boolValue = value as? Bool {
                modToggles[String(key.dropFirst(Keys.modPrefix.count))] = boolValue
            }
        }
        payload["modToggles"] = modToggles
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
              let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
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
