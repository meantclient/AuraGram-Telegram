// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import Foundation
import UIKit

@main
final class SettingsPreviewApp: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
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
                            try? "done".write(to: docs.appendingPathComponent("settings-done.txt"), atomically: true, encoding: .utf8)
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
}
