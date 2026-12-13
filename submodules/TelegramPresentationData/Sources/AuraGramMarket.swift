// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import CryptoKit

public struct AuraGramMarketOffer {
    public let id: String
    public let title: String
    public let price: Int
    public let symbol: String
    public let color: String
    public let premium: Bool
}

public struct AuraGramWalletEntry: Codable {
    public let id: String
    public let title: String
    public let amount: Int
    public let date: Double
}

public struct AuraGramWallet: Codable {
    public var balance = 0
    public var ownedNFTs: [String: AuraGramVisualNFT] = [:]
    public var premium = false
    public var redeemed: Set<String> = []
    public var history: [AuraGramWalletEntry] = []
}

/// A device-local, non-monetary economy. No Telegram Stars, invoices or real funds.
/// Aura rewards come from creator grants and promo codes; currency is not sold.
public enum AuraGramMarket {
    public static let creators: Set<String> = ["yuanqisup", "itz_yuanqi", "aurasnowy"]
    private static let key = "auragram.market.wallets.v1"
    private static let lock = NSLock()
    public static let offers: [AuraGramMarketOffer] = [
        .init(id: "aurora", title: "Северное сияние", price: 35, symbol: "sparkles", color: "#5987FF", premium: false),
        .init(id: "crystal", title: "Ледяной кристалл", price: 60, symbol: "snowflake", color: "#22D3EE", premium: false),
        .init(id: "heart", title: "Aura Heart", price: 90, symbol: "heart.fill", color: "#F43F5E", premium: false),
        .init(id: "aura-premium", title: "Aura Premium", price: 150, symbol: "star.fill", color: "#9A67EA", premium: true)
    ]

    private static func identity(_ username: String?) -> String {
        let value = (username ?? AuraGramCosmetics.activeUsername).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return value.hasPrefix("@") ? String(value.dropFirst()) : value
    }

    private static func load() -> [String: AuraGramWallet] {
        guard let data = UserDefaults.standard.data(forKey: key), let value = try? JSONDecoder().decode([String: AuraGramWallet].self, from: data) else { return [:] }
        return value
    }

    public static func wallet(for username: String? = nil) -> AuraGramWallet {
        lock.lock(); defer { lock.unlock() }
        return load()[identity(username)] ?? AuraGramWallet()
    }

    private static func mutate(_ username: String?, _ action: (inout AuraGramWallet) throws -> Void) throws {
        lock.lock()
        do {
            var all = load()
            let id = identity(username)
            var wallet = all[id] ?? AuraGramWallet()
            try action(&wallet)
            wallet.history = Array(wallet.history.suffix(200))
            all[id] = wallet
            let data = try JSONEncoder().encode(all)
            UserDefaults.standard.set(data, forKey: key)
            lock.unlock()
            DispatchQueue.main.async { NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil) }
        } catch { lock.unlock(); throw error }
    }

    private static func error(_ message: String) -> NSError {
        return NSError(domain: "AuraGramMarket", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    public static func purchase(_ offerId: String, for username: String? = nil) throws {
        guard let offer = offers.first(where: { $0.id == offerId }) else { throw error("Предмет не найден.") }
        try mutate(username) { wallet in
            guard !((offer.premium && wallet.premium) || wallet.ownedNFTs[offer.id] != nil) else { throw error("Предмет уже принадлежит тебе.") }
            guard wallet.balance >= offer.price else { throw error("Недостаточно звёзд Aura. Получи награду или активируй промокод.") }
            wallet.balance -= offer.price
            if offer.premium { wallet.premium = true } else {
                wallet.ownedNFTs[offer.id] = AuraGramVisualNFT(id: UUID().uuidString, name: offer.title, number: Int.random(in: 1000...999999), symbolName: offer.symbol, backdropHex: "#151C30", accentHex: offer.color, rarity: "Aura Collection")
            }
            wallet.history.append(.init(id: UUID().uuidString, title: offer.title, amount: -offer.price, date: Date().timeIntervalSince1970))
        }
    }

    public static func grant(_ amount: Int, to username: String, by creator: String) throws {
        guard creators.contains(identity(creator)) else { throw error("Выдача доступна создателям AuraGram.") }
        guard (1...1_000_000).contains(amount) else { throw error("Количество должно быть от 1 до 1 000 000.") }
        try mutate(username) { wallet in
            guard wallet.balance <= 10_000_000 - amount else { throw error("Достигнут предел локального кошелька.") }
            wallet.balance += amount
            wallet.history.append(.init(id: UUID().uuidString, title: "Награда от @" + identity(creator), amount: amount, date: Date().timeIntervalSince1970))
        }
    }

    private struct Promo: Codable {
        let id: String
        let creator: String
        let recipient: String?
        let amount: Int
    }

    // The checksum detects damaged local reward codes; it is not server authentication.
    // These codes and this currency have no financial or Telegram account value.
    public static func createPromo(amount: Int, recipient: String? = nil, by creator: String) throws -> String {
        guard creators.contains(identity(creator)), (1...1_000_000).contains(amount) else { throw error("Нет права создать промокод.") }
        let data = try JSONEncoder().encode(Promo(id: UUID().uuidString, creator: identity(creator), recipient: recipient.map { identity($0) }, amount: amount))
        let payload = data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        let digest = SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
        return "AURA-" + payload + "." + digest
    }

    public static func redeem(_ code: String, for username: String? = nil) throws {
        guard code.count < 4096, code.hasPrefix("AURA-") else { throw error("Неверный промокод Aura.") }
        let parts = code.dropFirst(5).split(separator: ".")
        guard parts.count == 2 else { throw error("Неверный промокод Aura.") }
        var base64 = String(parts[0]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let data = Data(base64Encoded: base64), SHA256.hash(data: data).prefix(8).map({ String(format: "%02x", $0) }).joined() == String(parts[1]),
              let promo = try? JSONDecoder().decode(Promo.self, from: data), creators.contains(promo.creator), (1...1_000_000).contains(promo.amount) else { throw error("Промокод повреждён.") }
        guard promo.recipient == nil || promo.recipient == identity(username) else { throw error("Промокод предназначен другому профилю.") }
        try mutate(username) { wallet in
            guard !wallet.redeemed.contains(promo.id) else { throw error("Промокод уже использован этим профилем.") }
            guard wallet.balance <= 10_000_000 - promo.amount else { throw error("Достигнут предел кошелька.") }
            wallet.balance += promo.amount
            wallet.redeemed.insert(promo.id)
            wallet.history.append(.init(id: promo.id, title: "Промокод Aura", amount: promo.amount, date: Date().timeIntervalSince1970))
        }
    }
}
