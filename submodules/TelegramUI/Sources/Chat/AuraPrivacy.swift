// SPDX-License-Identifier: GPL-3.0-only
import UIKit
import TelegramPresentationData

final class AuraPrivacy: NSObject {
    private static let instance = AuraPrivacy()
    static func start() { DispatchQueue.main.async { instance.refresh() } }
    private var curtains: [String:UIWindow] = [:]
    private var inactive = false
    private override init() {
        super.init()
        for event in [UIApplication.willResignActiveNotification, UIApplication.didBecomeActiveNotification, UIScreen.capturedDidChangeNotification, UIScene.didActivateNotification, UIScene.didDisconnectNotification, AuraGramAppearance.changed] {
            NotificationCenter.default.addObserver(self,selector:#selector(changed(_:)),name:event,object:nil)
        }
    }
    @objc private func changed(_ note:Notification) {
        if note.name == UIApplication.willResignActiveNotification { inactive = true }
        if note.name == UIApplication.didBecomeActiveNotification { inactive = false }
        if Thread.isMainThread { refresh() } else { DispatchQueue.main.async { self.refresh() } }
    }
    private func refresh() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let wasCaptured = AuraOptions.captured
        AuraOptions.captured = scenes.contains { $0.screen.isCaptured }
        if wasCaptured != AuraOptions.captured {
            NotificationCenter.default.post(name:AuraOptions.captureChanged,object:nil)
        }
        let cover = (inactive && AuraGramAppearance.modBool("switcher")) || (AuraOptions.stream && AuraOptions.captured)
        for id in Array(curtains.keys) where !cover || !scenes.contains(where: { $0.session.persistentIdentifier == id }) {
            curtains.removeValue(forKey:id)?.isHidden = true
        }
        guard cover else { return }
        for scene in scenes where curtains[scene.session.persistentIdentifier] == nil {
            let window = UIWindow(windowScene:scene)
            let controller = UIViewController()
            controller.view.backgroundColor = UIColor(red:0.04,green:0.08,blue:0.14,alpha:1)
            let label = UILabel(frame:controller.view.bounds)
            label.autoresizingMask = [.flexibleWidth,.flexibleHeight]
            label.text = "AuraGram\nСодержимое скрыто"
            label.numberOfLines = 2
            label.textColor = .white
            label.textAlignment = .center
            label.font = .systemFont(ofSize:19,weight:.semibold)
            controller.view.addSubview(label)
            window.rootViewController = controller
            window.windowLevel = .alert + 1
            curtains[scene.session.persistentIdentifier] = window
            window.isHidden = false
        }
    }
}
