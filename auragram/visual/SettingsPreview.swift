// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit

@main
final class SettingsPreviewApp: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let buyer = "auragram_fixture_buyer"
        do {
            try AuraGramMarket.grant(200, to: buyer, by: "yuanqisup")
            try AuraGramMarket.purchase("aurora", for: buyer)
            precondition(AuraGramMarket.wallet(for: buyer).balance == 165)
            do { try AuraGramMarket.purchase("aurora", for: buyer); preconditionFailure("Double purchase") } catch {}
            let promo = try AuraGramMarket.createPromo(amount: 50, recipient: buyer, by: "aurasnowy")
            try AuraGramMarket.redeem(promo, for: buyer)
            do { try AuraGramMarket.redeem(promo, for: buyer); preconditionFailure("Double redemption") } catch {}
            try AuraGramMarket.purchase("aura-premium", for: buyer)
            precondition(AuraGramMarket.wallet(for: buyer).balance == 65)
            precondition(AuraGramCosmetics.profile(for: buyer).fakePremium)
            precondition(AuraGramCosmetics.profile(for: buyer).visualNFTs.count == 1)
            do { try AuraGramMarket.purchase("heart", for: buyer); preconditionFailure("Negative balance") } catch {}
            let recipient = "auragram_fixture_receiver"
            let giftRecipient = "auragram_fixture_gift"
            let nft = AuraGramMarket.wallet(for: buyer).ownedNFTs["aurora"]!
            AuraGramCosmetics.updateProfile(for: buyer) { $0.activeNFTId = nft.id }
            try AuraGramMarket.list(nftId: nft.id, price: 60, by: buyer)
            let listing = AuraGramMarket.listings().first(where: { $0.nft.id == nft.id })!
            do { try AuraGramMarket.buyListing(listing.id, for: buyer); preconditionFailure("Own listing purchase") } catch {}
            do { try AuraGramMarket.unlist(listing.id, by: recipient); preconditionFailure("Another owner's listing") } catch {}
            try AuraGramMarket.grant(200, to: recipient, by: "yuanqisup")
            try AuraGramMarket.buyListing(listing.id, for: recipient)
            precondition(AuraGramMarket.wallet(for: buyer).balance == 125)
            precondition(AuraGramMarket.wallet(for: recipient).balance == 140)
            precondition(AuraGramCosmetics.profile(for: buyer).visualNFTs.isEmpty)
            precondition(AuraGramCosmetics.profile(for: buyer).activeNFTId == nil)
            do { try AuraGramMarket.buyListing(listing.id, for: recipient); preconditionFailure("Listing sold twice") } catch {}
            try AuraGramMarket.list(nftId: nft.id, price: 80, by: recipient)
            try AuraGramMarket.transfer(nftId: nft.id, to: giftRecipient, by: recipient)
            precondition(AuraGramMarket.listings().isEmpty)
            precondition(AuraGramMarket.wallet(for: recipient).ownedNFTs.isEmpty)
            precondition(AuraGramMarket.wallet(for: giftRecipient).ownedNFTs.values.contains(where: { $0.id == nft.id }))
            do { try AuraGramMarket.list(nftId: nft.id, price: 10, by: recipient); preconditionFailure("Listing transferred gift") } catch {}
            try AuraGramMarket.grant(500, to: buyer, by: "aurasnowy")
            try AuraGramMarket.giftPremium(months: 3, to: giftRecipient, by: buyer)
            precondition(AuraGramMarket.wallet(for: buyer).balance == 475)
            precondition(AuraGramMarket.wallet(for: giftRecipient).isPremium)
            let expiry = AuraGramMarket.wallet(for: giftRecipient).premiumUntil!
            try AuraGramMarket.giftPremium(months: 3, to: giftRecipient, by: buyer)
            precondition(AuraGramMarket.wallet(for: giftRecipient).premiumUntil! > expiry)
            precondition(AuraGramMarket.wallet(for: buyer).balance == 325)
            precondition(AuraGramMarket.offers.filter { $0.collection == "candle" }.count == 27)
            do { try AuraGramMarket.grant(10, to: buyer, by: buyer); preconditionFailure("Unauthorized grant") } catch {}
            precondition(AuraGramMarket.wallet(for: buyer).balance == 325)
        } catch { preconditionFailure("Local market regression: \(error)") }
        AuraGramCosmetics.activeUsername = "itz_yuanqi"
        do {
            try AuraGramMarket.grant(1000, to: "itz_yuanqi", by: "yuanqisup")
            try AuraGramMarket.purchase("candle", for: "itz_yuanqi")
            try AuraGramMarket.purchase("candle:gold:bg1:pt1", for: "itz_yuanqi")
            let nft = AuraGramMarket.wallet(for: "itz_yuanqi").ownedNFTs["candle:gold:bg1:pt1"]!
            try AuraGramMarket.list(nftId: nft.id, price: 120, by: "itz_yuanqi")
        } catch { preconditionFailure("Preview market seed: \(error)") }
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default", sessionRole: session.role)
        configuration.delegateClass = SettingsPreviewScene.self
        return configuration
    }
}

final class SettingsPreviewScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        AuraGramAppearance.style = .liquidGlass
        AuraGramAppearance.accentHex = nil
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .dark
        let nav = UINavigationController(rootViewController: PreviewHubController())
        nav.setNavigationBarHidden(true, animated: false)
        window.rootViewController = nav
        self.window = window
        window.makeKeyAndVisible()
    }
}

private func previewEnvironment(for controller: UIViewController) -> AuraGramSettingsEnvironment {
    return AuraGramSettingsEnvironment(
        userDisplayName: "yuanqi",
        username: "itz_yuanqi",
        languageName: "Русский",
        isPersonalTest: true,
        onClose: { [weak controller] in
            _ = controller?.navigationController?.popViewController(animated: false)
        },
        onPop: { [weak controller] in
            _ = controller?.navigationController?.popViewController(animated: false)
        },
        onOpenSection: { [weak controller] section in
            let next = PreviewSectionController(section: section)
            controller?.navigationController?.pushViewController(next, animated: false)
        },
        onOpenURL: { _ in },
        onThemeChanged: {},
        onPresent: { [weak controller] modal in
            controller?.present(modal, animated: false)
        },
        onShareText: { _, _ in }
    )
}

private final class PreviewHubController: UIViewController {
    private var hub: AuraGramHubView?
    private var didRun = false

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        let hub = AuraGramHubView(environment: previewEnvironment(for: self))
        hub.frame = self.view.bounds
        hub.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.view.addSubview(hub)
        self.hub = hub
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !self.didRun else { return }
        self.didRun = true
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            self.capture(name: "hub-top.png", to: docs)
            let gifts = AuraGramCloudGiftsController()
            self.present(UINavigationController(rootViewController: gifts), animated: true) {
                self.capture(name: "cloud-connect.png", to: docs)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    gifts.previewCreator()
                    gifts.view.layoutIfNeeded()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        self.capture(name: "cloud-creator.png", to: docs)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        gifts.navigationController?.overrideUserInterfaceStyle = .light
                        gifts.previewScrollToEnd()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            self.capture(name: "cloud-bottom-light.png", to: docs)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                gifts.dismiss(animated: true) { self.captureRemaining(docs) }
                            }
                        }
                    }
                }
            }
        }
    }

    private func captureRemaining(_ docs: URL) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            if let scroll = self.findScrollView(in: self.view) {
                let targetY = max(0, scroll.contentSize.height - scroll.bounds.height)
                scroll.setContentOffset(CGPoint(x: 0, y: targetY), animated: false)
                scroll.layoutIfNeeded()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.capture(name: "hub-bottom.png", to: docs)
                let appearance = PreviewSectionController(section: .appearance)
                self.navigationController?.pushViewController(appearance, animated: false)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    self.capture(name: "section-appearance.png", to: docs)
                    let badges = PreviewSectionController(section: .badges)
                    self.navigationController?.pushViewController(badges, animated: false)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        self.capture(name: "section-badges.png", to: docs)
                        let privacy = PreviewSectionController(section: .privacy)
                        self.navigationController?.pushViewController(privacy, animated: false)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            self.capture(name: "section-privacy.png", to: docs)
                            let market = PreviewSectionController(section: .market)
                            self.navigationController?.pushViewController(market, animated: false)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                self.capture(name: "section-market.png", to: docs)
                                market.previewCollection()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                    self.capture(name: "market-collection.png", to: docs)
                                    market.previewFilters()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                        self.capture(name: "market-filtered.png", to: docs)
                                        market.previewDetail()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                            self.capture(name: "market-detail.png", to: docs)
                                            market.presentedViewController?.dismiss(animated: false)
                                            let onboarding = PreviewOnboardingController()
                                            self.navigationController?.pushViewController(onboarding, animated: false)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func findScrollView(in root: UIView) -> UIScrollView? {
        if let scroll = root as? UIScrollView { return scroll }
        for child in root.subviews {
            if let found = self.findScrollView(in: child) { return found }
        }
        return nil
    }

    private func capture(name: String, to docs: URL) {
        // The hub's own view is detached once a section is pushed; capture the
        // navigation window, which continues to own the currently visible page.
        guard let window = self.navigationController?.view.window ?? self.view.window else { return }
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        let image = renderer.image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        if let data = image.pngData() {
            try? data.write(to: docs.appendingPathComponent(name))
        }
    }
}

private final class PreviewSectionController: UIViewController {
    private let section: AuraGramDestinationID

    init(section: AuraGramDestinationID) {
        self.section = section
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        let page = AuraGramSectionPageView(section: self.section, environment: previewEnvironment(for: self))
        page.frame = self.view.bounds
        page.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.view.addSubview(page)
    }

    private func marketView() -> AuraGramMarketView? {
        func find(_ root: UIView) -> AuraGramMarketView? {
            if let view = root as? AuraGramMarketView { return view }
            for child in root.subviews { if let view = find(child) { return view } }
            return nil
        }
        return find(self.view)
    }
    func previewCollection() { self.marketView()?.previewCollection("candle") }
    func previewFilters() { self.marketView()?.previewVerifyFilters() }
    func previewDetail() { self.marketView()?.previewDetail() }
}

private final class PreviewOnboardingController: UIViewController {
    private var onboarding: AuraGramOnboardingView!
    private var started = false
    override func viewDidLoad() {
        super.viewDidLoad()
        self.onboarding = AuraGramOnboardingView(initialLanguageCode: "ru", startAtLoginStep: false, onComplete: { _ in })
        self.onboarding.frame = self.view.bounds
        self.onboarding.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.view.addSubview(self.onboarding)
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !self.started else { return }
        self.started = true
        self.captureStep(0)
    }
    private func captureStep(_ step: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            self.onboarding.previewAssertGeometry()
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            if let window = self.view.window {
                let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
                try? image.pngData()?.write(to: docs.appendingPathComponent("onboarding-\(step).png"))
            }
            if step < 3 {
                self.onboarding.previewAdvance()
                self.captureStep(step + 1)
            } else {
                AuraGramAppearance.animationsEnabled = false
                self.onboarding.previewBack()
                self.onboarding.previewAssertGeometry()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    try? "done".write(to: docs.appendingPathComponent("settings-done.txt"), atomically: true, encoding: .utf8)
                }
            }
        }
    }
}
