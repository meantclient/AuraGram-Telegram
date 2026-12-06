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
        case .nothing: return "Nothing"
        }
    }

    public var accent: UIColor {
        switch self {
        case .liquidGlass: return UIColor(red: 0.16, green: 0.40, blue: 0.96, alpha: 1.0)
        case .material3: return UIColor(red: 0.404, green: 0.314, blue: 0.643, alpha: 1.0)
        case .nothing: return UIColor(red: 0.86, green: 0.12, blue: 0.16, alpha: 1.0)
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
    public static var style: AuraGramAppearanceStyle {
        get { return UserDefaults.standard.string(forKey: "auragram.appearance.style").flatMap(AuraGramAppearanceStyle.init(rawValue:)) ?? .liquidGlass }
        set {
            guard newValue != self.style else { return }
            UserDefaults.standard.set(newValue.rawValue, forKey: "auragram.appearance.style")
            NotificationCenter.default.post(name: self.changed, object: nil)
        }
    }
}
