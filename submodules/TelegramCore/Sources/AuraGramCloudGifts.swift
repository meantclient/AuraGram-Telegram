// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Security
import Postbox
import SwiftSignalKit
internal import TelegramApi

public extension StarGift.UniqueGift.Attribute {
    var auraChoice: (key: String, name: String)? {
        switch self {
        case let .model(name, file, _, _): return ("m:\(file.fileId.id)", name)
        case let .backdrop(name, id, _, _, _, _, _): return ("b:\(id)", name)
        case let .pattern(name, file, _): return ("p:\(file.fileId.id)", name)
        case .originalInfo: return nil
        }
    }
}

public struct AuraMember: Decodable, Equatable {
    public struct Recommendation: Decodable, Equatable {
        public let reason: String
        public let date: String
        public let by: String
    }
    public let recommendation: Recommendation?
    public let badges: [String]
    public let number: Int64
    public let mood: String?
}
public struct AuraDashboard: Decodable {
    public struct News: Decodable { public let id: Int64; public let title: String; public let posted: String }
    public struct Item: Decodable { public let id: Int64; public let name: String; public let featured: Bool }
    public let creator: Bool
    public let number: Int64
    public let since: String
    public let published: Bool
    public let mood: String?
    public let badges: [String]
    public let news: [News]
    public let features: [String: Bool]
    public let collections: [String]
    public let stats: [String: Int]?
    public let shelf: [Item]
}

public struct AuraGramCloudGrant: Codable, Equatable {
    public let id: Int64
    public let recipient_id: Int64
    public let template_slug: String
    public let display_number: Int32
    public let variants: [String]?
    public let created_at: Int32
    public let visible: Bool
    public let featured: Bool?
    public let collection_name: String?
}

public struct AuraGramIssuedGift: Decodable {
    public let id: Int64
    public let recipient_id: Int64
    public let template_slug: String
    public let display_number: Int32
    public let variants: [String]?
    public let collection_name: String?
}

private final class AuraGramCloudRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// Shared AuraGram grants are kept separate from Telegram's ownership and payment APIs.
public struct AuraGramProfileStyle: Codable, Equatable {
    public var badge: String?
    public var frame: String?
    public var gradient: String?
    public var particles: String?
    public var title: String?
    public var stars: Int?
    public var premium = false
    public var nft: String?

    public init() {}
}

public struct AuraSharedStreak: Decodable, Equatable {
    public enum State: String, Decodable { case inactive, pending, active }
    public enum Outfit: String, Decodable { case ember, cap, cosmic }
    public enum Action {
        case consent, revoke, checkIn, restore
        case outfit(Outfit)

        fileprivate var payload: [String: String] {
            switch self {
            case .consent: return ["action": "consent"]
            case .revoke: return ["action": "revoke"]
            case .checkIn: return ["action": "check_in"]
            case .restore: return ["action": "restore"]
            case let .outfit(value): return ["action": "outfit", "outfit": value.rawValue]
            }
        }
    }

    public let state: State
    public let streak: Int?
    public let restoreDays: Int?
    public let checkedInToday: Bool?
    public let outfit: Outfit?
    public let unlockedOutfits: [Outfit]?

    private enum CodingKeys: String, CodingKey {
        case state, streak, outfit
        case restoreDays = "restore_days"
        case checkedInToday = "checked_in_today"
        case unlockedOutfits = "unlocked_outfits"
    }
}

public enum AuraGramCloudGifts {
    /// An explicitly requested operation for one private chat, scoped to this account's AuraGram session.
    @discardableResult public static func sharedStreak(account: Account, peer: TelegramUser, action: AuraSharedStreak.Action? = nil, completion: @escaping (Result<AuraSharedStreak, Error>) -> Void) -> URLSessionDataTask? {
        let accountId = account.peerId.id._internalGetInt64Value()
        let otherId = peer.id.id._internalGetInt64Value()
        guard peer.id.namespace == Namespaces.Peer.CloudUser, peer.id != account.peerId,
              !peer.isDeleted, peer.botInfo == nil, otherId > 0 else {
            DispatchQueue.main.async { completion(.failure(self.error("Общая серия недоступна для этого чата."))) }
            return nil
        }
        guard let token = self.token(accountId), !token.isEmpty else {
            DispatchQueue.main.async { completion(.failure(self.error("Войдите в AuraGram, чтобы открыть общую серию.", code: 401))) }
            return nil
        }
        return self.request(path: "v1/streak/\(otherId)", method: action == nil ? "GET" : "POST", body: action.map { $0.payload as [String: Any] }, token: token) { result in
            guard self.token(accountId) == token else {
                completion(.failure(self.error("Сеанс AuraGram изменился.", code: 401)))
                return
            }
            completion(result.flatMap { data in
                Result {
                    let value = try JSONDecoder().decode(AuraSharedStreak.self, from: data)
                    if value.state == .active {
                        guard let streak = value.streak, streak >= 0, value.checkedInToday != nil,
                              let outfit = value.outfit, value.unlockedOutfits?.contains(outfit) == true else {
                            throw self.error("Некорректный ответ общей серии.")
                        }
                    }
                    return value
                }
            })
        }
    }

    // Delivery can finish after the chat controller disappears. Only a pair that
    // has opted in on this device is eligible. No message content is retained.
    public static let streakDelivered = Notification.Name("AuraGramConfirmedStreak")
    public static let streakDisconnected = Notification.Name("AuraGramStreakDisconnected")
    private static var pendingDays: [String: Int] = [:] // main queue only

    static func completedSend(account: PeerId, event: PeerPendingMessageDelivered) {
        let peer = event.id.peerId
        guard peer.namespace == Namespaces.Peer.CloudUser, peer != account,
              event.id.namespace == Namespaces.Message.Cloud, event.id.id > 0,
              !event.isPendingProcessing else { return }
        let key = "AuraGram.streakPet.\(account.toInt64()).\(peer.toInt64())"
        guard UserDefaults.standard.bool(forKey: key + ".shared") else { return }
        let accountId = account.id._internalGetInt64Value()
        let otherId = peer.id._internalGetInt64Value()
        let day = Int(floor(Date().timeIntervalSince1970 / 86400))
        DispatchQueue.main.async {
            guard let token = self.token(accountId), !token.isEmpty else { return }
            self.reportDay(key: key, day: day, accountId: accountId, otherId: otherId, token: token, retry: true)
        }
    }

    private static func reportDay(key: String, day: Int, accountId: Int64, otherId: Int64, token: String, retry: Bool) {
        let defaults = UserDefaults.standard
        guard Int(floor(Date().timeIntervalSince1970 / 86400)) == day,
              defaults.bool(forKey: key + ".shared"), defaults.integer(forKey: key + ".day") != day,
              pendingDays[key] == nil, self.token(accountId) == token else { return }
        pendingDays[key] = day
        _ = self.request(path: "v1/streak/\(otherId)", method: "POST", body: ["action": "check_in"], token: token) { result in
            self.pendingDays.removeValue(forKey: key)
            guard defaults.bool(forKey: key + ".shared"), self.token(accountId) == token,
                  Int(floor(Date().timeIntervalSince1970 / 86400)) == day else { return }
            switch result {
            case let .success(data):
                guard let state = try? JSONDecoder().decode(AuraSharedStreak.self, from: data),
                      state.state == .active, state.checkedInToday == true,
                      let count = state.streak, count >= 0, let outfit = state.outfit,
                      state.unlockedOutfits?.contains(outfit) == true else { return }
                defaults.set(day, forKey: key + ".day")
                NotificationCenter.default.post(name: self.streakDelivered, object: key, userInfo: ["state":state, "day":day])
            case let .failure(error):
                let code = (error as NSError).code
                guard retry, code < 0 || code >= 500 else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
                    self.reportDay(key: key, day: day, accountId: accountId, otherId: otherId, token: token, retry: false)
                }
            }
        }
    }

    // The menu is visible only after a successful role check for this exact login.
    private static let creatorSessions = Atomic<[Int64: String]>(value: [:])
    public static func hasCreatorSession(_ account: Int64) -> Bool {
        guard let current = token(account), !current.isEmpty else { return false }
        return creatorSessions.with { $0[account] == current }
    }

    private static let members = Atomic<[String: AuraMember]>(value: [:])
    public static func member(account: Account, peerId: EnginePeer.Id) -> AuraMember? {
        return self.members.with { $0[self.cacheKey(account: account, peerId: peerId)] }
    }

    @discardableResult public static func dashboard(_ accountId: Int64, completion: @escaping (Result<AuraDashboard, Error>) -> Void) -> URLSessionDataTask? {
        let session = self.token(accountId)
        return self.request(path: "v1/dashboard", token: session) { result in
            guard session == self.token(accountId) else { completion(.failure(self.error("Сменился аккаунт."))); return }
            let decoded = result.flatMap { data in Result { try JSONDecoder().decode(AuraDashboard.self, from: data) } }
            if case let .success(board) = decoded {
                _ = self.creatorSessions.modify { current in
                    var next = current
                    next[accountId] = board.creator ? session : nil
                    return next
                }
            }
            completion(decoded)
        }
    }

    public static func edit(_ accountId: Int64, _ values: [String: Any], completion: @escaping (Result<Void, Error>) -> Void) {
        self.request(path: "v1/dashboard", method: "POST", body: values, token: self.token(accountId)) { result in
            if case .success = result { NotificationCenter.default.post(name: self.changed, object: nil) }
            completion(result.map { _ in () })
        }
    }

    public static let changed = Notification.Name("AuraGramCloudGiftsChanged")
    public static let botUsername = "auraloginbot"
    public static let serverURL = "https://swhirqzalxugltqmsxey.supabase.co/functions/v1/auragram"
    public static let styleChanged = Notification.Name("AuraGramProfileStyleChanged")
    private static let styles = Atomic<[String: AuraGramProfileStyle]>(value: [:])
    private static let cache = Atomic<[String: [ProfileGiftsContext.State.StarGift]]>(value: [:])
    private static let redirectDelegate = AuraGramCloudRedirectDelegate()
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 25
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        return URLSession(configuration: configuration, delegate: redirectDelegate, delegateQueue: nil)
    }()

    public static func style(account: Account, peerId: EnginePeer.Id) -> AuraGramProfileStyle? {
        return self.styles.with { $0[self.cacheKey(account: account, peerId: peerId)] }
    }

    private static func clearStyles(accountId: Int64) {
        let prefix = "\(self.serverURL)/\(accountId)/"
        _ = self.members.modify { $0.filter { !$0.key.hasPrefix(prefix) } }
        _ = self.styles.modify { $0.filter { !$0.key.hasPrefix(prefix) } }
        NotificationCenter.default.post(name: self.styleChanged, object: nil)
    }

    public static func publish(_ style: AuraGramProfileStyle?, accountId: Int64, completion: @escaping (Result<Void, Error>) -> Void) {
        let payload: Any
        do {
            if let style {
                payload = try JSONSerialization.jsonObject(with: JSONEncoder().encode(style))
            } else {
                payload = NSNull()
            }
        } catch { completion(.failure(error)); return }
        self.request(path: "v1/me/style", method: "POST", body: ["style": payload], token: self.token(accountId)) { result in
            if case .success = result { NotificationCenter.default.post(name: self.changed, object: nil) }
            completion(result.map { _ in () })
        }
    }

    private static func keychainQuery(_ accountId: Int64) -> [String: Any] {
        return [kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: "fun.auragram.cloud",
                kSecAttrAccount as String: "\(self.serverURL)/\(accountId)"]
    }

    private static func token(_ accountId: Int64) -> String? {
        var query = self.keychainQuery(accountId)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func storeToken(_ value: String, accountId: Int64) throws {
        let query = self.keychainQuery(accountId)
        let values: [String: Any] = [kSecValueData as String: Data(value.utf8)]
        let update = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if update == errSecItemNotFound {
            var insertion = query
            insertion[kSecValueData as String] = Data(value.utf8)
            insertion[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            guard SecItemAdd(insertion as CFDictionary, nil) == errSecSuccess else { throw self.error("Не удалось сохранить вход в Keychain.") }
        } else if update != errSecSuccess { throw self.error("Не удалось сохранить вход в Keychain.") }
    }

    public static func isConnected(accountId: Int64) -> Bool { !self.serverURL.isEmpty && self.token(accountId) != nil }

    public static func disconnect(accountId: Int64) {
        if let token = self.token(accountId) {
            _ = self.request(path: "v1/logout", method: "POST", body: [:], token: token, completion: { _ in })
        }
        _ = self.creatorSessions.modify { map in map.filter { $0.key != accountId } }
        SecItemDelete(self.keychainQuery(accountId) as CFDictionary)
        let prefix = "AuraGram.streakPet.\(PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(accountId)).toInt64())."
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) && (key.hasSuffix(".shared") || key.hasSuffix(".day") || key.contains(".reminder")) {
            defaults.removeObject(forKey: key)
        }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: self.streakDisconnected, object: prefix)
        }
        self.clearStyles(accountId: accountId)
        _ = self.cache.modify { _ in [:] }
        NotificationCenter.default.post(name: self.changed, object: nil)
    }

    private static func error(_ message: String, code: Int = 0) -> NSError {
        NSError(domain: "AuraGramCloud", code: code, userInfo: [NSLocalizedDescriptionKey: message])
    }

    @discardableResult private static func request(path: String, method: String = "GET", body: [String: Any]? = nil, token: String? = nil, before: Int64? = nil, completion: @escaping (Result<Data, Error>) -> Void) -> URLSessionDataTask? {
        guard let base = URL(string: self.serverURL), base.scheme == "https", base.host != nil else {
            DispatchQueue.main.async { completion(.failure(self.error("Сначала укажи адрес сервера AuraGram."))) }
            return nil
        }
        let endpoint = base.appendingPathComponent(path)
        var url = endpoint
        if let before, var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) {
            components.queryItems = [URLQueryItem(name: "before", value: String(before))]
            url = components.url ?? endpoint
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if let body {
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let task = self.session.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                if let error { completion(.failure(error)); return }
                guard let response = response as? HTTPURLResponse, let data, data.count <= 512 * 1024 else {
                    completion(.failure(self.error("Некорректный ответ сервера."))); return
                }
                guard (200..<300).contains(response.statusCode) else {
                    let value = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
                    completion(.failure(self.error(value?["error"] as? String ?? "Сервер отклонил запрос.", code: response.statusCode))); return
                }
                completion(.success(data))
            }
        }
        task.resume()
        return task
    }

    private static func recordRole(_ creator: Bool, account: Int64, session: String) {
        guard token(account) == session else { return }
        _ = creatorSessions.modify { current in
            var next = current
            next[account] = creator ? session : nil
            return next
        }
    }

    public static func authenticate(initData: String, accountId: Int64, completion: @escaping (Result<Bool, Error>) -> Void) {
        let endpoint = self.serverURL
        self.request(path: "v1/auth/telegram", method: "POST", body: ["init_data": initData, "expected_user_id": accountId]) { result in
            do {
                guard self.serverURL == endpoint else { throw self.error("Адрес сервера изменился. Повтори вход.") }
                let data = try result.get()
                guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let token = object["token"] as? String, token.count >= 32,
                      (object["user_id"] as? NSNumber)?.int64Value == accountId else { throw self.error("Не удалось подтвердить аккаунт.") }
                try self.storeToken(token, accountId: accountId)
                self.recordRole(object["is_creator"] as? Bool ?? false, account: accountId, session: token)
                NotificationCenter.default.post(name: self.changed, object: nil)
                completion(.success(object["is_creator"] as? Bool ?? false))
            } catch { completion(.failure(error)) }
        }
    }

    public static func checkRole(accountId: Int64, completion: @escaping (Result<Bool, Error>) -> Void) {
        guard let session = self.token(accountId) else { completion(.failure(self.error("Подтверди аккаунт."))); return }
        self.request(path: "v1/me", token: session) { result in
            guard self.token(accountId) == session else { completion(.failure(self.error("Аккаунт изменился."))); return }
            completion(result.flatMap { data in
                guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], (object["id"] as? NSNumber)?.int64Value == accountId else { return .failure(self.error("Некорректный ответ сервера.")) }
                self.recordRole(object["is_creator"] as? Bool ?? false, account: accountId, session: session)
                return .success(object["is_creator"] as? Bool ?? false)
            })
        }
    }

    @discardableResult public static func issued(accountId: Int64, before: Int64?, completion: @escaping (Result<[AuraGramIssuedGift], Error>) -> Void) -> URLSessionDataTask? {
        guard hasCreatorSession(accountId) else { completion(.failure(self.error("Только для создателей."))); return nil }
        struct Page: Decodable { let items: [AuraGramIssuedGift] }
        return self.request(path: "v1/creator/grants", token: self.token(accountId), before: before) { result in
            completion(result.flatMap { data in Result { try JSONDecoder().decode(Page.self, from: data).items } })
        }
    }

    public static func issue(accountId: Int64, requestKey: String, recipientId: Int64, templateSlug: String, number: Int32, variants: [String]?, collection: String? = nil, completion: @escaping (Result<AuraGramCloudGrant, Error>) -> Void) {
        guard hasCreatorSession(accountId) else { completion(.failure(self.error("Только для создателей."))); return  }
        var body: [String: Any] = ["recipient_id": recipientId, "template_slug": templateSlug, "display_number": number, "request_key": requestKey]
        if let collection { body["collection"] = collection }
        if let variants { body["variants"] = variants }
        self.request(path: "v1/creator/grants", method: "POST", body: body, token: self.token(accountId)) { result in
            let decoded = result.flatMap { data in Result { try JSONDecoder().decode(AuraGramCloudGrant.self, from: data) } }
            if case .success = decoded { NotificationCenter.default.post(name: self.changed, object: nil) }
            completion(decoded)
        }
    }

    public static func isAura(_ gift: ProfileGiftsContext.State.StarGift) -> Bool { self.isVisual(gift.gift) }

    public static func isVisual(_ gift: StarGift?) -> Bool {
        if case let .generic(item)? = gift { return (-8_300_000_000_000_000 ... -8_200_000_000_000_000).contains(item.id) }
        guard case let .unique(item)? = gift, item.id < 0 else { return false }
        return item.slug == "AuraGram-\(item.id - Int64.min)"
    }

    public static func update(accountId: Int64, grantId: Int64, visibility: Bool?, completion: @escaping (Result<Void, Error>) -> Void) {
        if (8_200_000_000_000_000 ... 8_300_000_000_000_000).contains(grantId) {
            guard let visibility, let item = AuraStarMode.purchases(accountId).first(where: {
                guard let gift = try? JSONDecoder().decode(StarGift.self, from: $0.payload),
                      case let .unique(gift) = gift else { return false }
                return gift.id == Int64.min + grantId
            }), AuraStarMode.setVisible(accountId, token: item.token, visible: visibility) else {
                completion(.failure(self.error("Подарок не найден на устройстве.")))
                return
            }
            completion(.success(()))
            return
        }
        let action = visibility == nil ? "revoke" : "visibility"
        let body: [String: Any] = visibility.map { ["visible": $0] } ?? [:]
        self.request(path: "v1/gifts/\(grantId)/\(action)", method: "POST", body: body, token: self.token(accountId)) { result in
            if case .success = result {
                _ = self.cache.swap([:])
                NotificationCenter.default.post(name: self.changed, object: nil)
            }
            completion(result.map { _ in () })
        }
    }

    public static func purchase(account: Account, gift: StarGift, amount: Int64) -> AuraStarMode.PurchaseResult {
        guard !isVisual(gift) else { return .unavailable }
        let serial = Int64.random(in: 8_200_000_000_000_000 ... 8_300_000_000_000_000)
        let token: String
        let title: String
        let copy: StarGift
        switch gift {
        case let .generic(value):
            token = "standard-\(serial)"
            title = value.title ?? "Подарок"
            copy = .generic(StarGift.Gift(id: -serial, title: value.title, file: value.file, price: value.price, convertStars: 0,
                availability: value.availability, soldOut: nil, flags: [], upgradeStars: nil, releasedBy: nil, perUserLimit: nil,
                lockedUntilDate: nil, auctionSlug: nil, auctionGiftsPerRound: nil, auctionStartDate: nil, upgradeVariantsCount: nil, background: value.background))
        case let .unique(value):
            token = "collectible-\(value.id)"
            title = "\(value.title) #\(value.number)"
            copy = .unique(StarGift.UniqueGift(id: Int64.min + serial, giftId: value.giftId, title: value.title,
                number: value.number, slug: "AuraGram-\(serial)", owner: .peerId(account.peerId),
                attributes: value.attributes.filter { $0.auraChoice != nil }, availability: value.availability, giftAddress: nil,
                resellAmounts: nil, resellForTonOnly: false, releasedBy: nil, valueAmount: nil, valueCurrency: nil,
                valueUsdAmount: nil, flags: [], themePeerId: nil, peerColor: nil, hostPeerId: nil, minOfferStars: nil, craftChancePermille: nil))
        }
        guard let data = try? JSONEncoder().encode(copy), let decoded = try? JSONDecoder().decode(StarGift.self, from: data),
              isVisual(decoded) else { return .unavailable }
        return AuraStarMode.buy(account.peerId.id._internalGetInt64Value(), token: token, title: title, amount: amount, payload: data)
    }

    private static func purchasedItems(account: Account, peerId: EnginePeer.Id) -> [ProfileGiftsContext.State.StarGift] {
        guard peerId == account.peerId else { return [] }
        return AuraStarMode.purchases(peerId.id._internalGetInt64Value()).compactMap { purchase in
            guard let gift = try? JSONDecoder().decode(StarGift.self, from: purchase.payload), isVisual(gift) else { return nil }
            var number: Int32?
            if case let .unique(unique) = gift { number = unique.number }
            return ProfileGiftsContext.State.StarGift(gift: gift, reference: nil, fromPeer: nil, date: purchase.date,
                text: nil, entities: nil, nameHidden: false, savedToProfile: purchase.hidden != true, pinnedToTop: false, convertStars: nil,
                canUpgrade: false, canExportDate: nil, upgradeStars: nil, transferStars: nil, canTransferDate: nil,
                canResaleDate: nil, collectionIds: nil, prepaidUpgradeHash: nil, upgradeSeparate: false,
                dropOriginalDetailsStars: nil, number: number, isRefunded: false, canCraftAt: nil)
        }
    }

    public static func cachedItems(account: Account, peerId: EnginePeer.Id) -> [ProfileGiftsContext.State.StarGift] {
        return purchasedItems(account: account, peerId: peerId) + cloudItems(account: account, peerId: peerId)
    }

    private static func cloudItems(account: Account, peerId: EnginePeer.Id) -> [ProfileGiftsContext.State.StarGift] {
        guard self.isConnected(accountId: account.peerId.id._internalGetInt64Value()) else { return [] }
        return self.cache.with { $0[self.cacheKey(account: account, peerId: peerId)] ?? [] }
    }

    private static func cacheKey(account: Account, peerId: EnginePeer.Id) -> String { "\(self.serverURL)/\(account.peerId.toInt64())/\(peerId.toInt64())" }

    public static func items(account: Account, peerId: EnginePeer.Id) -> Signal<[ProfileGiftsContext.State.StarGift], NoError> {
        guard peerId.namespace == Namespaces.Peer.CloudUser else { return .single([]) }
        return Signal<[ProfileGiftsContext.State.StarGift], NoError> { subscriber in
            // The profile header, pane availability, grid and pager share one refresh.
            let key = "\(ObjectIdentifier(account))/\(peerId.toInt64())"
            let stream: ProfileStream
            if let existing = self.streams[key] {
                stream = existing
            } else {
                stream = ProfileStream()
                self.streams[key] = stream
                let cloud = self.poll(account: account, peerId: peerId) |> distinctUntilChanged
                if peerId == account.peerId {
                    let local = Signal<[ProfileGiftsContext.State.StarGift], NoError> { sink in
                        let observer = NotificationCenter.default.addObserver(forName: AuraStarMode.changed, object: nil, queue: .main) { _ in
                            sink.putNext(self.purchasedItems(account: account, peerId: peerId))
                        }
                        sink.putNext(self.purchasedItems(account: account, peerId: peerId))
                        return ActionDisposable { NotificationCenter.default.removeObserver(observer) }
                    }
                    stream.values.set(combineLatest(local, cloud) |> map { localItems, remoteItems in localItems + remoteItems } |> distinctUntilChanged)
                } else {
                    stream.values.set(cloud)
                }
            }
            stream.references += 1
            let subscription = stream.values.get().start(next: { subscriber.putNext($0) })
            return ActionDisposable {
                subscription.dispose()
                Queue.mainQueue().async {
                    stream.references -= 1
                    if stream.references == 0 { self.streams.removeValue(forKey: key) }
                }
            }
        } |> runOn(.mainQueue())
    }

    private final class ProfileStream {
        var references = 0
        let values = Promise<[ProfileGiftsContext.State.StarGift]>()
    }
    // Access restricted to the main queue.
    private static var streams: [String: ProfileStream] = [:]

    // Read one public example to get a real slug, even if #1 is unavailable.
    public static func example(account: Account, giftId: Int64) -> Signal<StarGift.UniqueGift?, NoError> {
        return account.network.request(Api.functions.payments.getResaleStarGifts(flags: 0, attributesHash: nil, giftId: giftId, attributes: nil, offset: "", limit: 1))
        |> map { response -> StarGift.UniqueGift? in
            switch response {
            case let .resaleStarGifts(page):
                guard let first = page.gifts.first, case let .unique(gift)? = StarGift(apiStarGift: first), gift.giftId == giftId else { return nil }
                return gift
            }
        }
        |> `catch` { _ in .single(nil) }
    }

    private static func resolveDesigns(account: Account, grants: [AuraGramCloudGrant], templates: [String: StarGift.UniqueGift]) -> Signal<[Int64: StarGift.UniqueGift], NoError> {
        typealias Gift = StarGift.UniqueGift
        var base: [Int64: Gift] = [:]
        var pending: [Int64: [AuraGramCloudGrant]] = [:]
        for grant in grants {
            guard let gift = templates[grant.template_slug] else { continue }
            if grant.variants?.count == 3 {
                pending[gift.giftId, default: []].append(grant)
            } else {
                base[grant.id] = gift
            }
        }
        let groups = pending
        func load(_ ids: ArraySlice<Int64>, _ ready: [Int64: Gift]) -> Signal<[Int64: Gift], NoError> {
            let current: Signal<[Int64: Gift], NoError> = .single(ready)
            guard !ids.isEmpty else { return current }
            let batch = ids.prefix(4)
            let signals = batch.map { id in
                _internal_getStarGiftUpgradeAttributes(account: account, giftId: id)
                |> take(1)
                |> timeout(10.0, queue: .mainQueue(), alternate: .single(nil))
            }
            return current |> then(combineLatest(signals) |> mapToSignal { lists -> Signal<[Int64: Gift], NoError> in
                var next = ready
                for (id, list) in zip(batch, lists) {
                    var choices: [String: Gift.Attribute] = [:]
                    for item in list ?? [] {
                        if let choice = item.auraChoice { choices[choice.key] = item }
                    }
                    for grant in groups[id] ?? [] {
                        guard let template = templates[grant.template_slug], let keys = grant.variants else { continue }
                        let selected = keys.compactMap { key in choices[key] ?? template.attributes.first(where: { $0.auraChoice?.key == key }) }
                        if selected.count == 3 { next[grant.id] = template.withAttributes(selected) }
                    }
                }
                return load(ids.dropFirst(batch.count), next)
            })
        }
        return load(Array(groups.keys)[...], base)
    }

    private static func resolveTemplates(account: Account, slugs: [String]) -> Signal<[String: StarGift.UniqueGift], NoError> {
        // Read cached models first. Emit each batch instead of blocking the entire grid.
        func load(_ pending: ArraySlice<String>, _ ready: [String: StarGift.UniqueGift]) -> Signal<[String: StarGift.UniqueGift], NoError> {
            let current: Signal<[String: StarGift.UniqueGift], NoError> = .single(ready)
            guard !pending.isEmpty else { return current }
            let batch = pending.prefix(4)
            let signals = batch.map { slug -> Signal<StarGift.UniqueGift?, NoError> in
                return (_internal_getUniqueStarGift(account: account, slug: slug) |> map(Optional.init))
                |> `catch` { _ in .single(nil) }
                |> timeout(10.0, queue: .mainQueue(), alternate: .single(nil))
            }
            return current |> then(combineLatest(signals) |> mapToSignal { templates -> Signal<[String: StarGift.UniqueGift], NoError> in
                var next = ready
                for (slug, template) in zip(batch, templates) { next[slug] = template }
                return load(pending.dropFirst(batch.count), next)
            })
        }
        let cached = slugs.map { _internal_cachedUniqueStarGift(account: account, slug: $0) }
        return combineLatest(cached) |> mapToSignal { values -> Signal<[String: StarGift.UniqueGift], NoError> in
            var ready: [String: StarGift.UniqueGift] = [:]
            for (slug, gift) in zip(slugs, values) { ready[slug] = gift }
            return load(slugs.filter { ready[$0] == nil }[...], ready)
        }
    }

    private static func poll(account: Account, peerId: EnginePeer.Id) -> Signal<[ProfileGiftsContext.State.StarGift], NoError> {
        return Signal { subscriber in
            let disposed = Atomic<Bool>(value: false)
            let resolve = MetaDisposable()
            var task: URLSessionDataTask?
            var resolving = false
            var generation = 0
            func refresh(canRetry: Bool = true) {
                guard !disposed.with({ $0 }) else { return }
                generation += 1
                let current = generation
                resolving = false
                resolve.set(nil)
                task?.cancel()
                let accountId = account.peerId.id._internalGetInt64Value()
                guard !self.serverURL.isEmpty, let token = self.token(accountId) else { subscriber.putNext([]); return }
                let endpoint = self.serverURL
                let key = self.cacheKey(account: account, peerId: peerId)
                resolving = true
                task = self.request(path: "v1/profiles/\(peerId.id._internalGetInt64Value())/gifts", token: token) { result in
                    guard generation == current, !disposed.with({ $0 }), self.serverURL == endpoint, self.token(accountId) == token else { return }
                    resolving = false
                    switch result {
                    case let .failure(error):
                        if (error as NSError).domain == "AuraGramCloud" && (error as NSError).code == 401 {
                            SecItemDelete(self.keychainQuery(accountId) as CFDictionary)
                            self.clearStyles(accountId: accountId)
                            _ = self.cache.swap([:])
                            NotificationCenter.default.post(name: self.changed, object: nil)
                        } else if canRetry && ((error as NSError).domain == NSURLErrorDomain || (500 ... 599).contains((error as NSError).code)) {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                guard generation == current, !disposed.with({ $0 }), self.token(accountId) == token else { return }
                                refresh(canRetry: false)
                            }
                        }
                    case let .success(data):
                        struct Response: Decodable {
                            let member: AuraMember?
                            let showcase: Bool?
                            let gifts: [AuraGramCloudGrant]
                            let style: AuraGramProfileStyle?
                        }
                        guard let response = try? JSONDecoder().decode(Response.self, from: data), response.gifts.count <= 100 else { return }
                        if self.styles.with({ $0[key] }) != response.style || self.members.with({ $0[key] }) != response.member {
                            _ = self.members.modify { values in
                                var updated = values
                                if updated.count >= 200 { updated.removeAll() }
                                updated[key] = response.member
                                return updated
                            }
                            _ = self.styles.modify { values in
                                var values = values
                                values[key] = response.style
                                return values
                            }
                            NotificationCenter.default.post(name: self.styleChanged, object: nil)
                        }
                        let grants = response.gifts.filter { $0.id > 0 && $0.display_number > 0 && $0.created_at >= 0 && $0.template_slug.count <= 100 && $0.recipient_id == peerId.id._internalGetInt64Value() }
                        if grants.isEmpty {
                            _ = self.cache.modify { value in var value = value; value.removeValue(forKey: key); return value }
                            subscriber.putNext([]); return
                        }
                        var seen = Set<String>()
                        let slugs = grants.map { $0.template_slug }.filter { seen.insert($0).inserted }
                        let previous = self.cache.with { $0[key] ?? [] }
                        resolving = true
                        resolve.set((self.resolveTemplates(account: account, slugs: slugs)
                        |> mapToSignal { self.resolveDesigns(account: account, grants: grants, templates: $0) }
                        |> deliverOnMainQueue).start(next: { templates in
                            guard generation == current, !disposed.with({ $0 }), self.serverURL == endpoint, self.token(accountId) == token else { return }
                            let items = grants.compactMap { grant -> ProfileGiftsContext.State.StarGift? in
                                guard let template = templates[grant.id] else {
                                    return previous.first { value in
                                        guard case let .unique(gift) = value.gift else { return false }
                                        return gift.id == Int64.min + grant.id && value.savedToProfile == grant.visible
                                    }
                                }
                                return self.makeItem(grant: grant, template: template, peerId: peerId, showcase: response.showcase ?? false)
                            }
                            _ = self.cache.modify { value in
                                var value = value
                                if value.count > 100 { value.removeAll() }
                                value[key] = items; return value
                            }
                            subscriber.putNext(items)
                        }, completed: {
                            if generation == current { resolving = false }
                        }))
                    }
                }
            }
            subscriber.putNext(self.cloudItems(account: account, peerId: peerId))
            let observer = NotificationCenter.default.addObserver(forName: self.changed, object: nil, queue: .main) { _ in refresh() }
            let timer = SwiftSignalKit.Timer(timeout: 60, repeat: true, completion: { if !resolving { refresh() } }, queue: .mainQueue())
            timer.start(); refresh()
            return ActionDisposable {
                _ = disposed.modify { _ in true }
                task?.cancel(); resolve.dispose(); timer.invalidate()
                NotificationCenter.default.removeObserver(observer)
            }
        } |> runOn(.mainQueue())
    }

    private static func makeItem(grant: AuraGramCloudGrant, template: StarGift.UniqueGift, peerId: EnginePeer.Id, showcase: Bool) -> ProfileGiftsContext.State.StarGift {
        let gift = StarGift.UniqueGift(id: Int64.min + grant.id, giftId: template.giftId, title: grant.collection_name ?? template.title,
            number: grant.display_number, slug: "AuraGram-\(grant.id)", owner: .peerId(peerId),
            attributes: template.attributes.filter {
                if case .originalInfo = $0 { return false }
                return true
            }, availability: template.availability, giftAddress: nil,
            resellAmounts: nil, resellForTonOnly: false, releasedBy: nil, valueAmount: nil,
            valueCurrency: nil, valueUsdAmount: nil, flags: [], themePeerId: nil, peerColor: nil,
            hostPeerId: nil, minOfferStars: nil, craftChancePermille: nil)
        return ProfileGiftsContext.State.StarGift(gift: .unique(gift), reference: nil, fromPeer: nil,
            date: grant.created_at, text: nil, entities: nil, nameHidden: false,
            savedToProfile: grant.visible, pinnedToTop: showcase && grant.visible && grant.featured == true, convertStars: nil, canUpgrade: false,
            canExportDate: nil, upgradeStars: nil, transferStars: nil, canTransferDate: nil,
            canResaleDate: nil, collectionIds: nil, prepaidUpgradeHash: nil, upgradeSeparate: false,
            dropOriginalDetailsStars: nil, number: grant.display_number, isRefunded: false, canCraftAt: nil)
    }

    public static func merge(_ native: ProfileGiftsContext.State, items: [ProfileGiftsContext.State.StarGift]) -> ProfileGiftsContext.State {
        guard !items.isEmpty else { return native }
        var value = native
        let selected = items.filter { item in
            guard !native.filter.contains(.onTonSale), native.filter.contains(item.savedToProfile ? .displayed : .hidden) else { return false }
            switch item.gift {
            case .unique: return native.filter.contains(.unique)
            case let .generic(gift): return native.filter.contains(gift.availability == nil ? .unlimited : .limitedNonUpgradable)
            }
        }
        value.gifts = native.gifts + items
        value.filteredGifts = native.filteredGifts + selected
        if native.sorting == .date {
            func ordered(_ lhs: ProfileGiftsContext.State.StarGift, _ rhs: ProfileGiftsContext.State.StarGift) -> Bool {
                if lhs.pinnedToTop || rhs.pinnedToTop { return lhs.pinnedToTop && !rhs.pinnedToTop }
                return lhs.date > rhs.date
            }
            value.gifts.sort(by: ordered)
            value.filteredGifts.sort(by: ordered)
        }
        value.count = Int32(clamping: Int(native.count ?? Int32(native.filteredGifts.count)) + selected.count)
        return value
    }
}
