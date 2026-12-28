// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit

@main
final class SettingsPreviewApp: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        AuraGramCosmetics.activeUsername = "itz_yuanqi"
        AuraGramCosmetics.updateProfile { value in
            value.activeBadgeId = "bughunter"
            value.activeFrameId = "gold"
            value.activeGradientId = "gold"
            value.fakeStarsDisplay = 1000000
            value.customTitle = "овнер"
        }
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
        var timeline = AuraTimeline()
        let today = AuraTimeline.day(Date())
        for n in 0..<3 {
            let when = Calendar.current.date(byAdding:.day,value:-n,to:Date())!
            timeline.record(id:Int32(1+n*2),date:when,incoming:true,text:"A")
            timeline.record(id:Int32(2+n*2),date:when,incoming:false)
        }
        precondition(timeline.streak(today:today) == 3 && timeline.streak(today:today+1) == 3 && timeline.streak(today:today+2) == 0)
        timeline.record(id:1,date:Date(),incoming:true,text:"B",edited:true)
        precondition(timeline.history(1).count == 2 && timeline.days[today]?.received == 1)
        timeline.clearText()
        precondition(timeline.history(1).isEmpty)
        AuraGramAppearance.style = .material3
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
        userDisplayName: "@yuanqisup поддержка AuraGram",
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
        onShareText: { _, _ in },
        cloudId: 888888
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
        func find(_ name: String, in view: UIView) -> UIControl? {
            if view.accessibilityIdentifier == name { return view as? UIControl }
            for child in view.subviews {
                if let found = find(name, in: child) { return found }
            }
            return nil
        }
        for key in ["unreadGlow"] {
            guard let button = find("aura.quick." + key, in: hub) else { preconditionFailure("Missing toggle") }
            AuraGramAppearance.setModBool(key, false)
            button.sendActions(for: .touchUpInside)
            precondition(AuraGramAppearance.modBool(key) && button.accessibilityValue == "Включено")
            AuraGramAppearance.setModBool(key, false)
            precondition(button.accessibilityValue == "Выключено")
        }
        AuraGramAppearance.setModBool("unreadGlow", true)
        for width in [CGFloat(320), 375, 430] {
            let frame = CGRect(x: 0, y: 0, width: width, height: 72)
            let top = AuraRowStyle.frame(in: frame, first: true, last: false)
            let bottom = AuraRowStyle.frame(in: frame, first: false, last: true)
            precondition(top.maxY == 72 && bottom.minY == 0 && top.minX == width - top.maxX)
            precondition(AuraRowStyle.corners(first: false, last: false).isEmpty)
            precondition(AuraRowStyle.corners(first: true, last: true).rawValue == 15)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !self.didRun else { return }
        self.didRun = true
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let loader = AuraActivityIndicatorView(style: .medium)
        loader.bounds = CGRect(x: 0, y: 0, width: 44, height: 44)
        loader.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        let backdrop = UIView(frame: view.bounds)
        backdrop.backgroundColor = UIColor(white: 0.07, alpha: 1)
        self.view.addSubview(backdrop)
        backdrop.addSubview(loader)
        let brand = AuraChatBrand.capsule()
        brand.frame = CGRect(x: floor((view.bounds.width - 106) / 2), y: view.safeAreaInsets.top + 1, width: 106, height: 24)
        backdrop.addSubview(brand)
        let icon = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40)).image { output in
            output.cgContext.setFillColor(AuraChatBrand.accent.cgColor)
            output.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: 40, height: 40))
            AuraChatBrand.drawMark(in: output.cgContext, size: CGSize(width: 40, height: 40), color: .white)
        }
        let send = UIImageView(image: icon)
        send.frame.origin = CGPoint(x: view.bounds.width - 56, y: view.bounds.height - view.safeAreaInsets.bottom - 52)
        backdrop.addSubview(send)
        precondition(AuraActivityIndicatorView.hasAtlas)
        loader.startAnimating()
        precondition(loader.isAnimating)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.1) {
            self.capture(name: "aura-loader.png", to: docs)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
            loader.stopAnimating()
            precondition(!loader.isAnimating)
            backdrop.removeFromSuperview()
            self.capture(name: "hub-top.png", to: docs)
            let gifts = AuraGramCloudGiftsController()
            self.present(AuraPanelNavigation(panel: gifts), animated: true) {
                self.capture(name: "cloud-connect.png", to: docs)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    gifts.previewCreator()
                    gifts.view.layoutIfNeeded()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        self.capture(name: "cloud-creator.png", to: docs)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                        gifts.previewDesignChange()
                        gifts.view.layoutIfNeeded()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            self.capture(name: "cloud-design.png", to: docs)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            gifts.navigationController?.overrideUserInterfaceStyle = .light
                            gifts.previewHistory()
                            gifts.view.layoutIfNeeded()
                            gifts.previewScrollToEnd()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                self.capture(name: "cloud-bottom-light.png", to: docs)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                    gifts.dismiss(animated: true) { self.captureConnections(docs) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func captureConnections(_ docs: URL) {
        let sample = "tg://proxy?server=1.1.1.1&port=443&secret=" + String(repeating: "a", count: 32)
        precondition(AuraGramProxyCandidate.parse(sample)?.port == 443)
        for host in ["127.0.0.1", "10.1.0.1", "169.254.169.254", "192.168.0.1", "100.64.0.1", "localhost", "1.1.1.1:99"] {
            precondition(AuraGramProxyCandidate.parse(sample.replacingOccurrences(of: "1.1.1.1", with: host)) == nil)
        }
        precondition(AuraGramProxyCandidate.parse(sample + "&server=8.8.8.8") == nil)
        let links = AuraGramMAX.merging("Иван https://web.max.ru/123\nhttps://max.ru/u/anna\nhttps://web.max.ru/123", into: [])!
        precondition(links.count == 2 && links.first?.title == "Иван" && links.last?.title == "anna")
        precondition(AuraGramMAX.merging("Анна https://max.ru/u/anna", into: links)?.first?.id == links.last?.id)
        precondition(AuraGramMAX.merging("https://max.ru/u/ok\nhttps://max.ru/login", into: links) == nil)
        precondition(AuraGramMAX.checkedURL("https://web.max.ru/123") != nil)
        precondition(AuraGramMAX.checkedURL("https://max.ru/u/abc") != nil)
        for bad in ["https://max.ru.example.com/chat", "https://user@web.max.ru/chat", "https://web.max.ru/login", "https://max.ru/chat?token=bad", "http://max.ru/chat"] {
            precondition(AuraGramMAX.checkedURL(bad) == nil)
        }
        let picker = AuraPanelNavigation(panel: AuraGramProxyPicker())
        self.present(picker, animated: true) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.capture(name: "connections.png", to: docs)
                picker.dismiss(animated: true) {
                    AuraGramMAX.save([AuraGramMAXChat(id: -1, title: "Иван", link: "https://web.max.ru/123")], account: 777)
                    precondition(AuraGramMAX.chats(account: 778).isEmpty)
                    AuraGramMAX.manage(account: 777, from: self)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                        self.capture(name: "max-chats.png", to: docs)
                        self.dismiss(animated: true) { self.captureRemaining(docs) }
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
                        let decor = PreviewSectionController(section: .tabBar)
                        self.navigationController?.pushViewController(decor, animated: false)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            self.capture(name: "section-tabbar.png", to: docs)
                            let visual = PreviewSectionController(section: .visual)
                            self.navigationController?.pushViewController(visual, animated: false)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                self.capture(name: "section-visual.png", to: docs)
                                self.checkVisualControls(visual, docs: docs)
                            }
                        }
                    }
                }
            }
        }
    }

    private func checkVisualControls(_ visual: UIViewController, docs: URL) {
        func control(in root: UIView, named name: String) -> UIControl? {
            if root.accessibilityIdentifier == name || (root as? UIButton)?.currentTitle == name {
                return root as? UIControl
            }
            for child in root.subviews {
                if let result = control(in: child, named: name) { return result }
            }
            return nil
        }
        func tap(_ name: String, on controller: UIViewController) {
            guard let target = control(in: controller.view, named: name) else {
                preconditionFailure("Missing control: " + name)
            }
            target.sendActions(for: .touchUpInside)
        }
        precondition(!AuraStarMode.real(888888))
        precondition(control(in: visual.view, named: "aura.visual.balance") != nil)
        precondition(AuraStarMode.balance(888888) == 1000000)
        precondition(AuraOptions.saveDisplay(888888, "aliases", "@Alpha alpha, beta"))
        precondition(AuraOptions.displayValues(888888, "aliases") == ["@Alpha", "@beta"])
        precondition(AuraOptions.displayValues(888887, "aliases").isEmpty)
        precondition(!AuraOptions.saveDisplay(888888, "phone", "invalid"))
        precondition(AuraOptions.saveDisplay(888888, "aliases", ""))
        func hasText(_ root: UIView, _ value: String) -> Bool {
            if (root as? UILabel)?.text == value { return true }
            return root.subviews.contains { hasText($0, value) }
        }
        let original = AuraOptions.visualPremium(888888)
        tap("aura.visual.premium", on: visual)
        precondition(AuraOptions.visualPremium(888888) != original)
        tap("aura.visual.premium", on: visual)
        precondition(AuraOptions.visualPremium(888888) == original)
        let badges = AuraProfileBadges()
        let issued = ["bughunter", "developer", "supporter", "manager"]
        precondition(badges.configure(selected: "bughunter", issued: issued, premium: true, available: 120) == 112)
        precondition(badges.subviews.count == 4 && badges.subviews[1].accessibilityLabel == "Bug Hunter")
        precondition(badges.configure(selected: nil, issued: issued, premium: false, available: 32) == 28)
        precondition(badges.subviews.count == 1 && badges.subviews.first?.accessibilityIdentifier == "aura.badges.more")
        precondition(badges.configure(selected: nil, issued: [], premium: false, available: 120) == 0)
        precondition(badges.isHidden)
        let testAccount: Int64 = -45001
        let equipmentKey = "auragram.equipped.\(testAccount)"
        let all = AuraGramCosmetics.badges.map { $0.id }
        UserDefaults.standard.set(all + all + ["frame.fake"], forKey: equipmentKey)
        precondition(AuraOptions.equipped(testAccount, selected: nil, issued: all) == all)
        UserDefaults.standard.set([String](), forKey: equipmentKey)
        precondition(AuraOptions.equipped(testAccount, selected: "developer", issued: all).isEmpty)
        UserDefaults.standard.removeObject(forKey: equipmentKey)
        tap("aura.visual.mark", on: visual)
        precondition(AuraGramAppearance.modBool("hideAuraPrefix") && !AuraOptions.markVisuals)
        precondition(hasText(visual.view, "Telegram Premium"))
        precondition(hasText(visual.view, "Мои звёзды"))
        precondition(!hasText(visual.view, "Aura Premium"))
        precondition(control(in: visual.view, named: "aura.visual.balance") == nil)
        precondition(hasText(visual.view, "Изменить сумму"))
        self.capture(name: "section-telegram.png", to: docs)
        precondition(badges.configure(selected: nil, issued: [], premium: true, available: 120) > 0)
        precondition(badges.subviews.first?.accessibilityLabel == "Premium")
        tap("aura.visual.pay", on: visual)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
            guard let dialog = visual.presentedViewController ?? visual.navigationController?.presentedViewController else {
                preconditionFailure("Missing payment confirmation")
            }
            precondition(!AuraStarMode.real(888888))
            precondition(dialog is AuraDialog)
            self.capture(name: "section-confirm.png", to: docs)
            tap("Отмена", on: dialog)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                precondition(!AuraStarMode.real(888888))
                self.capture(name: "section-cancel.png", to: docs)
                tap("aura.visual.mark", on: visual)
                precondition(!AuraGramAppearance.modBool("hideAuraPrefix"))
                tap("aura.visual.balance", on: visual)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.62) {
                    guard let balance = visual.presentedViewController ?? visual.navigationController?.presentedViewController else {
                        preconditionFailure("Missing balance editor")
                    }
                    tap("+1 000", on: balance)
                    self.capture(name: "section-balance.png", to: docs)
                    tap("Сохранить", on: balance)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
                        precondition(AuraStarMode.balance(888888) == 1_001_000)
                        precondition(!AuraStarMode.real(888888))
                        AuraCardStudio.open(account: 888888, host: visual)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                            func modal() -> UIViewController {
                                var vc = visual.view.window!.rootViewController!
                                while let child = vc.presentedViewController { vc = child }
                                return vc
                            }
                            let studio = modal()
                            for (i,index) in [2,1,3].enumerated() {
                                guard let picker = control(in: studio.view, named: "aura.card.\(i)") as? UISegmentedControl else {
                                    preconditionFailure("Missing card picker")
                                }
                                picker.selectedSegmentIndex = index
                                picker.sendActions(for: .valueChanged)
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                                self.capture(name: "section-studio.png", to: docs)
                                tap("Применить", on: studio)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                                    tap("Создать за 350 ★", on: modal())
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                                        precondition(AuraStarMode.balance(888888) == 1_000_650)
                                        precondition(AuraStarMode.card(888888) == [2,1,3])
                                        self.checkChatControls(docs: docs, tap: tap)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func checkChatControls(docs: URL, tap: @escaping (String, UIViewController) -> Void) {
        let saved = AuraGramAppearance.exportJSON()
        precondition(!AuraGramAppearance.importTheme("{}"))
        precondition(AuraGramAppearance.exportJSON() == saved)
        AuraGramAppearance.customChats = false
        precondition(!AuraGramAppearance.chatCardsEnabled && !AuraGramAppearance.chatPillFoldersEnabled)
        AuraGramAppearance.customChats = true
        let chats = PreviewSectionController(section: .chats)
        self.navigationController?.pushViewController(chats, animated: false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            tap("aura.choice.enter.1", chats)
            precondition(AuraOptions.choice("enter") == 1)
            tap("aura.choice.wall.1", chats)
            tap("aura.arrival", chats)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
                tap("aura.choice.bubbles.3", chats)
                tap("aura.choice.enter.3", chats)
                precondition(AuraOptions.choice("enter") == 3 && AuraOptions.choice("bubbles") == 3)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    self.capture(name: "section-chats.png", to: docs)
                    tap("aura.chat.cards", chats)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                        guard let editor = chats.presentedViewController ?? chats.navigationController?.presentedViewController else {
                            preconditionFailure("Missing chat list settings")
                        }
                        tap("aura.choice.cardShape.1", editor)
                        tap("aura.choice.cardTone.2", editor)
                        tap("aura.choice.glowColor.1", editor)
                        precondition(AuraRowStyle.radius == 12)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                            self.capture(name: "section-cards.png", to: docs)
                            tap("Готово", editor)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
                                precondition(AuraGramAppearance.importTheme(saved))
                                precondition(AuraGramAppearance.exportJSON() == saved)
                                precondition(AuraStarMode.balance(888888) == 1_000_650)
                                self.openPrivacy(docs: docs)
                            }
                        }
                    }
                }
            }
        }
    }

    private func openPrivacy(docs: URL) {
        let privacy = PreviewSectionController(section: .privacy)
        self.navigationController?.pushViewController(privacy, animated: false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            self.capture(name: "section-privacy.png", to: docs)
            let onboarding = PreviewOnboardingController()
            self.navigationController?.pushViewController(onboarding, animated: false)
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
