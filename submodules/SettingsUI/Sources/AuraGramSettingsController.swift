// AuraGram additions/modifications: 2026-12-07; copyright their respective contributors.
// SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
// Upstream/third-party code retains its original terms; see LICENSING.md and NOTICE.

import Foundation
import UIKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers
import PhotosUI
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
        guard AuraGramAppearance.customChats else {
            // Leave Telegram's theme and any wallpaper chosen there intact.
            return current
        }
        let colors = AuraOptions.wallColors
        let bubbles = AuraOptions.bubbleColors
        let wallpaper: TelegramWallpaper = colors.count == 1 ? .color(colors[0]) : .gradient(.init(id: nil, colors: colors, settings: WallpaperSettings(motion: AuraGramAppearance.modBool("parallax"))))
        updated.currentModeTheme = reference
        updated.currentModeAutomaticThemeSwitchSetting = AutomaticThemeSwitchSetting(force: false, trigger: .explicitNone, theme: reference)
        updated.themeSpecificAccentColors[reference.index] = PresentationThemeAccentColor(
            index: -1,
            baseColor: .custom,
            accentColor: accent,
            bubbleColors: bubbles,
            wallpaper: wallpaper
        )
        updated.themeSpecificChatWallpapers[reference.index] = wallpaper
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
            controller?.present(modal, animated: animated && !(modal is AuraDialog), completion: nil)
        },
        onShareText: { [weak controller] text, sourceView in
            let share = UIActivityViewController(activityItems: [text], applicationActivities: nil)
            share.popoverPresentationController?.sourceView = sourceView
            share.popoverPresentationController?.sourceRect = sourceView.bounds
            controller?.present(share, animated: true, completion: nil)
        },
        onOpenCloudGifts: { [weak controller] issue in
            if issue {
                guard let username, AuraGramCosmetics.isAdmin(username: username),
                      AuraGramCloudGifts.hasCreatorSession(context.account.peerId.id._internalGetInt64Value()) else { return }
            }
            let page = AuraGramCloudGiftsController(context: context, username: username, openIssue: issue)
            let animated = !UIAccessibility.isReduceMotionEnabled && AuraGramAppearance.animationsEnabled
            controller?.present(AuraPanelNavigation(panel: page), animated: animated, completion: nil)
        },
        onOpenProxy: { [weak controller] in
            (controller?.navigationController as? NavigationController)?.pushViewController(proxySettingsController(context: context))
        },
        automaticProxy: (controller as? AuraGramModRootController)?.automaticProxy ?? false,
        onAutomaticProxy: { enabled in
            setAuraAutomaticProxy(context.sharedContext.accountManager, enabled: enabled)
        },
        onFindProxy: { [weak controller] in
            let picker = AuraGramProxyPicker(network: context.account.network, accountManager: context.sharedContext.accountManager)
            controller?.present(AuraPanelNavigation(panel: picker), animated: !UIAccessibility.isReduceMotionEnabled, completion: nil)
        },
        onOpenMAX: { [weak controller] in
            guard let controller else { return }
            AuraGramMAX.manage(account: context.account.peerId.toInt64(), from: controller)
        },
        onCommunity: { [weak controller] admin in
            guard let controller else { return }
            if admin {
                guard let username, AuraGramCosmetics.isAdmin(username: username),
                      AuraGramCloudGifts.hasCreatorSession(context.account.peerId.id._internalGetInt64Value()) else { return }
            }
            if !AuraGramCloudGifts.isConnected(accountId: context.account.peerId.id._internalGetInt64Value()) {
                let page = AuraGramCloudGiftsController(context:context,username:username,openIssue:false)
                controller.present(AuraPanelNavigation(panel: page),animated:AuraOptions.motion,completion:nil)
                return
            }
            controller.present(AuraPanelNavigation(panel:AuraCommunityController(context:context,admin:admin)),animated:AuraOptions.motion,completion:nil)
        },
        onRedeem: { code,done in
            let uid = context.account.peerId.id._internalGetInt64Value()
            guard AuraGramCloudGifts.isConnected(accountId:uid) else { done("Сначала подключись через @auraloginbot."); return }
            AuraGramCloudGifts.edit(uid,["action":"redeemCode","code":code]) { result in
                switch result {
                case .success:
                    AuraGramCloudGifts.dashboard(uid) { board in
                        if case let .success(data) = board {
                            UserDefaults.standard.set(data.badges,forKey:"auragram.earned.\(uid)")
                        }
                        done(nil)
                    }
                case let .failure(error): done(error.localizedDescription)
                }
            }
        },
        onSound: { [weak controller] key in
            let picker = AuraClipPicker(key:key)
            controller?.present(AuraPanelNavigation(panel:picker),animated:AuraOptions.motion,completion:nil)
        },
        onVideoWall: { [weak controller] in
            let picker = AuraVideoWallpaperPicker(account: context.account.peerId.toInt64())
            controller?.present(AuraPanelNavigation(panel: picker), animated: AuraOptions.motion, completion: nil)
        },
        onBanner: { [weak controller] in
            guard let controller else { return }
            let picker = AuraBannerPicker(account:context.account.peerId.toInt64())
            controller.present(AuraPanelNavigation(panel:picker),animated:AuraOptions.motion,completion:nil)
        },
        onUpdates: { [weak controller] in
            guard let controller else { return }
            controller.present(AuraPanelNavigation(panel:AuraUpdatesController()),animated:AuraOptions.motion,completion:nil)
        },
        onTelegramStars: { [weak controller] in
            guard let controller, let stars = context.starsContext else { return }
            let screen = context.sharedContext.makeStarsTransactionsScreen(context: context, starsContext: stars)
            (controller.navigationController as? NavigationController)?.pushViewController(screen)
        },
        cloudId: context.account.peerId.id._internalGetInt64Value()
    )
}

private final class AuraGramModRootController: ViewController {
    private let context: AccountContext
    fileprivate var automaticProxy = false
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
        self.disposables.add((auraProxySettings(context.sharedContext.accountManager) |> deliverOnMainQueue).start(next: { [weak self] settings in
            guard let self, self.automaticProxy != settings.auraAuto else { return }
            self.automaticProxy = settings.auraAuto
            self.refreshEnvironment()
        }))
        let uid = context.account.peerId.id._internalGetInt64Value()
        if AuraGramCloudGifts.isConnected(accountId:uid) {
            AuraGramCloudGifts.dashboard(uid) { [weak self] result in
                guard case let .success(board) = result else { return }
                UserDefaults.standard.set(board.badges,forKey:"auragram.earned.\(uid)")
                self?.refreshEnvironment()
            }
        }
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

private final class AuraClipPicker: UIViewController, UIDocumentPickerDelegate {
    private let key:String
    private var player:AVAudioPlayer?
    private let hint = UILabel()
    init(key:String) {
        self.key = key
        super.init(nibName:nil,bundle:nil)
    }
    required init?(coder:NSCoder) { fatalError() }
    override func viewDidLoad() {
        super.viewDidLoad()
        title = key == "inSound" ? "Входящее сообщение" : "Отправка сообщения"
        view.backgroundColor = .systemGroupedBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem:.cancel,target:self,action:#selector(close))
        hint.text = "Выбери звук длительностью до 5 секунд и размером до 2 МБ. Он будет воспроизводиться в открытом чате."
        hint.numberOfLines = 0
        hint.textAlignment = .center
        let choose = UIButton(type:.system)
        choose.setTitle("Выбрать аудиофайл",for:.normal)
        choose.addAction(UIAction { [weak self] _ in
            let picker = UIDocumentPickerViewController(forOpeningContentTypes:[.audio],asCopy:true)
            picker.delegate = self
            self?.present(picker,animated:true)
        },for:.touchUpInside)
        let apply = UIButton(type:.system)
        apply.setTitle("Применить звук",for:.normal)
        apply.addAction(UIAction { [weak self] _ in
            guard let self, let data = self.player?.data else { self?.hint.text = "Сначала выбери аудиофайл."; return }
            do {
                try FileManager.default.createDirectory(at:AuraOptions.soundURL(self.key).deletingLastPathComponent(),withIntermediateDirectories:true)
                try data.write(to:AuraOptions.soundURL(self.key),options:[.atomic,.completeFileProtection])
                AuraOptions.set(self.key,3)
                self.close()
            } catch { self.hint.text = "Не удалось сохранить звук." }
        },for:.touchUpInside)
        let stack = UIStackView(arrangedSubviews:[hint,choose,apply])
        stack.axis = .vertical
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:view.safeAreaLayoutGuide.leadingAnchor,constant:24),stack.trailingAnchor.constraint(equalTo:view.safeAreaLayoutGuide.trailingAnchor,constant:-24),stack.centerYAnchor.constraint(equalTo:view.safeAreaLayoutGuide.centerYAnchor)])
    }
    @objc private func close() { player?.stop(); dismiss(animated:true) }
    func documentPicker(_ controller:UIDocumentPickerViewController,didPickDocumentsAt urls:[URL]) {
        player?.stop()
        player = nil
        guard let url = urls.first, let size = try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize, size <= 2_000_000,
              let data = try? Data(contentsOf:url), let preview = try? AVAudioPlayer(data:data),
              preview.duration > 0, preview.duration <= 5, preview.prepareToPlay() else {
            hint.text = "Нужен короткий аудиофайл до 5 секунд и 2 МБ."
            return
        }
        player = preview
        hint.text = url.lastPathComponent
        preview.play()
    }
}

private final class AuraBannerPicker: UIViewController, UIDocumentPickerDelegate {
    private var revision = 0
    private var pendingBanner: Data?
    private let apply = UIButton(type: .system)
    private let file: URL
    private let preview = UIImageView()
    private let shadeLabel = UILabel()
    private let shade = UISlider()
    private let shadeKey: String
    private let hint = UILabel()
    init(account: Int64) {
        self.shadeKey = "auragram.banner.dim.\(account)"
        self.file = AuraOptions.bannerURL(account:account)
        super.init(nibName:nil,bundle:nil)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = "Баннер профиля"
        self.view.backgroundColor = .systemGroupedBackground
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem:.done,target:self,action:#selector(self.close))
        self.preview.contentMode = .scaleAspectFill
        self.preview.clipsToBounds = true
        self.preview.layer.cornerRadius = 20
        self.preview.backgroundColor = .secondarySystemGroupedBackground
        self.preview.heightAnchor.constraint(equalToConstant:146).isActive = true
        self.hint.text = "Фото, GIF до 6 МБ или видео до 60 МБ. Для баннера используются первые 3 секунды без звука."
        self.hint.numberOfLines = 0
        self.hint.font = .preferredFont(forTextStyle:.footnote)
        let gallery = UIButton(type: .system)
        gallery.setTitle("Выбрать из галереи", for: .normal)
        gallery.addAction(UIAction { [weak self] _ in
            var options = PHPickerConfiguration()
            options.selectionLimit = 1
            options.filter = .any(of: [.images, .videos])
            options.preferredAssetRepresentationMode = .current
            let picker = PHPickerViewController(configuration: options)
            picker.delegate = self
            self?.present(picker, animated: true)
        }, for: .touchUpInside)
        let choose = UIButton(type:.system)
        choose.setTitle("Выбрать из файлов",for:.normal)
        choose.addAction(UIAction { [weak self] _ in
            let picker = UIDocumentPickerViewController(forOpeningContentTypes:[.image, .movie],asCopy:true)
            picker.delegate = self
            self?.present(picker,animated:true)
        },for:.touchUpInside)
        let clear = UIButton(type:.system)
        clear.setTitle("Снять баннер",for:.normal)
        clear.tintColor = .systemRed
        clear.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.revision += 1
            self.pendingBanner = nil
            self.apply.isHidden = true
            if FileManager.default.fileExists(atPath:self.file.path) {
                do { try FileManager.default.removeItem(at:self.file) } catch { self.hint.text = "Не удалось удалить файл."; return }
            }
            self.preview.image = nil
            self.hint.text = "Баннер снят"
            NotificationCenter.default.post(name:AuraGramAppearance.changed,object:nil)
        },for:.touchUpInside)
        apply.configuration = .filled()
        apply.setTitle("Установить баннер", for: .normal)
        apply.isHidden = true
        apply.addAction(UIAction { [weak self] _ in
            guard let self, let data = self.pendingBanner else { return }
            do {
                try FileManager.default.createDirectory(at: self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: self.file, options: [.atomic, .completeFileProtection])
                self.hint.text = "Баннер сохранён"
                self.apply.isHidden = true
                self.pendingBanner = nil
                NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil)
            } catch { self.hint.text = "Не удалось сохранить баннер." }
        }, for: .touchUpInside)
        let canvas = UIView()
        canvas.backgroundColor = .black
        canvas.layer.cornerRadius = 20
        canvas.clipsToBounds = true
        canvas.addSubview(preview)
        preview.translatesAutoresizingMaskIntoConstraints = false
        let sample = UILabel()
        sample.text = "Пример имени"
        sample.font = .systemFont(ofSize: 22, weight: .semibold)
        sample.textColor = .white
        sample.translatesAutoresizingMaskIntoConstraints = false
        canvas.addSubview(sample)
        shade.minimumValue = 0
        shade.maximumValue = 85
        shade.value = (UserDefaults.standard.object(forKey: shadeKey) as? NSNumber)?.floatValue ?? 42
        shade.accessibilityLabel = "Затемнение баннера"
        shade.minimumTrackTintColor = AuraGramAppearance.effectiveAccent
        shadeLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        updateShade()
        shade.addAction(UIAction { [weak self] _ in self?.updateShade() }, for: .valueChanged)
        shade.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            UserDefaults.standard.set(self.shade.value, forKey: self.shadeKey)
            NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil)
        }, for: [.touchUpInside, .touchUpOutside, .touchCancel])
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = true
        self.view.addSubview(scroll)
        let stack = UIStackView(arrangedSubviews:[canvas, hint, shadeLabel, shade, gallery, choose, apply, clear])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: canvas.topAnchor),
            preview.bottomAnchor.constraint(equalTo: canvas.bottomAnchor),
            preview.leadingAnchor.constraint(equalTo: canvas.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: canvas.trailingAnchor),
            sample.centerXAnchor.constraint(equalTo: canvas.centerXAnchor),
            sample.bottomAnchor.constraint(equalTo: canvas.bottomAnchor, constant: -20),
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -20),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -40)
        ])
        self.show(self.file)
    }
    private func updateShade() {
        preview.alpha = 1 - CGFloat(shade.value) / 100
        shadeLabel.text = "Затемнение · \(Int(shade.value.rounded())) %"
    }
    @objc private func close() { self.dismiss(animated:true) }
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if let source = urls.first { self.show(source) }
    }
    private func show(_ source: URL, temporary: Bool = false) {
        revision += 1
        let version = revision
        let motion = AuraOptions.motion
        let existing = source == file
        pendingBanner = nil
        apply.isHidden = true
        if !existing { hint.text = "Готовим предпросмотр…" }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            defer { if temporary { try? FileManager.default.removeItem(at: source) } }
            let data = auraBannerData(source)
            let image = data.flatMap { AuraOptions.gif($0, animate: motion) }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.revision == version else { return }
                guard let image, let data else {
                    if !existing { self.hint.text = "Не удалось прочитать файл. Выбери Фото, GIF до 6 МБ или видео до 60 МБ." }
                    return
                }
                self.preview.image = image
                if !existing {
                    self.pendingBanner = data
                    self.apply.isHidden = false
                    self.hint.text = "Предпросмотр · только на этом устройстве"
                }
            }
        }
    }
}

extension AuraBannerPicker: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider else { return }
        revision += 1
        let ticket = revision
        apply.isHidden = true
        pendingBanner = nil
        hint.text = "Загружаем из галереи…"
        let type: UTType = provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) ? .movie : .image
        provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { [weak self] source, _ in
            guard let source, let size = try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                  size <= 60_000_000 else {
                DispatchQueue.main.async { if self?.revision == ticket { self?.hint.text = "Не удалось открыть файл. Лимит 60 МБ." } }
                return
            }
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(source.pathExtension)
            do { try FileManager.default.copyItem(at: source, to: copy) }
            catch {
                DispatchQueue.main.async { if self?.revision == ticket { self?.hint.text = "Не удалось скопировать файл." } }
                return
            }
            DispatchQueue.main.async {
                guard let self, self.revision == ticket else { try? FileManager.default.removeItem(at: copy); return }
                self.show(copy, temporary: true)
            }
        }
    }
}

// Decode only the short silent loop used by the profile. Never persist the original video.
private func auraBannerData(_ url: URL) -> Data? {
    guard url.isFileURL, let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
          size > 0, size <= 60_000_000 else { return nil }
    if url.pathExtension.lowercased() == "gif" {
        return size <= 6_000_000 ? try? Data(contentsOf: url) : nil
    }
    if let image = CGImageSourceCreateWithURL(url as CFURL, nil) {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 1024]
        let result = NSMutableData()
        guard let frame = CGImageSourceCreateThumbnailAtIndex(image, 0, options as CFDictionary),
              let output = CGImageDestinationCreateWithData(result, UTType.gif.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(output, frame, nil)
        return CGImageDestinationFinalize(output) ? result as Data : nil
    }
    let asset = AVURLAsset(url: url)
    let seconds = asset.duration.seconds
    guard seconds.isFinite, seconds > 0 else { return nil }
    let duration = min(3.0, seconds)
    let count = max(1, Int(ceil(duration * 10)))
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: 384, height: 384)
    generator.requestedTimeToleranceBefore = CMTime(seconds: 0.045, preferredTimescale: 600)
    generator.requestedTimeToleranceAfter = generator.requestedTimeToleranceBefore
    let result = NSMutableData()
    guard let output = CGImageDestinationCreateWithData(result, UTType.gif.identifier as CFString, count, nil) else { return nil }
    let properties = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: duration / Double(count)]] as CFDictionary
    for index in 0..<count {
        let instant = CMTime(seconds: duration * Double(index) / Double(count), preferredTimescale: 600)
        guard let frame = try? generator.copyCGImage(at: instant, actualTime: nil) else { return nil }
        CGImageDestinationAddImage(output, frame, properties)
    }
    guard CGImageDestinationFinalize(output), result.length <= 6_000_000 else { return nil }
    return result as Data
}

private final class AuraUpdatesController: UIViewController {
    private var task: URLSessionDataTask?
    deinit { self.task?.cancel() }
    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = "AuraStore"
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem:.done,target:self,action:#selector(self.close))
        self.view.backgroundColor = .systemGroupedBackground
        let text = UILabel()
        text.text = "Проверяем каталог AuraStore…"
        text.numberOfLines = 0
        text.textAlignment = .center
        let open = UIButton(type:.system)
        open.setTitle("Открыть выпуск", for:.normal)
        open.isHidden = true
        let stack = UIStackView(arrangedSubviews:[text,open])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        self.view.addSubview(stack)
        NSLayoutConstraint.activate([stack.centerYAnchor.constraint(equalTo:self.view.centerYAnchor),stack.leadingAnchor.constraint(equalTo:self.view.leadingAnchor,constant:25),stack.trailingAnchor.constraint(equalTo:self.view.trailingAnchor,constant:-25)])
        guard let url = URL(string:AuraGramCloudGifts.serverURL)?.deletingLastPathComponent().appendingPathComponent("auratok/api/release") else { return }
        self.task = URLSession.shared.dataTask(with:URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:12)) { data,response,_ in
            DispatchQueue.main.async {
                guard let data, data.count < 65536, (response as? HTTPURLResponse)?.statusCode == 200,
                      let json = (try? JSONSerialization.jsonObject(with:data)) as? [String:Any] else {
                    text.text = "Не удалось проверить обновления. Открой раздел позже."
                    return
                }
                guard let path = json["auragram_url"] as? String, let file = URL(string:path), file.scheme == "https",
                      file.host == "github.com", file.user == nil, file.password == nil, file.path.hasPrefix("/meantclient/AuraStore-Releases/releases/") else {
                    text.text = "AuraGram 1.0 RC\nВ каталоге пока нет публичного выпуска."
                    return
                }
                text.text = "Установлена AuraGram 1.0 RC\nВ каталоге · " + file.lastPathComponent + "\nДля установки потребуется подпись."
                open.addAction(UIAction { _ in UIApplication.shared.open(file) },for:.touchUpInside)
                open.isHidden = false
            }
        }
        self.task?.resume()
    }
    @objc private func close() { self.dismiss(animated:true) }
}


private final class AuraVideoWallpaperPicker: UIViewController, UIDocumentPickerDelegate {
    private let account: Int64
    private let preview = UIView()
    private let hint = UILabel()
    private let dim = UISlider()
    private let save = UIButton(type: .system)
    private let player = AVQueuePlayer()
    private lazy var video = AVPlayerLayer(player: player)
    private var loop: AVPlayerLooper?
    private var selection: URL?
    private var revision = 0

    init(account: Int64) {
        self.account = account
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { return nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Видеообои"
        let colors = AuraRowStyle(AuraGramAppearance.style)
        let accent = AuraGramAppearance.effectiveAccent
        view.backgroundColor = colors.backgroundBottom
        let scroll = UIScrollView()
        let content = UIStackView()
        content.axis = .vertical
        content.spacing = 14
        scroll.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        scroll.addSubview(content)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: safe.topAnchor), scroll.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: safe.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 12),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -20),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -40)
        ])
        preview.backgroundColor = .black
        preview.layer.cornerRadius = 26
        preview.clipsToBounds = true
        preview.heightAnchor.constraint(equalToConstant: 280).isActive = true
        player.isMuted = true
        video.videoGravity = .resizeAspectFill
        preview.layer.addSublayer(video)
        content.addArrangedSubview(preview)
        for (index, text) in ["Как тебе новый фон?", "Оставляем!"].enumerated() {
            let item = UILabel()
            item.text = "   " + text + "   "
            item.font = AuraRowStyle.font(15, weight: .medium)
            item.backgroundColor = index == 0 ? colors.card : accent
            item.textColor = index == 0 ? colors.primaryText : AuraRowStyle.contrastingTextColor(for: accent)
            item.layer.cornerRadius = 17
            item.clipsToBounds = true
            item.translatesAutoresizingMaskIntoConstraints = false
            preview.addSubview(item)
            item.heightAnchor.constraint(equalToConstant: 38).isActive = true
            item.bottomAnchor.constraint(equalTo: preview.bottomAnchor, constant: index == 0 ? -62 : -16).isActive = true
            if index == 0 { item.leadingAnchor.constraint(equalTo: preview.leadingAnchor, constant: 14).isActive = true }
            else { item.trailingAnchor.constraint(equalTo: preview.trailingAnchor, constant: -14).isActive = true }
        }
        let label = UILabel()
        label.text = "Затемнение"
        label.font = AuraRowStyle.font(16, weight: .semibold)
        label.textColor = colors.primaryText
        content.addArrangedSubview(label)
        dim.minimumValue = 0.15
        dim.maximumValue = 0.85
        dim.value = AuraOptions.wallShade(account)
        dim.accessibilityLabel = label.text
        dim.tintColor = accent
        dim.addAction(UIAction { [weak self] _ in self?.updateShade() }, for: .valueChanged)
        updateShade()
        content.addArrangedSubview(dim)
        hint.textColor = colors.secondaryText
        hint.numberOfLines = 0
        hint.font = AuraRowStyle.font(14)
        hint.text = "Для личных чатов. MP4 или MOV до 15 секунд и 30 МБ. Без звука. При экономии заряда и уменьшении движения остаётся обычный фон."
        content.addArrangedSubview(hint)
        let pick = UIButton(type: .system)
        let clear = UIButton(type: .system)
        for (button, text) in [(pick, "Выбрать видео"), (save, "Применить"), (clear, "Вернуть обычный фон")] {
            button.setTitle(text, for: .normal)
            button.layer.cornerRadius = 22
            button.heightAnchor.constraint(equalToConstant: 48).isActive = true
            button.backgroundColor = button === save ? accent : colors.card
            button.setTitleColor(button === save ? AuraRowStyle.contrastingTextColor(for: accent) : colors.primaryText, for: .normal)
            button.titleLabel?.font = AuraRowStyle.font(16, weight: .semibold)
            content.addArrangedSubview(button)
        }
        save.isHidden = true
        pick.addAction(UIAction { [weak self] _ in
            let panel = UIDocumentPickerViewController(forOpeningContentTypes: [.mpeg4Movie, .quickTimeMovie], asCopy: true)
            panel.delegate = self
            self?.present(panel, animated: true)
        }, for: .touchUpInside)
        save.addAction(UIAction { [weak self] _ in self?.apply(clear: false) }, for: .touchUpInside)
        clear.addAction(UIAction { [weak self] _ in self?.apply(clear: true) }, for: .touchUpInside)
        let url = AuraOptions.videoWallURL(account)
        if FileManager.default.fileExists(atPath: url.path) { inspect(url) }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        video.frame = preview.bounds
    }
    private func updateShade() { video.opacity = 1 - dim.value }
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if let source = urls.first { inspect(source) }
    }
    private func inspect(_ url: URL) {
        revision += 1
        let ticket = revision
        save.isHidden = true
        hint.text = "Проверяем видео…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            let asset = AVURLAsset(url: url)
            let valid = size > 0 && size <= 30_000_000 && asset.isPlayable && !asset.hasProtectedContent &&
                asset.duration.seconds > 0 && asset.duration.seconds <= 15.05 && !asset.tracks(withMediaType: .video).isEmpty
            DispatchQueue.main.async {
                guard let self, self.revision == ticket else { return }
                guard valid else { self.hint.text = "Выбери доступное видео до 15 секунд и 30 МБ."; return }
                self.selection = url
                self.loop?.disableLooping()
                self.player.removeAllItems()
                self.loop = AVPlayerLooper(player: self.player, templateItem: AVPlayerItem(asset: asset))
                if AuraOptions.motion && !ProcessInfo.processInfo.isLowPowerModeEnabled { self.player.play() }
                self.hint.text = "Только в личных чатах этого аккаунта. При уменьшении движения или экономии заряда используется обычный фон."
                self.save.isHidden = false
            }
        }
    }
    private func apply(clear: Bool) {
        let url = AuraOptions.videoWallURL(account)
        do {
            if clear {
                if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
                UserDefaults.standard.removeObject(forKey: "aura.wall.dim.\(account)")
            } else {
                guard let selection else { return }
                if selection != url {
                    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    let data = try Data(contentsOf: selection, options: .mappedIfSafe)
                    guard data.count <= 30_000_000 else { hint.text = "Файл больше 30 МБ."; return }
                    try data.write(to: url, options: [.atomic, .completeFileProtection])
                }
                UserDefaults.standard.set(dim.value, forKey: "aura.wall.dim.\(account)")
            }
            player.pause()
            NotificationCenter.default.post(name: AuraOptions.wallChanged, object: nil)
            dismiss(animated: AuraOptions.motion)
        } catch { hint.text = "Не удалось изменить фон. Проверь доступ к файлу и свободное место." }
    }
}
