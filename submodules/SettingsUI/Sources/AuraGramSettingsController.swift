// AuraGram additions/modifications: 2026-12-07; copyright their respective contributors.
// SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
// Upstream/third-party code retains its original terms; see LICENSING.md and NOTICE.

import Foundation
import UIKit
import AsyncDisplayKit
import Display
import SwiftSignalKit
import TelegramPresentationData
import PresentationDataUtils
import AccountContext
import TelegramUIPreferences
import TelegramCore

private let auraGramIcon: UIImage? = {
    guard let image = UIImage(named: "AuraGramLogo.jpg") else { return nil }
    return UIGraphicsImageRenderer(size: CGSize(width: 48, height: 48)).image { _ in
        UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 48, height: 48), cornerRadius: 12).addClip()
        image.draw(in: CGRect(x: 0, y: 0, width: 48, height: 48))
    }
}()

public func auraGramSettingsIcon() -> UIImage? {
    return auraGramIcon
}

private func applyAuraGramTheme(context: AccountContext) {
    let style = AuraGramAppearance.style
    let accent = AuraGramAppearance.effectiveAccentUInt32
    let _ = (updatePresentationThemeSettingsInteractively(accountManager: context.sharedContext.accountManager, { current in
        var updated = current
        let reference: PresentationThemeReference = style == .nothing ? .builtin(.night) : .builtin(.nightAccent)
        let background: UInt32 = style == .nothing ? 0x000000 : 0x0D111A
        let bubbles: [UInt32] = style == .nothing ? [0x1C1C1F, 0x161618] : [accent, accent]
        updated.currentModeTheme = reference
        updated.currentModeAutomaticThemeSwitchSetting = AutomaticThemeSwitchSetting(force: false, trigger: .explicitNone, theme: reference)
        updated.themeSpecificAccentColors[reference.index] = PresentationThemeAccentColor(
            index: -1,
            baseColor: .custom,
            accentColor: accent,
            bubbleColors: bubbles,
            wallpaper: .color(background)
        )
        updated.themeSpecificChatWallpapers[reference.index] = .color(background)
        return updated
    }) |> deliverOnMainQueue).start()
}

private func makeEnvironment(
    for controller: ViewController,
    context: AccountContext,
    userDisplayName: String,
    username: String?,
    languageName: String,
    openSection: @escaping (AuraGramDestinationID) -> Void
) -> AuraGramSettingsEnvironment {
    let isPersonalTest = Bundle.main.object(forInfoDictionaryKey: "AuraGramPersonalTest") as? Bool == true
    return AuraGramSettingsEnvironment(
        userDisplayName: userDisplayName,
        username: username,
        languageName: languageName,
        isPersonalTest: isPersonalTest,
        onClose: { [weak controller] in
            if let nav = controller?.navigationController as? NavigationController {
                _ = nav.popViewController(animated: true)
            } else {
                controller?.dismiss(completion: nil)
            }
        },
        onPop: { [weak controller] in
            if let nav = controller?.navigationController as? NavigationController {
                _ = nav.popViewController(animated: true)
            } else {
                controller?.dismiss(completion: nil)
            }
        },
        onOpenSection: openSection,
        onOpenURL: { [weak controller] url in
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let nav = controller?.navigationController as? NavigationController
            context.sharedContext.openExternalUrl(
                context: context,
                urlContext: .generic,
                url: url,
                forceExternal: false,
                presentationData: presentationData,
                navigationController: nav,
                dismissInput: {}
            )
        },
        onThemeChanged: {
            applyAuraGramTheme(context: context)
        },
        onPresent: { [weak controller] modal in
            let animated = !UIAccessibility.isReduceMotionEnabled && AuraGramAppearance.animationsEnabled
            controller?.present(modal, animated: animated, completion: nil)
        },
        onShareText: { [weak controller] text, sourceView in
            let share = UIActivityViewController(activityItems: [text], applicationActivities: nil)
            share.popoverPresentationController?.sourceView = sourceView
            share.popoverPresentationController?.sourceRect = sourceView.bounds
            controller?.present(share, animated: true, completion: nil)
        },
        onOpenCloudGifts: { [weak controller] issue in
            let page = AuraGramCloudGiftsController(context: context, username: username, openIssue: issue)
            let animated = !UIAccessibility.isReduceMotionEnabled && AuraGramAppearance.animationsEnabled
            controller?.present(UINavigationController(rootViewController: page), animated: animated, completion: nil)
        },
        onOpenProxy: { [weak controller] in
            (controller?.navigationController as? NavigationController)?.pushViewController(proxySettingsController(context: context))
        },
        onFindProxy: { [weak controller] in
            let picker = AuraGramProxyPicker(network: context.account.network, accountManager: context.sharedContext.accountManager)
            controller?.present(UINavigationController(rootViewController: picker), animated: !UIAccessibility.isReduceMotionEnabled, completion: nil)
        },
        onOpenMAX: { [weak controller] in
            guard let controller else { return }
            AuraGramMAX.manage(account: context.account.peerId.toInt64(), from: controller)
        }
    )
}

private final class AuraGramModRootController: ViewController {
    private let context: AccountContext
    private var hubView: AuraGramHubView?
    private var userDisplayName: String = "AuraGram"
    private var username: String?
    private var languageName: String
    private var disposables = DisposableSet()

    init(context: AccountContext) {
        self.context = context
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        self.languageName = presentationData.strings.primaryComponent.localizedName
        super.init(navigationBarPresentationData: nil)
        AuraGramCosmetics.activeUsername = "account_\(context.account.peerId.toInt64())"
        self.statusBar.statusBarStyle = .White
        self.navigationPresentation = .default
        self.supportedOrientations = ViewControllerSupportedOrientations(regularSize: .all, compactSize: .portrait)

        self.disposables.add((context.sharedContext.presentationData |> deliverOnMainQueue).start(next: { [weak self] data in
            guard let self else { return }
            self.languageName = data.strings.primaryComponent.localizedName
            self.refreshEnvironment()
        }))
        self.disposables.add((context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: context.account.peerId))
        |> deliverOnMainQueue).start(next: { [weak self] peer in
            guard let self, let peer else { return }
            if !peer.debugDisplayTitle.isEmpty {
                self.userDisplayName = peer.debugDisplayTitle
            }
            self.username = peer.addressName
            AuraGramCosmetics.activeUsername = peer.addressName ?? "account_\(self.context.account.peerId.toInt64())"
            self.refreshEnvironment()
        }))
    }

    required init(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        self.disposables.dispose()
    }

    override func loadDisplayNode() {
        let node = ASDisplayNode()
        node.backgroundColor = AuraGramThemePalette.current().backgroundBottom
        self.displayNode = node
        self.displayNodeDidLoad()

        let hub = AuraGramHubView(environment: self.currentEnvironment())
        hub.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        hub.frame = node.bounds
        node.view.addSubview(hub)
        self.hubView = hub
    }

    override func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)
        self.hubView?.frame = CGRect(origin: .zero, size: layout.size)
    }

    private func currentEnvironment() -> AuraGramSettingsEnvironment {
        return makeEnvironment(
            for: self,
            context: self.context,
            userDisplayName: self.userDisplayName,
            username: self.username,
            languageName: self.languageName,
            openSection: { [weak self] section in
                guard let self else { return }
                let sectionController = AuraGramSectionController(
                    context: self.context,
                    section: section,
                    userDisplayName: self.userDisplayName,
                    username: self.username,
                    languageName: self.languageName
                )
                (self.navigationController as? NavigationController)?.pushViewController(sectionController)
            }
        )
    }

    private func refreshEnvironment() {
        self.hubView?.updateEnvironment(self.currentEnvironment())
    }
}

private final class AuraGramSectionController: ViewController {
    private let context: AccountContext
    private let section: AuraGramDestinationID
    private var pageView: AuraGramSectionPageView?
    private var userDisplayName: String
    private var username: String?
    private var languageName: String
    private var disposables = DisposableSet()

    init(context: AccountContext, section: AuraGramDestinationID, userDisplayName: String, username: String?, languageName: String) {
        self.context = context
        self.section = section
        self.userDisplayName = userDisplayName
        self.username = username
        self.languageName = languageName
        super.init(navigationBarPresentationData: nil)
        AuraGramCosmetics.activeUsername = username ?? "account_\(context.account.peerId.toInt64())"
        self.statusBar.statusBarStyle = .White
        self.navigationPresentation = .default
        self.supportedOrientations = ViewControllerSupportedOrientations(regularSize: .all, compactSize: .portrait)

        self.disposables.add((context.sharedContext.presentationData |> deliverOnMainQueue).start(next: { [weak self] data in
            guard let self else { return }
            self.languageName = data.strings.primaryComponent.localizedName
            self.pageView?.updateEnvironment(self.currentEnvironment())
        }))
        if username == nil {
            self.disposables.add((context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: context.account.peerId))
            |> deliverOnMainQueue).start(next: { [weak self] peer in
                guard let self, let peer else { return }
                if !peer.debugDisplayTitle.isEmpty {
                    self.userDisplayName = peer.debugDisplayTitle
                }
                self.username = peer.addressName
                AuraGramCosmetics.activeUsername = peer.addressName ?? "account_\(self.context.account.peerId.toInt64())"
                self.pageView?.updateEnvironment(self.currentEnvironment())
            }))
        }
    }

    required init(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        self.disposables.dispose()
    }

    override func loadDisplayNode() {
        let node = ASDisplayNode()
        node.backgroundColor = AuraGramThemePalette.current().backgroundBottom
        self.displayNode = node
        self.displayNodeDidLoad()

        let page = AuraGramSectionPageView(section: self.section, environment: self.currentEnvironment())
        page.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        page.frame = node.bounds
        node.view.addSubview(page)
        self.pageView = page
    }

    override func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)
        self.pageView?.frame = CGRect(origin: .zero, size: layout.size)
    }

    private func currentEnvironment() -> AuraGramSettingsEnvironment {
        return makeEnvironment(
            for: self,
            context: self.context,
            userDisplayName: self.userDisplayName,
            username: self.username,
            languageName: self.languageName,
            openSection: { [weak self] nextSection in
                guard let self else { return }
                let nextController = AuraGramSectionController(
                    context: self.context,
                    section: nextSection,
                    userDisplayName: self.userDisplayName,
                    username: self.username,
                    languageName: self.languageName
                )
                (self.navigationController as? NavigationController)?.pushViewController(nextController)
            }
        )
    }
}

/// Native entry point for AuraGram Bento settings and photo-styled sub-pages.
public func auraGramSettingsController(context: AccountContext) -> ViewController {
    return AuraGramModRootController(context: context)
}

public func auraGramSectionSettingsController(context: AccountContext, sectionRawValue: String) -> ViewController {
    let section = AuraGramDestinationID(rawValue: sectionRawValue) ?? .appearance
    return AuraGramSectionController(context: context, section: section, userDisplayName: "AuraGram", username: nil, languageName: "Русский")
}
