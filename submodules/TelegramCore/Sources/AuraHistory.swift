// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Postbox
import SwiftSignalKit
internal import TelegramApi

/// Only return timestamps and direction. Do not fetch media, save text or mark messages as read.
public enum AuraHistory {
    public struct Entry {
        public let id: Int32
        public let timestamp: Int32
        public let incoming: Bool
    }
    public static func page(account: Account, peerId: PeerId, first: Bool = false, before: Int32 = 0) -> Signal<[Entry]?, NoError> {
        return account.postbox.transaction { transaction -> Api.InputPeer? in
            guard peerId.namespace == Namespaces.Peer.CloudUser, let peer = transaction.getPeer(peerId) as? TelegramUser, peer.botInfo == nil else { return nil }
            return apiInputPeer(peer)
        } |> mapToSignal { input -> Signal<[Entry]?, NoError> in
            guard let input else { return .single(nil) }
            return account.network.request(Api.functions.messages.getHistory(peer: input, offsetId: first ? 1 : before, offsetDate: 0, addOffset: first ? -1 : 0, limit: first ? 1 : 100, maxId: 0, minId: 0, hash: 0), automaticFloodWait: false)
            |> map { response -> [Entry]? in
                let messages: [Api.Message]
                switch response {
                case let .messages(data): messages = data.messages
                case let .messagesSlice(data): messages = data.messages
                case let .channelMessages(data): messages = data.messages
                case .messagesNotModified: return nil
                }
                return messages.compactMap { message -> Entry? in
                    switch message {
                    case let .message(value):
                        guard value.ttlPeriod == nil else { return nil }
                        return Entry(id:value.id, timestamp:value.date, incoming:value.flags & 2 == 0)
                    case let .messageService(value) where first:
                        return Entry(id:value.id, timestamp:value.date, incoming:value.flags & 2 == 0)
                    default: return nil
                    }
                }
            } |> `catch` { _ in .single(nil) }
        }
    }
}
