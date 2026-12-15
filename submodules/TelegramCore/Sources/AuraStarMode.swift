// SPDX-License-Identifier: GPL-3.0-only
import Foundation

/// Local opt-in per Telegram account. Never included in theme exports or server profile data.
public enum AuraStarMode {
    public struct Preview: Codable, Equatable {
        public let title: String
        public let amount: Int64
    }

    private static func key(_ id: Int64, _ field: String) -> String {
        "auragram.visual.v1.\(id).\(field)"
    }

    public static func real(_ id: Int64) -> Bool {
        id > 0 && UserDefaults.standard.bool(forKey: key(id, "pay"))
    }

    public static func setReal(_ id: Int64, _ value: Bool) {
        guard id > 0 else { return }
        UserDefaults.standard.set(value, forKey: key(id, "pay"))
    }

    public static func previews(_ id: Int64) -> [Preview] {
        guard id > 0, let data = UserDefaults.standard.data(forKey: key(id, "previews")) else { return [] }
        return (try? JSONDecoder().decode([Preview].self, from: data)) ?? []
    }

    /// Retain the category and displayed price only, without chat IDs, invoice contents or payment credentials.
    public static func remember(_ id: Int64, title: String, amount: Int64) {
        guard id > 0, amount > 0, !real(id) else { return }
        let item = Preview(title: String(title.prefix(64)), amount: amount)
        let updated = [item] + previews(id).filter { $0 != item }.prefix(19)
        if let data = try? JSONEncoder().encode(updated) {
            UserDefaults.standard.set(data, forKey: key(id, "previews"))
        }
    }

    public static func clear(_ id: Int64) {
        UserDefaults.standard.removeObject(forKey: key(id, "previews"))
    }
}
