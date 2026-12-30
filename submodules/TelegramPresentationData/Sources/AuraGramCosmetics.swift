// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramCore

extension AuraOptions {
    public static func displayStatus(_ original: PeerEmojiStatus?, ownAccount: Int64?, isPremium: Bool) -> PeerEmojiStatus? {
        guard !isPremium, let ownAccount, let fileId = visualStatusFileId(ownAccount) else { return original }
        return PeerEmojiStatus(content: .emoji(fileId: fileId), expirationDate: nil)
    }
}
#endif

public struct AuraGramBadgeInfo: Codable, Equatable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let details: String
    public let iconName: String
    public let colorHex: String

    public init(id: String, title: String, subtitle: String, details: String, iconName: String, colorHex: String) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.details = details
        self.iconName = iconName
        self.colorHex = colorHex
    }
}

public struct AuraGramAvatarFrameInfo: Codable, Equatable {
    public let id: String
    public let title: String
    public let startHex: String
    public let endHex: String

    public init(id: String, title: String, startHex: String, endHex: String) {
        self.id = id
        self.title = title
        self.startHex = startHex
        self.endHex = endHex
    }
}

public struct AuraGramNickGradientInfo: Codable, Equatable {
    public let id: String
    public let title: String
    public let startHex: String
    public let endHex: String

    public init(id: String, title: String, startHex: String, endHex: String) {
        self.id = id
        self.title = title
        self.startHex = startHex
        self.endHex = endHex
    }
}

public struct AuraGramVisualNFT: Codable, Equatable {
    public let id: String
    public let name: String
    public let number: Int
    public let symbolName: String
    public let backdropHex: String
    public let accentHex: String
    public let rarity: String

    public init(id: String, name: String, number: Int, symbolName: String, backdropHex: String, accentHex: String, rarity: String) {
        self.id = id
        self.name = name
        self.number = number
        self.symbolName = symbolName
        self.backdropHex = backdropHex
        self.accentHex = accentHex
        self.rarity = rarity
    }
}

public struct AuraGramPromoReward: Codable, Equatable {
    public let code: String
    public let badgeId: String?
    public let frameId: String?
    public let gradientId: String?
    public let nftTemplateId: String?
    public let customNFT: AuraGramVisualNFT?
    public let fakePremium: Bool
    public let particlesEffect: String?
    public let titleText: String?

    public init(
        code: String,
        badgeId: String? = nil,
        frameId: String? = nil,
        gradientId: String? = nil,
        nftTemplateId: String? = nil,
        customNFT: AuraGramVisualNFT? = nil,
        fakePremium: Bool = false,
        particlesEffect: String? = nil,
        titleText: String? = nil
    ) {
        self.code = code
        self.badgeId = badgeId
        self.frameId = frameId
        self.gradientId = gradientId
        self.nftTemplateId = nftTemplateId
        self.customNFT = customNFT
        self.fakePremium = fakePremium
        self.particlesEffect = particlesEffect
        self.titleText = titleText
    }
}

public struct AuraGramUserCosmeticsProfile: Codable, Equatable {
    public var unlockedBadges: [String]
    public var activeBadgeId: String?
    public var unlockedFrames: [String]
    public var activeFrameId: String?
    public var unlockedGradients: [String]
    public var activeGradientId: String?
    public var visualNFTs: [AuraGramVisualNFT]
    public var activeNFTId: String?
    public var fakePremium: Bool
    public var premiumOverride: Bool?
    public var solidNick: String?
    public var particlesEffect: String
    public var customTitle: String?
    public var fakeStarsDisplay: Int?

    public init(
        unlockedBadges: [String] = [],
        activeBadgeId: String? = nil,
        unlockedFrames: [String] = ["none"],
        activeFrameId: String? = nil,
        unlockedGradients: [String] = ["solid"],
        activeGradientId: String? = nil,
        visualNFTs: [AuraGramVisualNFT] = [],
        activeNFTId: String? = nil,
        fakePremium: Bool = false,
        particlesEffect: String = "none",
        customTitle: String? = nil,
        fakeStarsDisplay: Int? = nil
    ) {
        self.unlockedBadges = unlockedBadges
        self.activeBadgeId = activeBadgeId
        self.unlockedFrames = unlockedFrames
        self.activeFrameId = activeFrameId
        self.unlockedGradients = unlockedGradients
        self.activeGradientId = activeGradientId
        self.visualNFTs = visualNFTs
        self.activeNFTId = activeNFTId
        self.fakePremium = fakePremium
        self.particlesEffect = particlesEffect
        self.customTitle = customTitle
        self.fakeStarsDisplay = fakeStarsDisplay
    }
}

public enum AuraGramCosmetics {
    public static let adminUsernames = AuraGramMarket.creators

    private enum Keys {
        static let activeUsername = "auragram.active.username"
        static let profiles = "auragram.cosmetics.profiles.v1"
        static let customPromos = "auragram.cosmetics.promos.v1"
        static let redeemedCodes = "auragram.cosmetics.redeemed.v1"
        static let deletedMessageIds = "auragram.antidelete.msgIds.v1"
    }

    public static let badges: [AuraGramBadgeInfo] = [
        AuraGramBadgeInfo(id: "developer", title: "Developer", subtitle: "Выдаётся разработчикам AuraGram.", details: "Бейдж команды разработки клиента AuraGram.", iconName: "hammer.fill", colorHex: "#5987FF"),
        AuraGramBadgeInfo(id: "supporter", title: "Supporter", subtitle: "За поддержку проекта. Открывает рамку «Ангельское свечение».", details: "Выдаётся за поддержку разработки и инфраструктуры AuraGram.", iconName: "heart.fill", colorHex: "#F43F5E"),
        AuraGramBadgeInfo(id: "bughunter", title: "Bug Hunter", subtitle: "Найди баг и пришли его через отчёт разработчикам.", details: "Выдаётся пользователям, которые помогают находить баги.", iconName: "ant.fill", colorHex: "#22C55E"),
        AuraGramBadgeInfo(id: "manager", title: "Менеджер", subtitle: "Модераторам telegram-канала и чата AuraGram.", details: "Выдаётся модераторам сообщества и канала @auragrammod.", iconName: "shield.lefthalf.filled", colorHex: "#F59E0B"),
        AuraGramBadgeInfo(id: "feature", title: "Фишка-дел", subtitle: "Предложи идею: если её сделают в AuraGram, значок твой.", details: "Если твоя идея появится в релизе AuraGram — значок твой.", iconName: "sparkles", colorHex: "#06B6D4"),
        AuraGramBadgeInfo(id: "media", title: "Медийка", subtitle: "Расскажи об AuraGram: видео, реклама, посты про мод.", details: "Для авторов роликов, обзоров и публикаций об AuraGram.", iconName: "video.fill", colorHex: "#EC4899"),
        AuraGramBadgeInfo(id: "helper", title: "Помощь в разработке", subtitle: "За помощь в разработке мода.", details: "Выдаётся контрибьюторам кода, дизайна, тестов и локализации.", iconName: "wrench.and.screwdriver.fill", colorHex: "#8B5CF6")
    ]

    public static let frames: [AuraGramAvatarFrameInfo] = [
        AuraGramAvatarFrameInfo(id: "none", title: "Без рамки", startHex: "#000000", endHex: "#000000"),
        AuraGramAvatarFrameInfo(id: "angel", title: "Ангельское свечение", startHex: "#B2E5F7", endHex: "#FFFFFF"),
        AuraGramAvatarFrameInfo(id: "neon", title: "Неон пульс", startHex: "#00F5D4", endHex: "#00BBF9"),
        AuraGramAvatarFrameInfo(id: "gold", title: "Золотая корона", startHex: "#FFD166", endHex: "#F77F00"),
        AuraGramAvatarFrameInfo(id: "crimson", title: "Nothing Crimson", startHex: "#E42A34", endHex: "#FFFFFF"),
        AuraGramAvatarFrameInfo(id: "cyber", title: "Кибер-матрица", startHex: "#10B981", endHex: "#3B82F6"),
        AuraGramAvatarFrameInfo(id: "flame", title: "Огненный ореол", startHex: "#FF4D4D", endHex: "#FFBE0B")
    ]

    public static let gradients: [AuraGramNickGradientInfo] = [
        AuraGramNickGradientInfo(id: "solid", title: "Свой цвет ника", startHex: "#6F9FF4", endHex: "#6F9FF4"),
        AuraGramNickGradientInfo(id: "aurora", title: "Северное сияние", startHex: "#5987FF", endHex: "#2DD4BF"),
        AuraGramNickGradientInfo(id: "sunset", title: "Закат", startHex: "#FF758C", endHex: "#FF7EB3"),
        AuraGramNickGradientInfo(id: "gold", title: "Золотой градиент", startHex: "#FDE047", endHex: "#F97316"),
        AuraGramNickGradientInfo(id: "nothing", title: "Nothing Red", startHex: "#E42A34", endHex: "#FFFFFF"),
        AuraGramNickGradientInfo(id: "ice", title: "Ледяной неон", startHex: "#7DD3FC", endHex: "#38BDF8"),
        AuraGramNickGradientInfo(id: "matrix", title: "Токсичный неон", startHex: "#4ADE80", endHex: "#06B6D4")
    ]

    public static let nftTemplates: [AuraGramVisualNFT] = [
        AuraGramVisualNFT(id: "pepe", name: "Plush Pepe", number: 1, symbolName: "face.smiling.inverse", backdropHex: "#1E3A2F", accentHex: "#4ADE80", rarity: "Legendary · 0.1%"),
        AuraGramVisualNFT(id: "cap", name: "Durov's Cap", number: 77, symbolName: "crown.fill", backdropHex: "#1D2B4A", accentHex: "#60A5FA", rarity: "Mythic · 0.3%"),
        AuraGramVisualNFT(id: "shard", name: "Astral Shard", number: 404, symbolName: "diamond.fill", backdropHex: "#1E1B4B", accentHex: "#38BDF8", rarity: "Epic · 1.2%"),
        AuraGramVisualNFT(id: "locket", name: "Heart Locket", number: 9, symbolName: "heart.circle.fill", backdropHex: "#4A182B", accentHex: "#FB7185", rarity: "Unique · 0.5%"),
        AuraGramVisualNFT(id: "crown", name: "Aura Crown", number: 1, symbolName: "sparkles", backdropHex: "#2A1F0D", accentHex: "#FBBF24", rarity: "Founder Edition"),
        AuraGramVisualNFT(id: "nothingbot", name: "Nothing Dot Bot", number: 777, symbolName: "circle.grid.3x3.fill", backdropHex: "#09090B", accentHex: "#E42A34", rarity: "Nothing Limited")
    ]

    public static var activeUsername: String {
        get {
            return self.normalizeUsername(UserDefaults.standard.string(forKey: Keys.activeUsername)) ?? "local"
        }
        set {
            let normalized = self.normalizeUsername(newValue) ?? "local"
            if normalized != UserDefaults.standard.string(forKey: Keys.activeUsername) {
                UserDefaults.standard.set(normalized, forKey: Keys.activeUsername)
            }
        }
    }

    public static func normalizeUsername(_ raw: String?) -> String? {
        guard var trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        if trimmed.hasPrefix("@") { trimmed.removeFirst() }
        trimmed = trimmed.lowercased()
        return trimmed.isEmpty ? nil : trimmed
    }

    public static func isAdmin(username: String? = nil) -> Bool {
        let candidate = self.normalizeUsername(username) ?? self.activeUsername
        return self.adminUsernames.contains(candidate)
    }

    private static func loadAllProfiles() -> [String: AuraGramUserCosmeticsProfile] {
        guard let data = UserDefaults.standard.data(forKey: Keys.profiles),
              let decoded = try? JSONDecoder().decode([String: AuraGramUserCosmeticsProfile].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private static func saveAllProfiles(_ profiles: [String: AuraGramUserCosmeticsProfile]) {
        if let data = try? JSONEncoder().encode(profiles) {
            UserDefaults.standard.set(data, forKey: Keys.profiles)
        }
    }

    #if !AURAGRAM_PREVIEW
    public static func style(for username: String, requireSaved: Bool = false) -> AuraGramProfileStyle? {
        guard let key = self.normalizeUsername(username) else { return nil }
        if requireSaved && self.loadAllProfiles()[key] == nil { return nil }
        let profile = self.profile(for: key)
        var value = AuraGramProfileStyle()
        value.badge = profile.activeBadgeId
        value.frame = profile.activeFrameId
        value.gradient = profile.activeGradientId ?? profile.solidNick
        value.particles = profile.particlesEffect
        value.title = profile.customTitle?.components(separatedBy: .newlines).joined(separator: " ")
        // The visual wallet is private to this installation.
        value.premium = profile.fakePremium
        if let item = profile.visualNFTs.first(where: { $0.id == profile.activeNFTId }) {
            value.nft = "\(item.name) #\(item.number)"
        }
        return value
    }
    #endif

    public static func profile(for username: String? = nil) -> AuraGramUserCosmeticsProfile {
        let key = self.normalizeUsername(username) ?? self.activeUsername
        let all = self.loadAllProfiles()
        var starter = all[key] ?? AuraGramUserCosmeticsProfile()
        if self.adminUsernames.contains(key) {
            starter.unlockedBadges = self.badges.map { $0.id }
            if starter.activeBadgeId == nil { starter.activeBadgeId = "developer" }
            starter.unlockedGradients = self.gradients.map { $0.id }
            if all[key] == nil { starter.fakePremium = true }
        }
        let wallet = AuraGramMarket.wallet(for: key)
        let ownedIds = Set(wallet.ownedNFTs.values.map { $0.id })
        let marketIds = AuraGramMarket.managedNFTIds()
        starter.visualNFTs.removeAll { marketIds.contains($0.id) && !ownedIds.contains($0.id) }
        if let activeId = starter.activeNFTId, marketIds.contains(activeId), !ownedIds.contains(activeId) {
            starter.activeNFTId = nil
        }
        for nft in wallet.ownedNFTs.values where !starter.visualNFTs.contains(where: { $0.id == nft.id }) {
            starter.visualNFTs.append(nft)
        }
        // The switch always wins over a legacy wallet or a creator default.
        if let override = starter.premiumOverride {
            starter.fakePremium = override
        } else if wallet.premium {
            starter.fakePremium = wallet.isPremium
        }
        return starter
    }

    public static func updateProfile(for username: String? = nil, _ mutate: (inout AuraGramUserCosmeticsProfile) -> Void) {
        let key = self.normalizeUsername(username) ?? self.activeUsername
        var all = self.loadAllProfiles()
        var current = self.profile(for: key)
        mutate(&current)
        all[key] = current
        self.saveAllProfiles(all)
        NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil)
    }

    public static func activeFrame() -> AuraGramAvatarFrameInfo? {
        let prof = self.profile()
        guard let id = prof.activeFrameId, id != "none" else { return nil }
        return self.frames.first(where: { $0.id == id })
    }

    public static func activeBadge() -> AuraGramBadgeInfo? {
        let prof = self.profile()
        guard let id = prof.activeBadgeId else { return nil }
        return self.badges.first(where: { $0.id == id })
    }

    public static func activeGradient() -> AuraGramNickGradientInfo? {
        let prof = self.profile()
        guard let id = prof.activeGradientId, id != "solid" else { return nil }
        return self.gradients.first(where: { $0.id == id })
    }

    // MARK: - Promo Code Generation & Redemption

    private static func fnvSignature(_ payload: String) -> String {
        let secret = "AuraGram#2026@Snowy&Yuanqi!"
        var hash: UInt32 = 2166136261
        for byte in (payload + secret).utf8 {
            hash ^= UInt32(byte)
            hash &*= 16777619
        }
        return String(format: "%04X", UInt16(hash & 0xFFFF))
    }

    public static func generateUniversalPromo(
        badgeIdx: Int?,
        frameIdx: Int?,
        gradientIdx: Int?,
        nftIdx: Int?,
        fakePremium: Bool,
        particlesIdx: Int
    ) -> String {
        let b = badgeIdx.map { String(max(0, min(9, $0))) } ?? "X"
        let f = frameIdx.map { String(max(0, min(9, $0))) } ?? "X"
        let g = gradientIdx.map { String(max(0, min(9, $0))) } ?? "X"
        let n = nftIdx.map { String(max(0, min(9, $0))) } ?? "X"
        let p = fakePremium ? "1" : "0"
        let pt = String(max(0, min(9, particlesIdx)))
        let body = "\(b)\(f)\(g)\(n)\(p)\(pt)"
        let sig = self.fnvSignature(body)
        return "AG-\(body)-\(sig)"
    }

    private static func decodeUniversalPromo(_ code: String) -> AuraGramPromoReward? {
        let clean = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let parts = clean.split(separator: "-")
        guard parts.count == 3, parts[0] == "AG", parts[1].count == 6, parts[2].count == 4 else {
            return nil
        }
        let body = String(parts[1])
        guard self.fnvSignature(body) == String(parts[2]) else {
            return nil
        }
        let chars = Array(body)
        let bId: String? = Int(String(chars[0])).flatMap { self.badges.indices.contains($0) ? self.badges[$0].id : nil }
        let fId: String? = Int(String(chars[1])).flatMap { self.frames.indices.contains($0) ? self.frames[$0].id : nil }
        let gId: String? = Int(String(chars[2])).flatMap { self.gradients.indices.contains($0) ? self.gradients[$0].id : nil }
        let nId: String? = Int(String(chars[3])).flatMap { self.nftTemplates.indices.contains($0) ? self.nftTemplates[$0].id : nil }
        let fakePrem = chars[4] == "1"
        let particleOptions = ["none", "sparkles", "snow", "matrix", "hearts"]
        let pVal: String? = Int(String(chars[5])).flatMap { particleOptions.indices.contains($0) ? particleOptions[$0] : nil }
        return AuraGramPromoReward(
            code: clean,
            badgeId: bId,
            frameId: fId,
            gradientId: gId,
            nftTemplateId: nId,
            fakePremium: fakePrem,
            particlesEffect: pVal
        )
    }

    private static func loadCustomPromos() -> [String: AuraGramPromoReward] {
        guard let data = UserDefaults.standard.data(forKey: Keys.customPromos),
              let decoded = try? JSONDecoder().decode([String: AuraGramPromoReward].self, from: data) else {
            return [:]
        }
        return decoded
    }

    public static func registerCustomPromo(_ reward: AuraGramPromoReward) {
        let normalized = reward.code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return }
        var map = self.loadCustomPromos()
        map[normalized] = reward
        if let data = try? JSONEncoder().encode(map) {
            UserDefaults.standard.set(data, forKey: Keys.customPromos)
        }
    }

    public static func customPromosList() -> [AuraGramPromoReward] {
        return Array(self.loadCustomPromos().values).sorted { $0.code < $1.code }
    }

    public static func redeemPromoCode(_ rawCode: String) -> Result<String, NSError> {
        let code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else {
            return .failure(NSError(domain: "AuraGramPromo", code: 1, userInfo: [NSLocalizedDescriptionKey: "Введите промокод."]))
        }
        var redeemed = Set(UserDefaults.standard.stringArray(forKey: Keys.redeemedCodes) ?? [])
        if redeemed.contains(code) {
            return .failure(NSError(domain: "AuraGramPromo", code: 2, userInfo: [NSLocalizedDescriptionKey: "Этот промокод уже активирован на устройстве."]))
        }

        let reward: AuraGramPromoReward?
        if let universal = self.decodeUniversalPromo(code) {
            reward = universal
        } else if let local = self.loadCustomPromos()[code] {
            reward = local
        } else {
            reward = nil
        }

        guard let validReward = reward else {
            return .failure(NSError(domain: "AuraGramPromo", code: 3, userInfo: [NSLocalizedDescriptionKey: "Промокод не найден или содержит ошибку."]))
        }

        var unlockedSummary: [String] = []
        self.updateProfile { profile in
            if let badgeId = validReward.badgeId, let badge = self.badges.first(where: { $0.id == badgeId }) {
                if !profile.unlockedBadges.contains(badgeId) { profile.unlockedBadges.append(badgeId) }
                profile.activeBadgeId = badgeId
                if badgeId == "supporter" && !profile.unlockedFrames.contains("angel") {
                    profile.unlockedFrames.append("angel")
                }
                unlockedSummary.append("Бейдж: \(badge.title)")
            }
            if let frameId = validReward.frameId, let frame = self.frames.first(where: { $0.id == frameId }), frameId != "none" {
                if !profile.unlockedFrames.contains(frameId) { profile.unlockedFrames.append(frameId) }
                profile.activeFrameId = frameId
                unlockedSummary.append("Рамка: \(frame.title)")
            }
            if let gradId = validReward.gradientId, let grad = self.gradients.first(where: { $0.id == gradId }), gradId != "solid" {
                if !profile.unlockedGradients.contains(gradId) { profile.unlockedGradients.append(gradId) }
                profile.activeGradientId = gradId
                unlockedSummary.append("Градиент ника: \(grad.title)")
            }
            if let nft = validReward.customNFT {
                profile.visualNFTs.append(nft)
                profile.activeNFTId = nft.id
                unlockedSummary.append("NFT: \(nft.name) #\(nft.number)")
            } else if let nftId = validReward.nftTemplateId, let tpl = self.nftTemplates.first(where: { $0.id == nftId }) {
                let issued = AuraGramVisualNFT(
                    id: "\(tpl.id)-\(Int.random(in: 100...9999))",
                    name: tpl.name,
                    number: tpl.number,
                    symbolName: tpl.symbolName,
                    backdropHex: tpl.backdropHex,
                    accentHex: tpl.accentHex,
                    rarity: tpl.rarity
                )
                profile.visualNFTs.append(issued)
                profile.activeNFTId = issued.id
                unlockedSummary.append("NFT: \(issued.name) #\(issued.number)")
            }
            if validReward.fakePremium {
                profile.fakePremium = true
                unlockedSummary.append("Визуальный Premium ★")
            }
            if let particles = validReward.particlesEffect, particles != "none" {
                profile.particlesEffect = particles
                unlockedSummary.append("Эффект профиля: \(particles)")
            }
            if let titleText = validReward.titleText, !titleText.isEmpty {
                profile.customTitle = titleText
                unlockedSummary.append("Титул: \(titleText)")
            }
        }

        redeemed.insert(code)
        UserDefaults.standard.set(Array(redeemed), forKey: Keys.redeemedCodes)
        let summaryText = unlockedSummary.isEmpty ? "Награда применена к профилю!" : unlockedSummary.joined(separator: "\n• ")
        return .success("Активировано:\n• \(summaryText)")
    }

    // MARK: - Deleted Message Tracking (Anti-Delete)

    private static let deletedLock = NSLock()
    private static var deletedCache: Set<String> = {
        let stored = UserDefaults.standard.stringArray(forKey: Keys.deletedMessageIds) ?? []
        return Set(stored)
    }()

    public static func markMessagesDeleted(peerId: Int64, messageIds: [Int32]) {
        guard !messageIds.isEmpty else { return }
        self.deletedLock.lock()
        defer { self.deletedLock.unlock() }
        for id in messageIds {
            self.deletedCache.insert("\(peerId):\(id)")
        }
        if self.deletedCache.count > 2000 {
            self.deletedCache = Set(self.deletedCache.prefix(1500))
        }
        UserDefaults.standard.set(Array(self.deletedCache), forKey: Keys.deletedMessageIds)
    }

    public static func isMessageMarkedDeleted(peerId: Int64, messageId: Int32) -> Bool {
        self.deletedLock.lock()
        defer { self.deletedLock.unlock() }
        return self.deletedCache.contains("\(peerId):\(messageId)")
    }
}

public enum AuraGramAvatarShape {
    public static func bezierPath(in rect: CGRect, shape: String = AuraGramAppearance.avatarShape) -> UIBezierPath {
        switch shape {
        case "roundedSquare":
            let path = UIBezierPath(roundedRect: rect, cornerRadius: floor(min(rect.width, rect.height) * 0.25))
            return path
        case "flower":
            let path = UIBezierPath()
            let radius = min(rect.width, rect.height) * 0.47
            for index in 0..<160 {
                let angle = CGFloat(index) * .pi / 80
                let r = radius * (1 + 0.056 * cos(10 * angle))
                let point = CGPoint(x: rect.midX + cos(angle) * r, y: rect.midY + sin(angle) * r)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.close()
            return path
        case "star":
            let path = UIBezierPath()
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let outerR = min(rect.width, rect.height) * 0.49
            let innerR = outerR * 0.66
            for i in 0..<10 {
                let angle = -CGFloat.pi / 2.0 + CGFloat(i) * (.pi / 5.0)
                let r = (i % 2 == 0) ? outerR : innerR
                let pt = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.close()
            return path
        case "hexagon":
            return self.polygonPath(in: rect, sides: 6)
        case "octagon":
            return self.polygonPath(in: rect, sides: 8)
        default:
            return UIBezierPath(ovalIn: rect)
        }
    }

    private static func polygonPath(in rect: CGRect, sides: Int) -> UIBezierPath {
        let path = UIBezierPath()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) * 0.49
        let offset = sides == 6 ? -CGFloat.pi / 2.0 : -CGFloat.pi / 8.0
        for i in 0..<sides {
            let angle = offset + CGFloat(i) * ((2.0 * .pi) / CGFloat(sides))
            let pt = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.close()
        return path
    }

    private static let paths: NSCache<NSString, CGPath> = {
        let cache = NSCache<NSString, CGPath>()
        cache.countLimit = 96
        return cache
    }()

    public static func addClipPath(in context: CGContext, rect: CGRect) {
        let shape = AuraGramAppearance.avatarShape
        if shape == "circle" {
            context.addEllipse(in: rect)
        } else {
            let key = "\(shape):\(rect)" as NSString
            if let path = paths.object(forKey: key) {
                context.addPath(path)
            } else {
                let path = self.bezierPath(in: rect, shape: shape).cgPath
                paths.setObject(path, forKey: key)
                context.addPath(path)
            }
        }
    }
}


// The studio is shared by the profile chip and the Visual balance editor.
public final class AuraCardSurface: UIView {
    private let gradient = CAGradientLayer()
    private var style = [0,0,0]
    private let pattern = UIView()
    public static let emblems = ["star.fill","moon.stars.fill","crown.fill","flame.fill"]
    public override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        layer.cornerRadius = 21
        layer.cornerCurve = .continuous
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 0.9)
        layer.addSublayer(gradient)
        addSubview(pattern)
        for _ in 0..<32 { pattern.addSubview(UIImageView()) }
        apply(style)
    }
    required init?(coder: NSCoder) { nil }
    public func apply(_ selection: [Int]) {
        guard selection.count == 3, selection.allSatisfy({ (0...3).contains($0) }) else { return }
        style = selection
        let colors: [[UInt32]] = [[0x567edf,0x243b85],[0x189e99,0x13435e],[0x995de4,0x392670],[0xd36656,0x682552]]
        gradient.colors = colors[selection[0]].map { rgb in
            UIColor(red: CGFloat(rgb >> 16)/255, green: CGFloat((rgb >> 8) & 255)/255, blue: CGFloat(rgb & 255)/255, alpha: 1).cgColor
        }
        let icon = UIImage(systemName: ["circle.fill","sparkles","diamond.fill","snowflake"][selection[1]])
        for case let tile as UIImageView in pattern.subviews {
            tile.tintColor = .white
            tile.image = icon
        }
        pattern.alpha = selection[1] == 0 ? 0.08 : 0.16
        setNeedsLayout()
    }
    public override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = bounds
        pattern.frame = bounds
        for (i,tile) in pattern.subviews.enumerated() {
            let size: CGFloat = style[1] == 0 ? 4 : (i % 3 == 0 ? 16 : 11)
            tile.frame = CGRect(x: (CGFloat(i % 8) + (i / 8 % 2 == 0 ? 0.18 : 0.66)) * bounds.width / 8,
                                y: (CGFloat(i / 8) + 0.24) * bounds.height / 4, width: size, height: size)
        }
    }
}

public enum AuraCardStudio {
    public static func open(account: Int64, host: UIViewController?, updated: @escaping () -> Void = {}) {
        guard AuraOptions.markVisuals, let host, !AuraStarMode.real(account), account > 0 else { return }
        let body = UIStackView()
        body.axis = .vertical
        body.spacing = 10
        var style = AuraStarMode.card(account)
        let card = AuraCardSurface(frame: .zero)
        card.heightAnchor.constraint(equalToConstant: 122).isActive = true
        body.addArrangedSubview(card)
        let mark = UIImageView()
        mark.tintColor = UIColor(red: 1, green: 0.85, blue: 0.42, alpha: 1)
        mark.contentMode = .scaleAspectFit
        let amount = UILabel()
        amount.text = NumberFormatter.localizedString(from: NSNumber(value: AuraStarMode.balance(account)), number: .decimal)
        amount.font = .monospacedDigitSystemFont(ofSize: 25, weight: .bold)
        amount.adjustsFontSizeToFitWidth = true
        amount.minimumScaleFactor = 0.55
        amount.textColor = .white
        let wordmark = UILabel()
        wordmark.text = AuraOptions.markVisuals ? "AURAGRAM   /   STARS" : "STARS"
        wordmark.font = .systemFont(ofSize: 12, weight: .heavy)
        wordmark.textColor = .white
        for part in [mark,amount,wordmark] { part.translatesAutoresizingMaskIntoConstraints = false; card.addSubview(part) }
        NSLayoutConstraint.activate([
            wordmark.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            wordmark.topAnchor.constraint(equalTo: card.topAnchor, constant: 17),
            mark.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -15),
            mark.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            mark.widthAnchor.constraint(equalToConstant: 46), mark.heightAnchor.constraint(equalToConstant: 46),
            amount.leadingAnchor.constraint(equalTo: wordmark.leadingAnchor),
            amount.trailingAnchor.constraint(equalTo: mark.leadingAnchor, constant: -6),
            amount.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16)
        ])
        let summary = UILabel()
        summary.numberOfLines = 0
        summary.textColor = .white
        summary.font = .systemFont(ofSize: 14, weight: .medium)
        func refresh() {
            card.apply(style)
            mark.image = UIImage(systemName: AuraCardSurface.emblems[style[2]])
            let cost = AuraStarMode.quote(account, card: style) ?? 0
            summary.text = cost > 0 ? "Крафт · \(cost) ★\nНовые детали останутся в коллекции." : "Все детали открыты · бесплатно"
        }
        let options = [["Синий","Мята","Ирис","Закат"],["Точки","Искры","Ромбы","Снег"],["Звезда","Луна","Корона","Огонь"]]
        for (row,names) in options.enumerated() {
            let label = UILabel()
            label.font = .systemFont(ofSize: 13, weight: .semibold)
            label.textColor = UIColor.white.withAlphaComponent(0.75)
            label.text = ["Цвет","Узор","Эмблема"][row]
            body.addArrangedSubview(label)
            let control = UISegmentedControl(items: names)
            control.accessibilityIdentifier = "aura.card.\(row)"
            control.selectedSegmentIndex = style[row]
            control.selectedSegmentTintColor = UIColor(red: 0.28, green: 0.44, blue: 0.84, alpha: 1)
            control.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 11, weight: .medium)], for: .normal)
            control.addAction(UIAction { [weak control] _ in
                guard let index = control?.selectedSegmentIndex, (0...3).contains(index) else { return }
                style[row] = index
                if AuraOptions.motion { UIView.transition(with: card, duration: 0.22, options: [.transitionCrossDissolve,.allowUserInteraction], animations: { refresh() }) }
                else { refresh() }
            }, for: .valueChanged)
            body.addArrangedSubview(control)
        }
        body.addArrangedSubview(summary)
        refresh()
        func commit(_ price: Int64) {
            let result = AuraStarMode.craft(account, card: style, expected: price)
            if result == .added || result == .duplicate { updated(); return }
            let error = AuraDialog(title: result == .insufficient ? "Не хватает звёзд" : "Карта не изменилась", message: "Проверь баланс в разделе «Визуал».")
            error.addAction(AuraDialogAction(title: "Закрыть", style: .cancel))
            AuraDialog.show(error, from: host)
        }
        let dialog = AuraDialog(title: "Моя карта", bodyView: body, actions: [
            ("Применить",true,false,{
                guard let price = AuraStarMode.quote(account, card: style) else { return }
                if price == 0 { commit(0); return }
                AuraDialog.show(AuraDialog(title: "Создать оформление?", message: "Спишется \(price) ★ с виртуального баланса. Звёзды Telegram не затрагиваются.", actions: [
                    ("Создать за \(price) ★",true,false,{ commit(price) }),("Отмена",false,false,nil)
                ]), from: host)
            }), ("Закрыть",false,false,nil)
        ])
        AuraDialog.show(dialog, from: host)
    }
}
