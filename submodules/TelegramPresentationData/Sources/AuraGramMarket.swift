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
    public var collection: String { String(self.id.split(separator: ":")[0]) }
    public var model: String { self.id.contains(":gold") ? "Gold" : (self.id.contains(":neon") ? "Neon" : "Original") }
    public var backdrop: String { self.id.contains(":bg1") ? "Golden" : (self.id.contains(":bg2") ? "Midnight" : "Aurora") }
    public var pattern: String { self.id.contains(":pt1") ? "Stars" : (self.id.contains(":pt2") ? "Sparkles" : "Diamonds") }
    public var backdropHex: String { self.backdrop == "Golden" ? "#977438" : (self.backdrop == "Midnight" ? "#4E396E" : "#337E71") }
    public var collectible: Bool { !["bear", "heart", "cake", "rose", "crystal"].contains(self.collection) }
    public var emoji: String {
        switch self.collection {
        case "bear": return "🧸"
        case "crystal": return "💎"
        case "heart": return "💝"
        case "cap": return "🎩"
        case "cake": return "🎂"
        case "butterfly": return "🦋"
        case "rose": return "🌹"
        case "ring": return "💍"
        case "candle": return "🕯️"
        case "candy": return "🍭"
        case "guitar": return "🎸"
        default: return "🔮"
        }
    }
}

public struct AuraGramMarketListing: Codable {
    public let id: String
    public let seller: String
    public let offerId: String
    public let nft: AuraGramVisualNFT
    public var price: Int
    public let date: Double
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
    public var premiumUntil: Double?
    public var isPremium: Bool { self.premium && (self.premiumUntil.map { $0 > Date().timeIntervalSince1970 } ?? true) }
    public var redeemed: Set<String> = []
    public var history: [AuraGramWalletEntry] = []
}

/// A device-local, non-monetary economy. No Telegram Stars, invoices or real funds.
/// Aura rewards come from creator grants and promo codes; currency is not sold.
public enum AuraGramMarket {
    public static let creators: Set<String> = ["yuanqisup", "itz_yuanqi", "aurasnowy"]
    private static let key = "auragram.market.wallets.v1"
    private static let exchangeKey = "auragram.market.exchange.v2"
    private static let lock = NSLock()
    #if AURAGRAM_LEGACY_MARKET
    public static let offers: [AuraGramMarketOffer] = {
        let originals: [AuraGramMarketOffer] = [
        .init(id: "aurora", title: "Северное сияние", price: 35, symbol: "sparkles", color: "#5987FF", premium: false),
        .init(id: "crystal", title: "Ледяной кристалл", price: 60, symbol: "snowflake", color: "#22D3EE", premium: false),
        .init(id: "heart", title: "Aura Heart", price: 90, symbol: "heart.fill", color: "#F43F5E", premium: false),
        .init(id: "aura-premium", title: "Aura Premium", price: 150, symbol: "star.fill", color: "#9A67EA", premium: true)
        ]
        let collections: [(String, String, String, Int)] = [
            ("bear", "Aura Bear", "teddybear.fill", 45), ("cap", "Aura Cap", "crown.fill", 70),
            ("cake", "Aura Cake", "birthday.cake.fill", 25), ("butterfly", "Aura Butterfly", "butterfly.fill", 55),
            ("rose", "Aura Rose", "camera.macro", 40), ("ring", "Aura Ring", "circle.hexagongrid.fill", 120),
            ("candle", "Aura Candle", "flame.fill", 30), ("candy", "Aura Candy", "wand.and.stars", 20),
            ("guitar", "Aura Guitar", "guitars.fill", 85)
        ]
        var result = originals
        for (id, name, symbol, price) in collections {
            result.append(.init(id: id, title: name, price: price, symbol: symbol, color: "#7DA5FF", premium: false))
        }
        let base = result.filter { !$0.premium }
        for offer in base {
            for (model, multiplier, color) in [("original", 1, offer.color), ("gold", 3, "#F6CB68"), ("neon", 2, "#BE94FF")] {
                for background in 0..<3 {
                    for pattern in 0..<3 {
                        if model == "original" && background == 0 && pattern == 0 { continue }
                        result.append(.init(id: offer.id + ":" + model + ":bg\(background):pt\(pattern)", title: offer.title, price: offer.price * multiplier + background * 5 + pattern * 3, symbol: offer.symbol, color: color, premium: false))
                    }
                }
            }
        }
        return result
    }()

    #endif

    private struct Exchange: Codable {
        var wallets: [String: AuraGramWallet] = [:]
        var listings: [AuraGramMarketListing] = []
    }

    private static func identity(_ username: String?) -> String {
        let value = (username ?? AuraGramCosmetics.activeUsername).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return value.hasPrefix("@") ? String(value.dropFirst()) : value
    }

    private static func load() -> [String: AuraGramWallet] {
        return loadExchange().wallets
    }

    private static func loadExchange() -> Exchange {
        if let data = UserDefaults.standard.data(forKey: exchangeKey), let value = try? JSONDecoder().decode(Exchange.self, from: data) { return value }
        guard let data = UserDefaults.standard.data(forKey: key), let value = try? JSONDecoder().decode([String: AuraGramWallet].self, from: data) else { return Exchange() }
        return Exchange(wallets: value)
    }

    public static func wallet(for username: String? = nil) -> AuraGramWallet {
        lock.lock(); defer { lock.unlock() }
        return load()[identity(username)] ?? AuraGramWallet()
    }

    #if AURAGRAM_LEGACY_MARKET
    private static func mutate(_ username: String?, _ action: (inout AuraGramWallet) throws -> Void) throws {
        try mutateExchange { state in
            let id = identity(username)
            var wallet = state.wallets[id] ?? AuraGramWallet()
            try action(&wallet)
            wallet.history = Array(wallet.history.suffix(200))
            state.wallets[id] = wallet
        }
    }

    private static func mutateExchange(_ action: (inout Exchange) throws -> Void) throws {
        lock.lock()
        do {
            var state = loadExchange()
            try action(&state)
            let data = try JSONEncoder().encode(state)
            UserDefaults.standard.set(data, forKey: exchangeKey)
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
            guard wallet.balance >= offer.price else { throw error("Недостаточно Аура. Получи награду или активируй промокод.") }
            wallet.balance -= offer.price
            if offer.premium { wallet.premium = true } else {
                wallet.ownedNFTs[offer.id] = AuraGramVisualNFT(id: UUID().uuidString, name: offer.title, number: Int.random(in: 1000...999999), symbolName: offer.symbol, backdropHex: offer.backdropHex, accentHex: offer.color, rarity: offer.model + " · " + offer.pattern)
            }
            wallet.history.append(.init(id: UUID().uuidString, title: offer.title, amount: -offer.price, date: Date().timeIntervalSince1970))
        }
    }

    public static func listings() -> [AuraGramMarketListing] {
        lock.lock(); defer { lock.unlock() }
        return loadExchange().listings
    }

    public static func giftPremium(months: Int, to recipient: String, by username: String) throws {
        guard let price = [3: 150, 6: 250, 12: 400][months], !identity(recipient).isEmpty else { throw error("Выбери срок и получателя.") }
        try mutateExchange { state in
            let senderId = identity(username), recipientId = identity(recipient)
            var sender = state.wallets[senderId] ?? AuraGramWallet()
            guard sender.balance >= price else { throw error("Недостаточно Аура.") }
            sender.balance -= price
            var receiver = senderId == recipientId ? sender : (state.wallets[recipientId] ?? AuraGramWallet())
            let now = Date().timeIntervalSince1970
            let start = Date(timeIntervalSince1970: max(now, receiver.premiumUntil ?? now))
            receiver.premium = true
            receiver.premiumUntil = Calendar(identifier: .gregorian).date(byAdding: .month, value: months, to: start)?.timeIntervalSince1970
            let entry = AuraGramWalletEntry(id: UUID().uuidString, title: "Aura Premium · \(months) мес. для @\(recipientId)", amount: -price, date: now)
            if senderId == recipientId {
                receiver.history.append(entry)
            } else {
                sender.history.append(entry)
                receiver.history.append(.init(id: UUID().uuidString, title: "Aura Premium от @" + senderId, amount: 0, date: now))
                state.wallets[senderId] = sender
            }
            state.wallets[recipientId] = receiver
        }
    }

    #endif

    public static func managedNFTIds() -> Set<String> {
        lock.lock(); defer { lock.unlock() }
        return Set(load().values.flatMap { $0.ownedNFTs.values.map { $0.id } })
    }

    #if AURAGRAM_LEGACY_MARKET
    public static func offer(for nft: AuraGramVisualNFT) -> AuraGramMarketOffer? {
        let attributes = nft.rarity.components(separatedBy: " · ")
        return offers.first(where: { !$0.premium && $0.title == nft.name && $0.model == attributes.first && $0.backdropHex == nft.backdropHex && $0.pattern == attributes.last })
            ?? offers.first(where: { !$0.premium && $0.title == nft.name && $0.model == attributes.first })
    }

    public static func list(nftId: String, price: Int, by username: String) throws {
        guard (1...1_000_000).contains(price) else { throw error("Цена должна быть от 1 до 1 000 000 Аура.") }
        try mutateExchange { state in
            let seller = identity(username)
            guard let item = state.wallets[seller]?.ownedNFTs.first(where: { $0.value.id == nftId }) else { throw error("Предмет тебе не принадлежит.") }
            if let index = state.listings.firstIndex(where: { $0.nft.id == nftId }) {
                state.listings[index].price = price
            } else {
                // Preserve the original attributes when a previously resold item is listed again.
                let offerId = offer(for: item.value)?.id ?? item.key
                state.listings.append(.init(id: UUID().uuidString, seller: seller, offerId: offerId, nft: item.value, price: price, date: Date().timeIntervalSince1970))
            }
        }
    }

    public static func unlist(_ listingId: String, by username: String) throws {
        try mutateExchange { state in
            guard let index = state.listings.firstIndex(where: { $0.id == listingId }), state.listings[index].seller == identity(username) else { throw error("Объявление недоступно.") }
            state.listings.remove(at: index)
        }
    }

    public static func buyListing(_ listingId: String, for username: String) throws {
        try mutateExchange { state in
            let buyerId = identity(username)
            guard let index = state.listings.firstIndex(where: { $0.id == listingId }) else { throw error("Предмет уже продан или снят с продажи.") }
            let listing = state.listings[index]
            guard listing.seller != buyerId else { throw error("Это твой предмет.") }
            var buyer = state.wallets[buyerId] ?? AuraGramWallet()
            var seller = state.wallets[listing.seller] ?? AuraGramWallet()
            guard buyer.balance >= listing.price else { throw error("Недостаточно Аура.") }
            guard seller.balance <= 10_000_000 - listing.price,
                  let item = seller.ownedNFTs.first(where: { $0.value.id == listing.nft.id }) else { throw error("Продажа недоступна.") }
            buyer.balance -= listing.price
            seller.balance += listing.price
            seller.ownedNFTs.removeValue(forKey: item.key)
            buyer.ownedNFTs["resale-" + listing.nft.id] = listing.nft
            let date = Date().timeIntervalSince1970
            buyer.history.append(.init(id: UUID().uuidString, title: "Покупка " + listing.nft.name, amount: -listing.price, date: date))
            seller.history.append(.init(id: UUID().uuidString, title: "Продажа " + listing.nft.name, amount: listing.price, date: date))
            buyer.history = Array(buyer.history.suffix(200)); seller.history = Array(seller.history.suffix(200))
            state.wallets[buyerId] = buyer; state.wallets[listing.seller] = seller
            state.listings.remove(at: index)
        }
    }

    public static func transfer(nftId: String, to recipient: String, by username: String) throws {
        let senderId = identity(username), recipientId = identity(recipient)
        guard !recipientId.isEmpty, senderId != recipientId else { throw error("Укажи другой локальный профиль.") }
        try mutateExchange { state in
            var sender = state.wallets[senderId] ?? AuraGramWallet()
            var receiver = state.wallets[recipientId] ?? AuraGramWallet()
            guard let item = sender.ownedNFTs.first(where: { $0.value.id == nftId }) else { throw error("Предмет тебе не принадлежит.") }
            sender.ownedNFTs.removeValue(forKey: item.key)
            receiver.ownedNFTs["resale-" + nftId] = item.value
            let now = Date().timeIntervalSince1970
            sender.history.append(.init(id: UUID().uuidString, title: "Подарок @" + recipientId, amount: 0, date: now))
            receiver.history.append(.init(id: UUID().uuidString, title: item.value.name + " от @" + senderId, amount: 0, date: now))
            state.wallets[senderId] = sender; state.wallets[recipientId] = receiver
            state.listings.removeAll { $0.nft.id == nftId }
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
    #endif
}
