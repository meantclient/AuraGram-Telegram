// SPDX-License-Identifier: GPL-3.0-only
import UIKit
import Display
import TelegramCore
import AccountContext
import SwiftSignalKit
import TelegramPresentationData

/// The strip lives in the scrollable first inset, under the navigation bar.
public final class AuraQuickChats: UIScrollView {
    private var entries: [String:String] = [:]
    private var links: [AuraGramMAXChat] = []
    private var account: Int64?
    private var top: CGFloat = 0
    private var offset: CGFloat = 0
    private var columns: [UIButton] = []
    private var selectedPeer: Disposable?
    public var refresh: (() -> Void)?

    public override init(frame: CGRect) {
        super.init(frame:frame)
        self.showsHorizontalScrollIndicator = false
        self.alwaysBounceVertical = false
        self.contentInsetAdjustmentBehavior = .never
        for name in [AuraGramMAX.changed,AuraContacts.changed] {
            NotificationCenter.default.addObserver(self,selector:#selector(changed),name:name,object:nil)
        }
    }
    required init?(coder:NSCoder) { fatalError() }
    deinit { selectedPeer?.dispose() }
    @objc private func changed() {
        DispatchQueue.main.async { [weak self] in self?.refresh?() }
    }
    public func move(_ offset:CGFloat) {
        self.offset = offset
        guard !columns.isEmpty else { return }
        self.isHidden = offset >= top + 74
        self.frame.origin.y = top - min(top + 74,offset)
    }
    public func update(controller: UIViewController, context: AccountContext, width: CGFloat, top: CGFloat, includeMAX: Bool) -> CGFloat {
        let id = context.account.peerId.toInt64()
        let favorites = AuraContacts.favorites(id)
        let chats = includeMAX ? AuraGramMAX.chats(account:id) : []
        if account != id || favorites != entries || links != chats {
            account = id
            entries = favorites
            links = chats
            columns.forEach { $0.removeFromSuperview() }
            columns.removeAll()
            selectedPeer?.dispose()
            contentOffset = .zero
            for (key,name) in favorites.sorted(by: { $0.value == $1.value ? $0.key < $1.key : $0.value < $1.value }) {
                guard let raw = Int64(key) else { continue }
                add(name:name,icon:nil) { [weak self,weak controller] in
                    self?.selectedPeer?.dispose()
                    self?.selectedPeer = (context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id:EnginePeer.Id(raw))) |> deliverOnMainQueue).start(next: { [weak controller] peer in
                        guard let peer, let nav = controller?.navigationController as? NavigationController else { return }
                        context.sharedContext.navigateToChatController(NavigateToChatControllerParams(navigationController:nav,context:context,chatLocation:.peer(peer)))
                    })
                }
            }
            for chat in chats {
                add(name:chat.title,icon:AuraGramMAX.badge) { [weak controller] in
                    if let controller { AuraGramMAX.open(chat,from:controller) }
                }
            }
            self.contentSize = CGSize(width:CGFloat(columns.count) * 70 + 16,height:74)
        }
        guard !columns.isEmpty else { isHidden = true; return 0 }
        self.top = top
        self.frame = CGRect(x:0,y:top,width:width,height:74)
        move(offset)
        return 74
    }
    private func add(name:String,icon:UIImage?,action:@escaping () -> Void) {
        let button = UIButton(type:.custom)
        button.frame = CGRect(x:8 + 70 * CGFloat(columns.count),y:0,width:70,height:74)
        button.accessibilityLabel = icon == nil ? name : "MAX, " + name
        button.addAction(UIAction { _ in action() },for:.touchUpInside)
        let frame = CGRect(x:12,y:5,width:46,height:46)
        if let icon {
            let image = UIImageView(image:icon)
            image.frame = frame
            button.addSubview(image)
        } else {
            let letter = UILabel(frame:frame)
            letter.backgroundColor = AuraGramAppearance.effectiveAccent
            letter.textColor = .white
            letter.font = .systemFont(ofSize:19,weight:.bold)
            letter.textAlignment = .center
            letter.text = String(name.prefix(1)).uppercased()
            letter.layer.cornerRadius = 23
            letter.clipsToBounds = true
            button.addSubview(letter)
        }
        let label = UILabel(frame:CGRect(x:2,y:53,width:66,height:16))
        label.font = .systemFont(ofSize:12,weight:.semibold)
        label.textColor = .label
        label.textAlignment = .center
        label.text = name
        button.addSubview(label)
        addSubview(button)
        columns.append(button)
    }
}
