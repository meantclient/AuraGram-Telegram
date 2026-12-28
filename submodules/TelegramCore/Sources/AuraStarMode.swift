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

    public static let changed = Notification.Name("AuraGram.visualWalletChanged")
    public struct Purchase: Codable, Equatable {
        public let token: String
        public let title: String
        public let amount: Int64
        public let date: Int32
        public let payload: Data
        public fileprivate(set) var hidden: Bool? = nil
    }
    private struct Wallet: Codable {
        var balance: Int64 = 0
        var gifts: [Purchase] = []
        var finishes: Set<Int>?
        var card: [Int]?
    }
    private static let walletLock = NSLock()
    // Drawing the Stars header must not deserialize an entire gift collection each frame.
    private static var lastWallet: (account: Int64, value: Wallet)?
    private static func readWallet(_ id: Int64) -> Wallet? {
        guard id > 0 else { return nil }
        if let cached = lastWallet, cached.account == id { return cached.value }
        guard let data = UserDefaults.standard.data(forKey: key(id, "wallet")) else { return Wallet() }
        guard let value = try? JSONDecoder().decode(Wallet.self, from: data) else { return nil }
        lastWallet = (id, value)
        return value
    }
    private static func writeWallet(_ id: Int64, _ value: Wallet) -> Bool {
        guard let data = try? JSONEncoder().encode(value) else { return false }
        UserDefaults.standard.set(data, forKey: key(id, "wallet"))
        lastWallet = (id, value)
        DispatchQueue.main.async { NotificationCenter.default.post(name: changed, object: id) }
        return true
    }
    public static func balance(_ id: Int64) -> Int64 {
        walletLock.lock()
        defer { walletLock.unlock() }
        return readWallet(id)?.balance ?? 0
    }
    public static func purchases(_ id: Int64) -> [Purchase] {
        walletLock.lock()
        defer { walletLock.unlock() }
        return readWallet(id)?.gifts ?? []
    }
    public static func setBalance(_ id: Int64, amount: Int64, onlyIfNew: Bool = false) {
        walletLock.lock()
        defer { walletLock.unlock() }
        guard (0 ... 999_999_999).contains(amount), var wallet = readWallet(id) else { return }
        if onlyIfNew && UserDefaults.standard.object(forKey: key(id, "wallet")) != nil { return }
        wallet.balance = amount
        _ = writeWallet(id, wallet)
    }
    public static let prices: [[Int64]] = [[0, 100, 150, 200], [0, 50, 75, 120], [0, 80, 110, 150]]
    public static func card(_ id: Int64) -> [Int] {
        walletLock.lock()
        defer { walletLock.unlock() }
        if let card = readWallet(id)?.card, valid(card) { return card }
        return [0,0,0]
    }
    private static func valid(_ card: [Int]) -> Bool {
        card.count == prices.count && card.indices.allSatisfy { prices[$0].indices.contains(card[$0]) }
    }
    private static func cost(_ wallet: Wallet, _ card: [Int]) -> Int64 {
        card.indices.reduce(Int64(0)) { sum, row in
            sum + (wallet.finishes?.contains(row * 100 + card[row]) == true ? 0 : prices[row][card[row]])
        }
    }
    public static func quote(_ id: Int64, card: [Int]) -> Int64? {
        walletLock.lock()
        defer { walletLock.unlock() }
        guard !real(id), valid(card), let wallet = readWallet(id) else { return nil }
        return cost(wallet, card)
    }
    public static func craft(_ id: Int64, card: [Int], expected: Int64) -> PurchaseResult {
        walletLock.lock()
        defer { walletLock.unlock() }
        guard !real(id), valid(card), var wallet = readWallet(id), cost(wallet, card) == expected else { return .unavailable }
        guard wallet.balance >= expected else { return .insufficient }
        if wallet.card == card { return .duplicate }
        wallet.balance -= expected
        wallet.card = card
        wallet.finishes = (wallet.finishes ?? []).union(card.indices.map { $0 * 100 + card[$0] })
        return writeWallet(id, wallet) ? .added : .unavailable
    }
    public enum PurchaseResult { case added, duplicate, insufficient, unavailable, full }
    // A single write commits the debit and gift together. Never touch Telegram's StarsContext.
    public static func buy(_ id: Int64, token: String, title: String, amount: Int64, payload: Data) -> PurchaseResult {
        walletLock.lock()
        defer { walletLock.unlock() }
        guard !real(id), amount > 0, !token.isEmpty, !payload.isEmpty, payload.count <= 131072,
              var wallet = readWallet(id) else { return .unavailable }
        guard !wallet.gifts.contains(where: { $0.token == token }) else { return .duplicate }
        guard wallet.balance >= amount else { return .insufficient }
        guard wallet.gifts.count < 100 else { return .full }
        wallet.balance -= amount
        wallet.gifts.insert(Purchase(token: token, title: String(title.prefix(80)), amount: amount,
            date: Int32(clamping: Int64(Date().timeIntervalSince1970)), payload: payload), at: 0)
        return writeWallet(id, wallet) ? .added : .unavailable
    }
    @discardableResult
    public static func setVisible(_ id: Int64, token: String, visible: Bool) -> Bool {
        walletLock.lock()
        defer { walletLock.unlock() }
        guard var wallet = readWallet(id), let index = wallet.gifts.firstIndex(where: { $0.token == token }) else { return false }
        wallet.gifts[index].hidden = !visible
        return writeWallet(id, wallet)
    }
    public static func remove(_ id: Int64, token: String) {
        walletLock.lock()
        defer { walletLock.unlock() }
        guard var wallet = readWallet(id), let index = wallet.gifts.firstIndex(where: { $0.token == token }) else { return }
        wallet.gifts.remove(at: index)
        _ = writeWallet(id, wallet)
    }

    public static func real(_ id: Int64) -> Bool {
        id > 0 && UserDefaults.standard.bool(forKey: key(id, "pay"))
    }

    public static func setReal(_ id: Int64, _ value: Bool) {
        guard id > 0 else { return }
        walletLock.lock()
        UserDefaults.standard.set(value, forKey: key(id, "pay"))
        walletLock.unlock()
        DispatchQueue.main.async { NotificationCenter.default.post(name: changed, object: id) }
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
