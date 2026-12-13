import XCTest
import Postbox
@testable import TelegramCore

final class AuraGramDeletedMessagesTests: XCTestCase {
    func testAccountAndChannelIsolation() {
        let account = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(800000001))
        let otherAccount = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(800000002))
        let peer = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(800000003))
        let channel = PeerId(namespace: Namespaces.Peer.CloudChannel, id: PeerId.Id._internalFromInt64Value(800000004))
        let common = MessageId(peerId: peer, namespace: Namespaces.Message.Cloud, id: 100)
        let channelMessage = MessageId(peerId: channel, namespace: Namespaces.Message.Cloud, id: 100)
        AuraGramDeletedMessages.mark(account: account, globalIds: [100])
        XCTAssertTrue(AuraGramDeletedMessages.contains(account: account, message: common))
        XCTAssertFalse(AuraGramDeletedMessages.contains(account: otherAccount, message: common))
        XCTAssertFalse(AuraGramDeletedMessages.contains(account: account, message: channelMessage))
        AuraGramDeletedMessages.mark(account: account, messages: [channelMessage])
        XCTAssertTrue(AuraGramDeletedMessages.contains(account: account, message: channelMessage))
        XCTAssertFalse(AuraGramDeletedMessages.contains(account: account, message: MessageId(peerId: peer, namespace: Namespaces.Message.Local, id: 100)))
    }
}
