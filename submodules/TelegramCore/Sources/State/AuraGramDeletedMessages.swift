// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Postbox

/// Only deletion markers, scoped to the logged-in account. Message content stays in Postbox.
public enum AuraGramDeletedMessages {
    public static let changed = Notification.Name("AuraGramDeletedMessagesChanged")
    private static let lock = NSLock()
    private static var cache: [Int64: Set<String>] = [:]

    private static func storageKey(_ account: Int64) -> String { "auragram.deleted.v2.\(account)" }
    private static func values(_ account: Int64) -> Set<String> {
        if let values = cache[account] { return values }
        let values = Set(UserDefaults.standard.stringArray(forKey: storageKey(account)) ?? [])
        cache[account] = values
        return values
    }

    public static func mark(account: PeerId, messages: [MessageId] = [], globalIds: [Int32] = []) {
        let accountValue = account.toInt64()
        lock.lock()
        var stored = UserDefaults.standard.stringArray(forKey: storageKey(accountValue)) ?? []
        var set = values(accountValue)
        for key in messages.map({ "p\($0.peerId.toInt64()):\($0.id)" }) + globalIds.map({ "g\($0)" }) where set.insert(key).inserted {
            stored.append(key)
        }
        stored = Array(stored.suffix(20_000))
        cache[accountValue] = Set(stored)
        UserDefaults.standard.set(stored, forKey: storageKey(accountValue))
        lock.unlock()
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: changed, object: nil, userInfo: ["account": accountValue, "messages": messages, "globalIds": globalIds])
        }
    }

    public static func contains(account: PeerId, message: MessageId) -> Bool {
        guard message.namespace == Namespaces.Message.Cloud else { return false }
        lock.lock(); defer { lock.unlock() }
        let set = values(account.toInt64())
        return set.contains("p\(message.peerId.toInt64()):\(message.id)") ||
            (message.peerId.namespace != Namespaces.Peer.CloudChannel && set.contains("g\(message.id)"))
    }
}
