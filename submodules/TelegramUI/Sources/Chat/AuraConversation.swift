// SPDX-License-Identifier: GPL-3.0-only
import UIKit
import LocalAuthentication
import UserNotifications
import AudioToolbox
import AVFoundation
import Display
import TelegramCore
import SwiftSignalKit
import TelegramPresentationData
import AccountContext
import ChatPresentationInterfaceState
import ChatMessageItem
import ChatMessageItemView

final class AuraConversation: NSObject {
    private static let disk = DispatchQueue(label:"AuraGram.timeline",qos:.utility)
    private weak var owner: ChatControllerImpl?
    private var peer: EnginePeer.Id?
    private var account: Int64 = 0
    private var file: URL?
    private var loaded = false
    private var timeline = AuraTimeline()
    private var dirty = false
    private var active = false
    private var request: Disposable?
    private var nextPage: Int32? = 0
    private var loading = false
    private var generation = 0
    private var ticker: Foundation.Timer?
    private var delayTimer: Foundation.Timer?
    private weak var cancelButton: UIButton?
    private var cover: UIButton?
    private var authenticating = false
    private var clip: AVAudioPlayer?
    private var wallPlayer: AVQueuePlayer?
    private var wallLoop: AVPlayerLooper?
    private var wallSurface: UIView?
    private var wallObserver: NSKeyValueObservation?

    private func stopWallpaper() {
        wallObserver?.invalidate()
        wallObserver = nil
        wallPlayer?.pause()
        wallLoop?.disableLooping()
        wallLoop = nil
        wallPlayer = nil
        wallSurface?.removeFromSuperview()
        wallSurface = nil
    }

    @objc private func refreshWallpaper() {
        stopWallpaper()
        guard AuraGramAppearance.customChats, active, let owner, cover == nil, AuraOptions.motion,
              UIApplication.shared.applicationState == .active,
              !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
        let url = AuraOptions.videoWallURL(account)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        let host: UIView = owner.chatDisplayNode.backgroundNode.view
        let surface = UIView(frame: host.bounds)
        surface.isUserInteractionEnabled = false
        surface.isAccessibilityElement = false
        surface.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        surface.backgroundColor = .black
        surface.alpha = 0
        let player = AVQueuePlayer()
        player.isMuted = true
        let movie = AuraWallpaperMovie(frame: surface.bounds)
        movie.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        movie.video.player = player
        movie.video.videoGravity = .resizeAspectFill
        movie.alpha = CGFloat(1 - AuraOptions.wallShade(account))
        surface.addSubview(movie)
        host.addSubview(surface)
        wallSurface = surface
        wallPlayer = player
        wallObserver = movie.video.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self, weak surface] layer, _ in
            guard layer.isReadyForDisplay else { return }
            DispatchQueue.main.async {
                guard let self, let surface, surface === self.wallSurface else { return }
                UIView.animate(withDuration: 0.25) { surface.alpha = 1 }
            }
        }
        wallLoop = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        player.play()
    }
    private final class AuraWallpaperMovie: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var video: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    private var lastBatch = Date.distantPast
    private let flame = UIButton(type:.system)
    private var sharedTask: URLSessionDataTask?
    private weak var toolsPage: AuraChatTools?
    private var sharedDay: Int?
    private var shared: AuraSharedStreak?
    private var lastSentDay: Int?
    private var nextSync = Date.distantPast
    private var syncGeneration = 0

    @objc private func delivery(_ note: Notification) {
        guard let peer, let key = note.object as? String, streakPetKey(for: peer) == key,
              let state = note.userInfo?["state"] as? AuraSharedStreak,
              let day = note.userInfo?["day"] as? Int else { return }
        syncGeneration += 1
        sharedTask?.cancel()
        sharedTask = nil
        lastSentDay = day
        acceptShared(state, peer: peer, day: day)
    }

    @objc private func disconnected(_ note: Notification) {
        guard let peer, let prefix = note.object as? String, streakPetKey(for: peer).hasPrefix(prefix) else { return }
        syncGeneration += 1
        sharedTask?.cancel()
        sharedTask = nil
        shared = nil
        sharedDay = nil
        toolsPage?.pair = nil
        toolsPage?.renderChart()
        update()
    }

    private func sent(_ date: Date) {
        let day = Int(floor(date.timeIntervalSince1970 / 86400))
        if lastSentDay != day && day == Int(floor(Date().timeIntervalSince1970 / 86400)) {
            lastSentDay = day
            nextSync = .distantPast
        }
    }

    private func acceptShared(_ state: AuraSharedStreak, peer: EnginePeer.Id, day: Int) {
        guard self.peer == peer else { return }
        UserDefaults.standard.set(state.state != .inactive, forKey: streakPetKey(for: peer) + ".shared")
        toolsPage?.networkPaused = false
        let changed = sharedDay != day || shared != state || toolsPage?.pair != state
        shared = state
        sharedDay = day
        if changed, let page = toolsPage {
            page.pair = state
            page.renderChart()
        }
        let key = streakPetKey(for: peer)
        if state.checkedInToday == true {
            UserDefaults.standard.set(day, forKey: key + ".day")
        } else if state.state != .active {
            UserDefaults.standard.removeObject(forKey: key + ".day")
        }
        let reminderKey = key + ".reminder"
        if state.state == .inactive {
            AuraStreakReminder.cancel(reminderKey)
        } else if state.state == .active {
            AuraStreakReminder.schedule(reminderKey, sent: state.checkedInToday == true)
        }
        nextSync = Date().addingTimeInterval(state.state == .active && state.checkedInToday == false && lastSentDay == day ? 0 : 60)
        update()
    }

    private func syncShared() {
        guard active, cover == nil, sharedTask == nil, Date() >= nextSync, let owner, let peer,
              UserDefaults.standard.bool(forKey: streakPetKey(for: peer) + ".shared"),
              let user = owner.presentationInterfaceState.renderedPeer?.peer as? TelegramUser,
              user.id == peer, user.botInfo == nil, !user.isDeleted,
              AuraGramCloudGifts.isConnected(accountId: owner.context.account.peerId.id._internalGetInt64Value()) else { return }
        let day = Int(floor(Date().timeIntervalSince1970 / 86400))
        let report = shared?.state == .active && lastSentDay == day && (sharedDay != day || shared?.checkedInToday == false)
        nextSync = Date().addingTimeInterval(60)
        let generation = syncGeneration
        sharedTask = AuraGramCloudGifts.sharedStreak(account: owner.context.account, peer: user, action: report ? .checkIn : nil) { [weak self] result in
            guard let self, self.syncGeneration == generation else { return }
            self.sharedTask = nil
            if case let .success(state) = result {
                self.acceptShared(state, peer: peer, day: day)
            } else {
                // A failed refresh must not replace the pair's counter with the local history.
                self.toolsPage?.networkPaused = true
                self.nextSync = Date().addingTimeInterval(30)
            }
        }
    }
    private var motion: UIMotionEffectGroup?
    private var visible: [(Int32,String)] = []
    private var started = Date()
    private func streakPetKey(for peer: EnginePeer.Id) -> String {
        "AuraGram.streakPet.\(account).\(peer.toInt64())"
    }

    private var locked: Bool { peer.map { AuraContacts.locked(account,$0.toInt64()) } ?? false }

    override init() {
        super.init()
        for name in [UIApplication.didBecomeActiveNotification, UIAccessibility.reduceMotionStatusDidChangeNotification, Notification.Name.NSProcessInfoPowerStateDidChange, AuraOptions.wallChanged] {
            NotificationCenter.default.addObserver(self, selector: #selector(refreshWallpaper), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(delivery(_:)), name: AuraGramCloudGifts.streakDelivered, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(disconnected(_:)), name: AuraGramCloudGifts.streakDisconnected, object: nil)
        NotificationCenter.default.addObserver(self,selector:#selector(background),name:UIApplication.didEnterBackgroundNotification,object:nil)
        NotificationCenter.default.addObserver(self,selector:#selector(background),name:UIApplication.willResignActiveNotification,object:nil)
    }
    deinit { stopWallpaper(); sharedTask?.cancel(); ticker?.invalidate(); delayTimer?.invalidate(); request?.dispose() }
    func attach(_ owner:ChatControllerImpl) {
        guard case let .peer(id) = owner.chatLocation, id.namespace == Namespaces.Peer.CloudUser, id != owner.context.account.peerId else { return }
        if case .messageOptions = owner.presentationInterfaceState.subject { return }
        if case .customChatContents = owner.presentationInterfaceState.subject { return }
        self.owner = owner
        self.peer = id
        account = owner.context.account.peerId.toInt64()
        if locked { conceal() }
        guard file == nil else { return }
        let dir = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("AuraHistory", isDirectory:true)
        let url = dir.appendingPathComponent("\(account)-\(id.toInt64()).json")
        file = url
        Self.disk.async { [weak self, dir] in
            var directory = dir
            try? FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
            var options = URLResourceValues()
            options.isExcludedFromBackup = true
            try? directory.setResourceValues(options)
            let saved = (try? Data(contentsOf:url)).flatMap { try? JSONDecoder().decode(AuraTimeline.self,from:$0) }
            DispatchQueue.main.async {
                guard let self else { return }
                self.timeline = saved ?? AuraTimeline()
                self.loaded = true
                if self.active { self.begin() }
            }
        }
        flame.addTarget(self,action:#selector(openFlame),for:.touchUpInside)
        flame.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(holdFlame(_:))))
        flame.accessibilityHint = "Нажми для просмотра серии. Удерживай для инструментов чата."
        flame.titleLabel?.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
        flame.titleLabel?.adjustsFontSizeToFitWidth = true
        flame.titleLabel?.minimumScaleFactor = 0.64
        owner.chatTitleView?.streakControl = flame
        if let cover { owner.view.bringSubviewToFront(cover) }
        update()
    }
    private var pausedAt: TimeInterval?
    func resume() {
        guard let owner else { return }
        active = true
        if let pausedAt, locked {
            let mode = AuraOptions.choice("chatLockTime")
            let interval: TimeInterval = mode == 1 ? 30 : (mode == 2 ? 120 : 0)
            if ProcessInfo.processInfo.systemUptime - pausedAt >= interval { conceal() }
        }
        pausedAt = nil
        if let cover { owner.view.bringSubviewToFront(cover) }
        started = Date()
        refreshWallpaper()
        if loaded { begin() }
        if AuraOptions.motion && AuraGramAppearance.modBool("parallax") && motion == nil {
            let group = UIMotionEffectGroup()
            group.motionEffects = [UIInterpolatingMotionEffect(keyPath:"center.x",type:.tiltAlongHorizontalAxis), UIInterpolatingMotionEffect(keyPath:"center.y", type:.tiltAlongVerticalAxis)].map { effect in
                effect.minimumRelativeValue = -6
                effect.maximumRelativeValue = 6
                return effect
            }
            owner.chatDisplayNode.backgroundNode.view.addMotionEffect(group)
            motion = group
        }
    }
    func pause() {
        if active { pausedAt = ProcessInfo.processInfo.systemUptime }
        active = false
        stopWallpaper()
        if locked && AuraOptions.choice("chatLockTime") == 0 { conceal() }
        clip?.stop()
        ticker?.invalidate()
        cancel()
        stopHistory()
        if let motion { owner?.chatDisplayNode.backgroundNode.view.removeMotionEffect(motion); self.motion = nil }
        flush()
    }
    @objc private func background() {
        stopWallpaper()
        cancel()
        clip?.stop()
        stopHistory()
        if locked {
            if let navigation = owner?.presentedViewController as? UINavigationController, navigation.viewControllers.first is AuraChatTools { navigation.dismiss(animated:false) }
            conceal()
        }
        flush()
    }
    private func flush() {
        guard dirty, let file else { return }
        dirty = false
        let state = timeline
        Self.disk.async {
            guard let data = try? JSONEncoder().encode(state) else { return }
            try? data.write(to:file,options:[.atomic,.completeFileProtection])
        }
    }
    private func begin() {
        guard let owner, let peer, cover == nil, active else { return }
        ticker?.invalidate()
        scan()
        ticker = Foundation.Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in self?.scan() }
        guard !loading, -lastBatch.timeIntervalSinceNow > 180 else { return }
        lastBatch = Date()
        request = (AuraHistory.page(account:owner.context.account,peerId:peer) |> deliverOnMainQueue).start(next:{ [weak self] rows in
            guard let self, let rows else { return }
            if self.nextPage == 0 { self.nextPage = rows.next }
            for row in rows.entries {
                if !row.incoming { self.sent(Date(timeIntervalSince1970:Double(row.timestamp))) }
                if self.timeline.record(id:row.id,date:Date(timeIntervalSince1970:Double(row.timestamp)),incoming:row.incoming) { self.dirty = true }
            }
            self.update()
            self.flush()
        })
    }
    private func stopHistory() {
        request?.dispose()
        generation += 1
        loading = false
        toolsPage?.isCounting = false
    }
    // A user-initiated batch is bounded. Stop on dismissal, background, or a request failure.
    private func older(_ page:AuraChatTools, remaining:Int, generation:Int) {
        guard self.generation == generation, active, let owner, let peer, let offset = nextPage, cover == nil else { return }
        page.title = "Подсчёт · \(timeline.count)"
        loading = true
        page.isCounting = true
        request?.dispose()
        request = (AuraHistory.page(account:owner.context.account,peerId:peer,before:offset) |> deliverOnMainQueue).start(next:{ [weak self,weak page] result in
            guard let self, self.generation == generation else { return }
            guard let page, page.viewIfLoaded?.window != nil else { self.stopHistory(); return }
            guard let result else { self.stopHistory(); page.title = "Пауза · попробуй позже"; return }
            for row in result.entries {
                if self.timeline.count >= 30000 { break }
                if self.timeline.record(id:row.id,date:Date(timeIntervalSince1970:Double(row.timestamp)),incoming:row.incoming) { self.dirty = true }
            }
            self.nextPage = result.next.flatMap { offset == 0 || $0 < offset ? $0 : nil }
            self.update()
            page.canContinue = self.nextPage != nil && self.timeline.count < 30000
            page.days = self.timeline.days
            page.count = self.timeline.streak(today:AuraTimeline.day(Date()))
            let more = remaining > 1 && page.canContinue
            if !more || remaining % 5 == 0 { page.renderChart() }
            if more {
                DispatchQueue.main.asyncAfter(deadline:.now()+0.85) { [weak self, weak page] in
                    guard let page else { self?.stopHistory(); return }
                    self?.older(page,remaining:remaining-1,generation:generation)
                }
            } else {
                self.loading = false
                page.isCounting = false
                self.flush()
                page.title = self.nextPage == nil ? "До начала переписки" : "Учтено · \(self.timeline.count)"
            }
        })
    }
    func openText(in controller: ChatControllerImpl, message: EngineRawMessage, original: String) {
        guard cover == nil, UIApplication.shared.applicationState == .active,
              !controller.presentationInterfaceState.copyProtectionEnabled else { return }
        var allowed = false
        controller.chatDisplayNode.historyNode.forEachVisibleMessageItemNode { node in
            guard let current = node.item?.message, current.id == message.id, current.text == original,
                  !current.isCopyProtected(),
                  !current.attributes.contains(where: { $0 is AutoremoveTimeoutMessageAttribute || $0 is AutoclearTimeoutMessageAttribute }) else { return }
            allowed = true
        }
        guard allowed else { return }
        let history = peer == message.id.peerId && AuraGramAppearance.modBool("revisions") ? timeline.history(message.id.id) : []
        let panel = AuraMessageReader(text: original, history: history)
        controller.present(AuraPanelNavigation(panel: panel), animated: AuraOptions.motion)
    }

    private func scan() {
        guard let owner, let peer, cover == nil, active, UIApplication.shared.applicationState == .active else { return }
        let save = AuraGramAppearance.modBool("revisions")
        if !save && timeline.hasText { timeline.clearText(); dirty = true }
        visible = []
        owner.chatDisplayNode.historyNode.forEachVisibleMessageItemNode { node in
            guard let message = node.item?.message, message.id.peerId == peer,
                  message.id.namespace == Namespaces.Message.Cloud, message.id.id > 0 else { return }
            let id = message.id.id
            if owner.presentationInterfaceState.copyProtectionEnabled || message.isCopyProtected() || message.attributes.contains(where: { $0 is AutoremoveTimeoutMessageAttribute || $0 is AutoclearTimeoutMessageAttribute }) {
                if !self.timeline.history(id).isEmpty { self.timeline.removeText(id); self.dirty = true }
                return
            }
            guard !message.media.contains(where:{ $0 is TelegramMediaAction }) else { return }
            let text = message.media.isEmpty ? message.text : ""
            if !text.isEmpty { self.visible.append((id,text)) }
            let incoming = message.flags.contains(.Incoming)
            let date = Date(timeIntervalSince1970:Double(message.timestamp))
            if !incoming { self.sent(date) }
            let fresh = !self.timeline.contains(id) && date > self.started && abs(date.timeIntervalSinceNow) < 4
            if self.timeline.record(id:id,date:date,incoming:incoming,text:save ? text : nil,edited:message.attributes.contains(where:{ $0 is EditedMessageAttribute })) { self.dirty = true }
            if fresh {
                let sound = AuraOptions.choice(incoming ? "inSound" : "outSound")
                if sound == 3 {
                    let file = AuraOptions.soundURL(incoming ? "inSound" : "outSound")
                    DispatchQueue.global(qos:.userInitiated).async { [weak self] in
                        guard let data = try? Data(contentsOf:file),let clip = try? AVAudioPlayer(data:data) else { return }
                        DispatchQueue.main.async {
                            guard let self, self.active, self.cover == nil, UIApplication.shared.applicationState == .active else { return }
                            self.clip = clip
                            clip.play()
                        }
                    }
                } else if sound > 0 { AudioServicesPlaySystemSound(sound == 1 ? 1104 : 1057) }
            }
        }
        syncShared()
        update()
        flush()
    }
    private func update() {
        let day = AuraTimeline.day(Date())
        let n = timeline.streak(today:day)
        if let peer, n >= 7 {
            let threshold = n >= 30 ? 30 : 7
            let key = streakPetKey(for: peer) + ".best"
            let defaults = UserDefaults.standard
            if defaults.integer(forKey: key) < threshold { defaults.set(threshold, forKey: key) }
        }
        let activePair = shared?.state == .active ? shared : nil
        let count = activePair?.streak ?? n
        let needsReply = activePair?.checkedInToday.map { !$0 } ?? (timeline.days[day]?.both != true)
        let lit = count >= 3
        let color = lit ? (needsReply ? UIColor.systemOrange : UIColor(red: 1, green: 0.32, blue: 0.09, alpha: 1)) : UIColor.systemGray
        let value = " \(count)"
        if flame.tintColor != color || flame.image(for: .normal) == nil {
            flame.setImage(UIImage(systemName: "flame.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .bold)), for: .normal)
            flame.tintColor = color
            flame.setTitleColor(color, for: .normal)
            flame.imageView?.layer.shadowColor = color.cgColor
            flame.imageView?.layer.shadowRadius = 4
            flame.imageView?.layer.shadowOffset = .zero
            flame.imageView?.layer.shadowOpacity = lit ? 0.55 : 0
            flame.imageView?.clipsToBounds = false
        }
        if flame.title(for:.normal) != value {
            flame.setTitle(value,for:.normal)
            if count >= 3 && AuraOptions.motion {
                let pop = CAKeyframeAnimation(keyPath: "transform.scale")
                pop.values = [0.94,1.12,1]
                pop.duration = 0.32
                flame.layer.add(pop,forKey:"aura.streak")
            }
        }
        flame.accessibilityLabel = "Огонёк и питомец. Серия \(count) дн."
    }
    func countdown(_ chat:ChatControllerImpl, seconds:Int, send:@escaping () -> Void) {
        guard delayTimer == nil else { return }
        let button = UIButton(type:.system)
        button.tintColor = .white
        button.backgroundColor = .systemBlue
        button.layer.cornerRadius = 21
        button.titleLabel?.font = .systemFont(ofSize:15,weight:.bold)
        button.addTarget(self,action:#selector(cancel),for:.touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        chat.view.addSubview(button)
        NSLayoutConstraint.activate([button.centerXAnchor.constraint(equalTo:chat.view.centerXAnchor),button.heightAnchor.constraint(equalToConstant:42),button.widthAnchor.constraint(equalToConstant:220),button.topAnchor.constraint(equalTo:chat.view.safeAreaLayoutGuide.topAnchor,constant:94)])
        cancelButton = button
        var left = seconds
        button.setTitle("Отменить отправку · \(left) с",for:.normal)
        delayTimer = Foundation.Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self,weak chat,weak button] timer in
            guard let self, chat?.view.window != nil, UIApplication.shared.applicationState == .active, self.cover == nil else {
                timer.invalidate()
                self?.cancel()
                return
            }
            left -= 1
            if left <= 0 { self.cancel(); send() }
            else { button?.setTitle("Отменить отправку · \(left) с",for:.normal) }
        }
    }
    @objc private func cancel() {
        delayTimer?.invalidate()
        delayTimer = nil
        cancelButton?.removeFromSuperview()
    }
    @objc private func conceal() {
        stopWallpaper()
        guard let owner, cover == nil else { return }
        cancel()
        owner.view.endEditing(true)
        let shield = UIButton(frame:owner.view.bounds)
        owner.chatDisplayNode.historyNode.view.accessibilityElementsHidden = true
        shield.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        if locked {
            shield.backgroundColor = UIColor(red:0.05,green:0.09,blue:0.16,alpha:1)
        } else {
            let blur = UIVisualEffectView(effect:UIBlurEffect(style:.systemThickMaterialDark))
            blur.frame = shield.bounds
            blur.autoresizingMask = shield.autoresizingMask
            blur.isUserInteractionEnabled = false
            shield.insertSubview(blur,at:0)
        }
        shield.setTitle(locked ? "Разблокировать чат" : "Показать переписку",for:.normal)
        shield.addTarget(self,action:#selector(unlock),for:.touchUpInside)
        shield.accessibilityViewIsModal = true
        owner.view.addSubview(shield)
        cover = shield
    }
    private func verify(_ completion:@escaping () -> Void) {
        guard !authenticating else { return }
        authenticating = true
        let ctx = LAContext()
        ctx.evaluatePolicy(.deviceOwnerAuthentication,localizedReason:"Доступ к чату AuraGram") { [weak self] success,_ in
            DispatchQueue.main.async {
                self?.authenticating = false
                if success { completion() }
                else { self?.cover?.setTitle("Повторить проверку",for:.normal) }
            }
        }
    }
    private func updateLock(enabled: Bool, for id: Int64) {
        self.verify { [weak self] in
            guard let self, self.peer?.toInt64() == id else { return }
            AuraContacts.setLocked(self.account, id, enabled)
            if enabled { self.conceal() } else { self.unlock() }
        }
    }

    @objc private func unlock() {
        let reveal: () -> Void = { [weak self] in
            guard let self, self.active else { return }
            self.cover?.removeFromSuperview()
            self.cover = nil
            self.refreshWallpaper()
            self.owner?.chatDisplayNode.historyNode.view.accessibilityElementsHidden = false
            if self.loaded { self.begin() }
        }
        if locked { verify(reveal) } else { reveal() }
    }
    @objc private func openFlame() { tools(openPet: true) }
    @objc private func holdFlame(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { tools(openPet: false) }
    }
    private func tools(openPet: Bool) {
        guard let owner, let peer, cover == nil, loaded else { return }
        scan()
        let id = peer.toInt64()
        let page = AuraChatTools(style:.insetGrouped)
        toolsPage = page
        page.pair = shared
        page.canContinue = nextPage != nil && timeline.count < 30000
        page.toggleCount = { [weak self, weak page] in
            guard let self, let page, self.peer == peer, self.cover == nil else { return }
            if self.loading {
                self.stopHistory()
                self.flush()
                page.renderChart()
                page.title = "Пауза · \(self.timeline.count)"
            } else if page.canContinue {
                self.stopHistory()
                self.older(page, remaining: 300, generation: self.generation)
            }
        }
        let favorite = AuraContacts.favorites(account)[String(id)] != nil
        let user = owner.presentationInterfaceState.renderedPeer?.peer as? TelegramUser
        let name = user?.firstName ?? user?.lastName ?? user?.username ?? "Чат"
        let today = AuraTimeline.day(Date())
        page.days = timeline.days
        page.count = timeline.streak(today:today)
        page.onClose = { [weak self] in self?.stopHistory(); self?.flush() }
        let showPet: (Bool) -> Void = { [weak self,weak page,weak owner] animated in
                guard let owner else { return }
                guard let self, self.peer == peer, self.cover == nil, let navigation = page?.navigationController else { return }
                let days = self.timeline.streak(today: AuraTimeline.day(Date()))
                let sharedUser = user.flatMap { $0.id == peer && $0.botInfo == nil && !$0.isDeleted ? $0 : nil }
                let sharedRequest: AuraStreakPetController.SharedRequest? = sharedUser.map { user in
                    let account = owner.context.account
                    return { action, completion in
                        AuraGramCloudGifts.sharedStreak(account: account, peer: user, action: action, completion: completion)
                    }
                }
                let pet = AuraStreakPetController(settingsKey: self.streakPetKey(for: peer), streakDays: days, sharedRequest: sharedRequest)
                pet.onShared = { [weak self] state in
                    guard let self else { return }
                    self.syncGeneration += 1
                    self.sharedTask?.cancel()
                    self.sharedTask = nil
                    self.acceptShared(state, peer: peer, day: Int(floor(Date().timeIntervalSince1970 / 86400)))
                    self.syncShared()
                }
                navigation.pushViewController(pet, animated: animated && AuraOptions.motion)
        }
        page.rows = [
            ("flame.fill","Огонёк и питомец", { showPet(true) }),
            ("eye.slash.fill","Размыть чат",{ [weak page, weak self] in
                page?.dismiss(animated: AuraOptions.motion) { [weak self] in self?.conceal() }
            }),
            ("arrow.up.to.line","К первому сообщению",{ [weak owner, weak self, weak page] in
                guard let owner, let self else { return }
                page?.title = "Поиск…"
                self.stopHistory()
                self.request = (AuraHistory.page(account:owner.context.account,peerId:peer,first:true) |> deliverOnMainQueue).start(next:{ [weak owner, weak page] items in
                    guard let row = items?.entries.first else { page?.title = "Начало не найдено"; return }
                    page?.dismiss(animated:true) {
                        owner?.navigateToMessage(from:nil,to:.index(EngineMessage.Index(id:EngineMessage.Id(peerId:peer,namespace:Namespaces.Message.Cloud,id:row.id),timestamp:row.timestamp)),scrollPosition:.bottom(0.0),rememberInStack:false,forceInCurrentChat:true,animated:true,completion:nil)
                    }
                })
            }),
            (favorite ? "star.slash" : "star",favorite ? "Убрать из избранных" : "В избранные собеседники",{ [weak self,weak page] in
                guard let self else { return }
                AuraContacts.toggle(self.account,id:id,name:name)
                page?.dismiss(animated:true)
            }),
            ("lock.shield",locked ? "Снять блокировку чата" : "Защитить вход в чат",{ [weak self, weak page] in
                guard let wasLocked = self?.locked else { return }
                page?.dismiss(animated: true) {
                    self?.updateLock(enabled: !wasLocked, for: id)
                }
            }),
            ("trash","Очистить статистику и правки",{ [weak self,weak page] in
                let alert = AuraDialog(title:"Очистить данные этого чата?",message:"Серия начнёт считаться заново по доступной истории.")
                alert.addAction(AuraDialogAction(title:"Отмена",style:.cancel))
                alert.addAction(AuraDialogAction(title:"Очистить",style:.destructive) { _ in
                    guard let self else { return }
                    self.stopHistory()
                    self.nextPage = 0
                    self.timeline = AuraTimeline()
                    self.dirty = true
                    self.flush()
                    self.update()
                    page?.dismiss(animated:true)
                })
                page?.present(alert, animated: false)
            })
        ]
        for (key,text) in visible.sorted(by:{ $0.0 > $1.0 }) {
            let entries = timeline.history(key)
            page.messages.append((entries.count > 1 ? "clock.arrow.circlepath" : "text.cursor",text,{ [weak page] in
                let viewer = AuraMessageReader(text: text, history: entries, showHistory: true)
                page?.navigationController?.pushViewController(viewer, animated: AuraOptions.motion)
            }))
        }
        let nav = AuraPanelNavigation(panel: page)
        if openPet { showPet(false) }
        owner.present(nav, animated: AuraOptions.motion) { [weak self, weak page] in
            guard let self, let page, self.peer == peer, self.cover == nil, !self.loading,
                  self.nextPage != nil, self.timeline.count < 30000 else { return }
            self.stopHistory()
            self.older(page, remaining: 10, generation: self.generation)
        }
    }
}


enum AuraStreakReminder {
    static func start() { _ = observers }
    private static let observers: [NSObjectProtocol] = [
        NotificationCenter.default.addObserver(forName: AuraGramCloudGifts.streakDisconnected, object: nil, queue: .main) { note in
            guard let prefix = note.object as? String else { return }
            let center = UNUserNotificationCenter.current()
            center.getPendingNotificationRequests { items in
                let keys = items.map { $0.identifier }.filter { $0.hasPrefix(prefix) && $0.hasSuffix(".reminder") }
                center.removePendingNotificationRequests(withIdentifiers: keys)
            }
        },
        NotificationCenter.default.addObserver(forName: AuraGramCloudGifts.streakDelivered, object: nil, queue: .main) { note in
            guard let key = note.object as? String else { return }
            schedule(key + ".reminder", sent: true)
        }
    ]

    static func cancel(_ key: String) {
        UserDefaults.standard.removeObject(forKey: key)
        UserDefaults.standard.removeObject(forKey: key + ".ticket")
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [key])
    }

    static func schedule(_ key: String, sent: Bool, failed: (() -> Void)? = nil) {
        let defaults = UserDefaults.standard
        let hours = defaults.integer(forKey: key)
        guard hours == 1 || hours == 3 else { return }
        let now = Date()
        let ticket = "\(Int(floor(now.timeIntervalSince1970 / 86400)) + (sent ? 1 : 0))-\(hours)"
        guard defaults.string(forKey: key + ".ticket") != ticket else { return }
        let target = AuraTimeline.reminderTime(now: now, sentToday: sent, hoursBeforeReset: hours)
        let interval = target.timeIntervalSince(now)
        guard interval > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Огонёк"
        content.body = "Проверьте общую серию до конца дня."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        defaults.set(ticket, forKey: key + ".ticket")
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: key, content: content, trigger: trigger)) { error in
            guard error != nil else { return }
            DispatchQueue.main.async {
                guard defaults.string(forKey: key + ".ticket") == ticket else { return }
                cancel(key)
                failed?()
            }
        }
    }
}

private final class AuraStreakPetController: UITableViewController {
    @objc private func closeFlame() { dismiss(animated: AuraOptions.motion) }
    private enum Outfit: String, CaseIterable {
        case ember, cap, cosmic

        var title: String {
            switch self {
            case .ember: return "Искра"
            case .cap: return "Искра в шапке"
            case .cosmic: return "Космическая искра"
            }
        }

        var unlockDay: Int {
            switch self {
            case .ember: return 0
            case .cap: return 7
            case .cosmic: return 30
            }
        }
    }

    private let settingsKey: String
    private let streakDays: Int
    private let unlockedDays: Int
    typealias SharedRequest = (AuraSharedStreak.Action?, @escaping (Result<AuraSharedStreak, Error>) -> Void) -> URLSessionDataTask?
    private let sharedRequest: SharedRequest?
    var onShared: ((AuraSharedStreak) -> Void)?
    private var sharedMode = false
    private var sharedLoading = false
    private var sharedState: AuraSharedStreak?
    private var sharedError: String?
    private var sharedTask: URLSessionDataTask?
    private var outfit: Outfit
    private let scene = UIView()
    private let glow = CAGradientLayer()
    private var firstLayout = true

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let top = view.safeAreaInsets.top
        if tableView.contentInset.top != top || tableView.contentInset.bottom != view.safeAreaInsets.bottom {
            tableView.contentInset = UIEdgeInsets(top: top, left: 0, bottom: view.safeAreaInsets.bottom, right: 0)
        }
        if firstLayout && top > 0 {
            firstLayout = false
            tableView.setContentOffset(CGPoint(x: 0, y: -top), animated: false)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glow.frame = scene.bounds
        CATransaction.commit()
    }
    private let mascot = MascotView()
    private let status = UILabel()

    init(settingsKey: String, streakDays: Int, sharedRequest: SharedRequest?) {
        self.sharedRequest = sharedRequest
        let defaults = UserDefaults.standard
        self.settingsKey = settingsKey
        self.streakDays = streakDays
        let unlockedDays = max(streakDays, defaults.integer(forKey: settingsKey + ".best"))
        self.unlockedDays = unlockedDays
        let saved = defaults.string(forKey: settingsKey + ".outfit").flatMap(Outfit.init(rawValue:))
        self.outfit = saved.flatMap { $0.unlockDay <= unlockedDays ? $0 : nil } ?? .ember
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { return nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Огонёк"
        navigationItem.largeTitleDisplayMode = .never
        tableView.contentInsetAdjustmentBehavior = .never
        tableView.contentInset = .zero
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(closeFlame))
        tableView.backgroundColor = AuraRowStyle(AuraGramAppearance.style).backgroundBottom
        tableView.tintColor = AuraGramAppearance.effectiveAccent
        sharedMode = sharedRequest != nil && UserDefaults.standard.bool(forKey: settingsKey + ".shared")
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        let header = UIView(frame: CGRect(x: 0, y: 0, width: tableView.bounds.width, height: 258))
        scene.translatesAutoresizingMaskIntoConstraints = false
        scene.backgroundColor = UIColor(red: 0.16, green: 0.085, blue: 0.10, alpha: 1)
        scene.layer.cornerCurve = .continuous
        scene.clipsToBounds = true
        glow.type = .radial
        glow.colors = [UIColor.systemOrange.withAlphaComponent(0.42).cgColor, UIColor.clear.cgColor]
        glow.startPoint = CGPoint(x: 0.5, y: 0.36)
        glow.endPoint = CGPoint(x: 1, y: 0.9)
        scene.layer.insertSublayer(glow, at: 0)
        scene.layer.cornerRadius = 24
        header.addSubview(scene)
        mascot.translatesAutoresizingMaskIntoConstraints = false
        mascot.backgroundColor = .clear
        mascot.isOpaque = false
        scene.addSubview(mascot)
        status.translatesAutoresizingMaskIntoConstraints = false
        status.font = .systemFont(ofSize: 16, weight: .semibold)
        status.adjustsFontForContentSizeCategory = true
        status.textAlignment = .center
        status.numberOfLines = 0
        status.textColor = .white
        scene.addSubview(status)
        NSLayoutConstraint.activate([
            scene.topAnchor.constraint(equalTo: header.topAnchor, constant: 12),
            scene.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 18),
            scene.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -18),
            scene.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -8),
            mascot.topAnchor.constraint(equalTo: scene.topAnchor, constant: 9),
            mascot.centerXAnchor.constraint(equalTo: scene.centerXAnchor),
            mascot.widthAnchor.constraint(equalToConstant: 144),
            mascot.heightAnchor.constraint(equalToConstant: 144),
            status.topAnchor.constraint(equalTo: mascot.bottomAnchor, constant: 5),
            status.leadingAnchor.constraint(equalTo: scene.leadingAnchor, constant: 12),
            status.trailingAnchor.constraint(equalTo: scene.trailingAnchor, constant: -12),
            status.bottomAnchor.constraint(lessThanOrEqualTo: scene.bottomAnchor, constant: -8)
        ])
        tableView.tableHeaderView = header
        renderOutfit()
        NotificationCenter.default.addObserver(self, selector: #selector(updateMotion), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        updateMotion()
        if sharedMode { loadShared() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        mascot.layer.removeAnimation(forKey: "aura.pet.bounce")
    }

    @objc private func updateMotion() {
        mascot.layer.removeAnimation(forKey: "aura.pet.bounce")
        guard viewIfLoaded?.window != nil, AuraOptions.motion, !UIAccessibility.isReduceMotionEnabled else { return }
        let float = CABasicAnimation(keyPath: "transform.translation.y")
        float.fromValue = 2
        float.toValue = -5
        float.duration = 0.9
        float.autoreverses = true
        float.repeatCount = .infinity
        float.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        mascot.layer.add(float, forKey: "aura.pet.bounce")
    }

    deinit { sharedTask?.cancel() }

    private var activeSharedState: AuraSharedStreak? {
        guard sharedMode, sharedState?.state == .active else { return nil }
        return sharedState
    }

    private var visibleOutfit: Outfit {
        if let state = activeSharedState, let outfit = state.outfit {
            return Outfit(rawValue: outfit.rawValue) ?? .ember
        }
        return sharedMode ? .ember : outfit
    }

    private func renderOutfit() {
        mascot.outfit = visibleOutfit
        let days = activeSharedState?.streak ?? streakDays
        let progress = days < 3 ? "\(days) из 3 дней" : "\(days) дн. подряд"
        if let state = activeSharedState {
            let hint = state.checkedInToday == true ? "Твоё сообщение засчитано" : "Напиши сегодня, чтобы сохранить серию"
            status.text = "🔥  \(progress)\n\(hint)"
        } else if sharedMode {
            switch sharedState?.state {
            case .pending?: status.text = "Ждём второго участника\nПусть откроет огонёк и подтвердит участие"
            case .inactive?: status.text = "Начните общую серию\nПодтвердите участие вдвоём"
            default: status.text = sharedError == nil ? "Проверяем серию…" : "Серия пока недоступна"
            }
        } else {
            status.text = "\(progress)\nОбменивайтесь сообщениями каждый день"
        }
    }

    private func loadShared(_ action: AuraSharedStreak.Action? = nil) {
        guard sharedMode, !sharedLoading, let sharedRequest else { return }
        sharedLoading = true
        sharedError = nil
        tableView.reloadData()
        sharedTask = sharedRequest(action) { [weak self] result in
            guard let self else { return }
            self.sharedTask = nil
            self.sharedLoading = false
            switch result {
            case let .success(state):
                self.sharedState = state
                self.onShared?(state)
            case let .failure(error):
                self.sharedState = nil
                self.sharedError = (error as NSError).code == 401
                    ? "Войдите в AuraGram, чтобы открыть общую серию."
                    : "Не удалось обновить общую серию. Можно повторить или вернуться к локальному питомцу."
            }
            self.renderOutfit()
            self.tableView.reloadData()
        }
    }

    private enum SharedRow { case mode, refresh, consent, revoke, reminder, restore }
    private var sharedRows: [SharedRow] {
        guard sharedRequest != nil else { return [] }
        guard sharedMode else { return [.mode] }
        guard let sharedState else { return [.mode, .refresh] }
        switch sharedState.state {
        case .inactive: return [.mode, .consent, .refresh]
        case .pending: return [.mode, .revoke, .refresh]
        case .active:
            var rows: [SharedRow] = [.reminder, .refresh, .mode, .revoke]
            if (sharedState.restoreDays ?? 0) >= 3 { rows.insert(.restore, at: 0) }
            return rows
        }
    }

    private func confirmShared(title: String, message: String, button: String, destructive: Bool = false, proceed: @escaping () -> Void) {
        let alert = AuraDialog(title: title, message: message, actions: [
            (button, !destructive, destructive, proceed),
            ("Отмена", false, false, nil)
        ])
        present(alert, animated: AuraOptions.motion)
    }

    private func reminders() {
        let key = settingsKey + ".reminder"
        let dialog = AuraDialog(title: "Напоминание об огоньке", message: "После синхронизации поставим одно напоминание до полуночи UTC. Если вы уже написали, напомним завтра. Имя и текст чата останутся скрыты.")
        for hours in [3, 1] {
            dialog.addAction(AuraDialogAction(title: hours == 3 ? "За 3 часа" : "За час", style: .default) { [weak self] _ in
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    DispatchQueue.main.async {
                        guard let self, let state = self.activeSharedState else { return }
                        let failed: () -> Void = { [weak self] in
                            self?.sharedError = "Напоминание не установлено. Проверьте разрешение на уведомления в настройках iPhone."
                            self?.tableView.reloadData()
                        }
                        AuraStreakReminder.cancel(key)
                        guard granted else { failed(); return }
                        UserDefaults.standard.set(hours, forKey: key)
                        AuraStreakReminder.schedule(key, sent: state.checkedInToday == true, failed: failed)
                        self.sharedError = nil
                        self.tableView.reloadData()
                    }
                }
            })
        }
        dialog.addAction(AuraDialogAction(title: "Выключить", style: .destructive) { [weak self] _ in
            AuraStreakReminder.cancel(key)
            self?.sharedError = nil
            self?.tableView.reloadData()
        })
        dialog.addAction(AuraDialogAction(title: "Отмена", style: .cancel))
        present(dialog, animated: false)
    }

    private func selectShared(_ row: SharedRow) {
        switch row {
        case .mode:
            if sharedMode {
                sharedMode = false
                sharedState = nil
                sharedError = nil
                renderOutfit()
                tableView.reloadData()
            } else {
                confirmShared(title: "Общая серия", message: "Чтобы проверить статус, AuraGram использует ID собеседника и ваш вход в AuraGram. Сообщения и история чата не передаются. Проверка не подключает общую серию.", button: "Проверить") { [weak self] in
                    guard let self else { return }
                    self.sharedMode = true
                    self.renderOutfit()
                    self.loadShared()
                }
            }
        case .restore:
            guard let days = activeSharedState?.restoreDays else { return }
            confirmShared(title: "Вернуть огонёк?", message: "После перерыва вы снова написали друг другу. Вернём \(days) дн. и добавим сегодняшний день. Пропущенный день не засчитывается.", button: "Восстановить") { [weak self] in
                self?.loadShared(.restore)
            }
        case .reminder: reminders()
        case .refresh: loadShared()
        case .consent:
            confirmShared(title: "Подключить общую серию?", message: "Общий питомец появится только после согласия обоих. Когда оба напишут в чат за день по UTC, серия продлится автоматически. На сервер передаётся факт отправки за день без текста и вложений. Наряд общий.", button: "Подключить") { [weak self] in
                self?.loadShared(.consent)
            }
        case .revoke:
            confirmShared(title: "Отключить общую серию?", message: "Это отменит ваше согласие. Если серия уже активна, общие дни и наряды сбросятся у обоих. Локальный питомец не изменится.", button: "Отключить", destructive: true) { [weak self] in
                self?.loadShared(.revoke)
            }
        }
    }

    private func sharedTitle(_ row: SharedRow) -> String {
        switch row {
        case .restore: return "Вернуть серию · \(activeSharedState?.restoreDays ?? 0) дн."
        case .reminder:
            let lead = UserDefaults.standard.integer(forKey: settingsKey + ".reminder")
            return lead == 0 ? "Настроить напоминание" : (lead == 1 ? "Напомнить за час" : "Напомнить за 3 часа")
        case .mode: return sharedMode ? "К локальному питомцу" : "Открыть общую серию"
        case .refresh: return sharedLoading ? "Загрузка…" : "Обновить статус"
        case .consent: return "Согласиться на общую серию"
        case .revoke: return sharedState?.state == .pending ? "Отозвать согласие" : "Отключить общую серию"
        }
    }

    private func outfitAvailable(_ item: Outfit) -> Bool {
        if sharedMode {
            guard let cloudOutfit = AuraSharedStreak.Outfit(rawValue: item.rawValue) else { return false }
            return activeSharedState?.unlockedOutfits?.contains(cloudOutfit) == true
        }
        return unlockedDays >= item.unlockDay
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        sharedRequest == nil ? 1 : 2
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 1 { return "Общая серия AuraGram" }
        return sharedMode && activeSharedState == nil ? nil : "Гардероб"
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 1 {
            if let sharedError { return sharedError }
            guard sharedMode else { return "У обоих собеседников будет общий питомец и одна серия." }
            switch sharedState?.state {
            case .pending?: return "Вы согласились. Серия начнётся, когда оба подключат её."
            case .active?: return "Обменяйтесь сообщениями до полуночи UTC. Серия продлится автоматически."
            case .inactive?, nil: return "Общая серия требует согласия обоих."
            }
        }
        if sharedMode {
            return activeSharedState == nil ? nil : "Общие наряды открываются за дни общей серии. Выбор видят оба."
        }
        return "Наряды открываются за дни серии. Выбор сохраняется для этого чата на этом устройстве."
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 1 { return sharedRows.count }
        return sharedMode && activeSharedState == nil ? 0 : Outfit.allCases.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 1 {
            let row = sharedRows[indexPath.row]
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.backgroundColor = AuraRowStyle(AuraGramAppearance.style).card
            let symbol: String
            switch row {
            case .mode: symbol = "person.2.fill"
            case .refresh: symbol = "arrow.clockwise"
            case .consent: symbol = "checkmark.circle.fill"
            case .revoke: symbol = "xmark.circle"
            case .reminder: symbol = "bell.fill"
            case .restore: symbol = "arrow.counterclockwise.circle.fill"
            }
            cell.imageView?.image = UIImage(systemName: symbol)
            cell.imageView?.tintColor = row == .revoke ? .systemRed : AuraGramAppearance.effectiveAccent
            cell.textLabel?.text = sharedTitle(row)
            cell.textLabel?.numberOfLines = 0
            cell.textLabel?.font = .preferredFont(forTextStyle: .body)
            cell.textLabel?.adjustsFontForContentSizeCategory = true
            let disabled = sharedLoading
            if disabled { cell.accessibilityTraits.insert(.notEnabled) }
            else { cell.accessibilityTraits.insert(.button) }
            cell.textLabel?.textColor = disabled ? .secondaryLabel : (row == .revoke ? .systemRed : .label)
            return cell
        }
        let item = Outfit.allCases[indexPath.row]
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = AuraRowStyle(AuraGramAppearance.style).card
        cell.imageView?.image = UIImage(systemName: item == .ember ? "flame.fill" : item == .cap ? "snowflake" : "sparkles")
        cell.imageView?.tintColor = outfitAvailable(item) ? .systemOrange : .secondaryLabel
        let available = outfitAvailable(item)
        cell.textLabel?.text = item.title
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.font = .preferredFont(forTextStyle: .body)
        cell.textLabel?.adjustsFontForContentSizeCategory = true
        cell.detailTextLabel?.text = available ? "Доступно" : "Откроется на \(item.unlockDay)-й день серии"
        cell.detailTextLabel?.numberOfLines = 0
        cell.detailTextLabel?.font = .preferredFont(forTextStyle: .footnote)
        cell.detailTextLabel?.adjustsFontForContentSizeCategory = true
        cell.accessoryType = visibleOutfit == item ? .checkmark : .none
        if visibleOutfit == item { cell.accessibilityTraits.insert(.selected) }
        return cell
    }

    override func tableView(_ tableView: UITableView, willSelectRowAt indexPath: IndexPath) -> IndexPath? {
        guard !sharedLoading else { return nil }
        if indexPath.section == 1 {
            return indexPath
        }
        return outfitAvailable(Outfit.allCases[indexPath.row]) ? indexPath : nil
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard !sharedLoading else { return }
        if indexPath.section == 1 {
            guard sharedRows.indices.contains(indexPath.row) else { return }
            selectShared(sharedRows[indexPath.row])
            return
        }
        let item = Outfit.allCases[indexPath.row]
        if sharedMode {
            if item != visibleOutfit, outfitAvailable(item), let selected = AuraSharedStreak.Outfit(rawValue: item.rawValue) {
                loadShared(.outfit(selected))
            }
        } else {
            outfit = item
            UserDefaults.standard.set(outfit.rawValue, forKey: settingsKey + ".outfit")
            renderOutfit()
            tableView.reloadData()
        }
    }

    private final class MascotView: UIView {
        var outfit: Outfit = .ember { didSet { setNeedsDisplay() } }

        override func draw(_ rect: CGRect) {
            guard let context = UIGraphicsGetCurrentContext() else { return }
            context.saveGState()
            defer { context.restoreGState() }
            context.scaleBy(x: bounds.width / 144, y: bounds.height / 144)

            func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: UIColor) {
                color.setFill()
                UIBezierPath(ovalIn: CGRect(x: x, y: y, width: w, height: h)).fill()
            }

            oval(32, 118, 80, 16, UIColor.black.withAlphaComponent(0.23))
            oval(12, 72, 5, 5, UIColor(red: 1, green: 0.71, blue: 0.37, alpha: 0.95))
            oval(123, 53, 7, 7, UIColor(red: 1, green: 0.61, blue: 0.41, alpha: 0.85))
            oval(112, 27, 4, 4, UIColor.white.withAlphaComponent(0.66))
            let flame = UIBezierPath()
            flame.move(to: CGPoint(x: 69, y: 122))
            flame.addCurve(to: CGPoint(x: 24, y: 83), controlPoint1: CGPoint(x: 40, y: 122), controlPoint2: CGPoint(x: 21, y: 108))
            flame.addCurve(to: CGPoint(x: 47, y: 48), controlPoint1: CGPoint(x: 26, y: 67), controlPoint2: CGPoint(x: 39, y: 63))
            flame.addQuadCurve(to: CGPoint(x: 50, y: 67), controlPoint: CGPoint(x: 45, y: 59))
            flame.addCurve(to: CGPoint(x: 83, y: 18), controlPoint1: CGPoint(x: 73, y: 51), controlPoint2: CGPoint(x: 81, y: 35))
            flame.addCurve(to: CGPoint(x: 118, y: 85), controlPoint1: CGPoint(x: 88, y: 47), controlPoint2: CGPoint(x: 121, y: 59))
            flame.addCurve(to: CGPoint(x: 69, y: 122), controlPoint1: CGPoint(x: 119, y: 108), controlPoint2: CGPoint(x: 96, y: 122))
            flame.close()

            let warm = [UIColor(red: 1, green: 0.84, blue: 0.42, alpha: 1), UIColor(red: 0.96, green: 0.33, blue: 0.27, alpha: 1)]
            let cosmic = [UIColor(red: 0.57, green: 0.96, blue: 1, alpha: 1), UIColor(red: 0.56, green: 0.35, blue: 1, alpha: 1)]
            let palette = outfit == .cosmic ? cosmic : warm
            context.saveGState()
            flame.addClip()
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: palette.map { $0.cgColor } as CFArray, locations: nil) {
                context.drawLinearGradient(gradient, start: CGPoint(x: 57, y: 16), end: CGPoint(x: 89, y: 124), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            } else {
                palette[0].setFill()
                flame.fill()
            }
            context.restoreGState()

            let ink = UIColor(red: 0.18, green: 0.10, blue: 0.24, alpha: 1)
            oval(53, 78, 8, 11, ink)
            oval(81, 78, 8, 11, ink)
            oval(46, 91, 13, 6, UIColor.white.withAlphaComponent(0.36))
            oval(83, 91, 13, 6, UIColor.white.withAlphaComponent(0.36))
            let smile = UIBezierPath()
            smile.move(to: CGPoint(x: 67, y: 94))
            smile.addQuadCurve(to: CGPoint(x: 76, y: 94), controlPoint: CGPoint(x: 71.5, y: 101))
            smile.lineWidth = 2.4
            smile.lineCapStyle = .round
            ink.setStroke()
            smile.stroke()

            if outfit == .cap {
                let purple = UIColor(red: 0.35, green: 0.23, blue: 0.72, alpha: 1)
                oval(58, 18, 49, 43, purple)
                oval(75, 12, 13, 13, UIColor(red: 0.86, green: 0.76, blue: 1, alpha: 1))
                UIColor(red: 0.74, green: 0.62, blue: 1, alpha: 1).setFill()
                UIBezierPath(roundedRect: CGRect(x: 54, y: 47, width: 57, height: 13), cornerRadius: 6).fill()
            } else if outfit == .cosmic {
                let orbit = UIBezierPath(ovalIn: CGRect(x: 18, y: 69, width: 107, height: 39))
                orbit.apply(CGAffineTransform(translationX: -72, y: -89))
                orbit.apply(CGAffineTransform(rotationAngle: -.pi / 9))
                orbit.apply(CGAffineTransform(translationX: 72, y: 89))
                orbit.lineWidth = 2.8
                UIColor(red: 0.78, green: 0.98, blue: 1, alpha: 0.83).setStroke()
                orbit.stroke()
                oval(106, 68, 8, 8, .white)
            }
        }
    }
}

private final class AuraMessageReader: UIViewController, UITextViewDelegate {
    private let original: String
    private let history: [AuraTimeline.Version]
    private var showHistory: Bool
    private let body = UITextView()
    private let copyButton = UIButton(type: .system)
    private let toggle = UIButton(type: .system)

    init(text: String, history: [AuraTimeline.Version], showHistory: Bool = false) {
        self.original = text
        self.history = history
        self.showHistory = showHistory && history.count > 1
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        let colors = AuraRowStyle(AuraGramAppearance.style)
        view.backgroundColor = colors.backgroundBottom
        if navigationController?.viewControllers.first === self {
            navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(closeReader))
        }
        body.isEditable = false
        body.isSelectable = true
        body.delegate = self
        body.backgroundColor = colors.primaryText.withAlphaComponent(0.065)
        body.textColor = colors.primaryText
        body.layer.cornerRadius = 20
        body.font = AuraRowStyle.font(17)
        body.textContainerInset = UIEdgeInsets(top: 18, left: 12, bottom: 18, right: 12)
        let accent = AuraGramAppearance.effectiveAccent
        body.tintColor = accent
        copyButton.backgroundColor = accent
        copyButton.setTitleColor(AuraRowStyle.contrastingTextColor(for: accent), for: .normal)
        copyButton.layer.cornerRadius = 24
        copyButton.titleLabel?.font = AuraRowStyle.font(16, weight: .semibold)
        copyButton.addTarget(self, action: #selector(copyFragment), for: .touchUpInside)
        toggle.tintColor = accent
        toggle.isHidden = history.count < 2
        toggle.addTarget(self, action: #selector(changeMode), for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [toggle, body, copyButton])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: safe.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
            copyButton.heightAnchor.constraint(equalToConstant: 48)
        ])
        renderText()
    }

    @objc private func closeReader() { dismiss(animated: AuraOptions.motion) }
    @objc private func changeMode() { showHistory.toggle(); renderText() }

    private func renderText() {
        title = showHistory ? "История правок" : "Выделить текст"
        toggle.setTitle(showHistory ? "Вернуться к сообщению" : "История правок · \(history.count)", for: .normal)
        body.text = showHistory ? history.reversed().map {
            DateFormatter.localizedString(from: $0.time, dateStyle: .short, timeStyle: .short) + "\n" + $0.text
        }.joined(separator: "\n\n") : original
        body.selectedRange = NSRange(location: 0, length: 0)
        body.setContentOffset(.zero, animated: false)
        textViewDidChangeSelection(body)
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        copyButton.setTitle(textView.selectedRange.length > 0 ? "Скопировать выделенное" : "Скопировать всё", for: .normal)
    }

    @objc private func copyFragment() {
        if let range = body.selectedTextRange, !range.isEmpty {
            guard let fragment = body.text(in: range), !fragment.isEmpty else { return }
            UIPasteboard.general.string = fragment
        } else {
            UIPasteboard.general.string = body.text
        }
        copyButton.setTitle("Скопировано ✓", for: .normal)
    }
}

private final class AuraChatTools: UITableViewController {
    typealias Row = (String,String,()->Void)
    var onClose: (() -> Void)?
    override func viewDidDisappear(_ animated:Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || navigationController?.isBeingDismissed == true || navigationController == nil { onClose?() }
    }
    var rows: [Row] = []
    var messages: [Row] = []
    var networkPaused = false {
        didSet { if oldValue != networkPaused && isViewLoaded { renderChart() } }
    }
    var pair: AuraSharedStreak?
    var count = 0
    var days: [Int:AuraTimeline.Day] = [:]
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Переписка"
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
        tableView.cellLayoutMarginsFollowReadableWidth = true
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem:.done,target:self,action:#selector(close))
        renderChart()
    }
    var toggleCount: (() -> Void)?
    var isCounting = false { didSet { updateCounter() } }
    var canContinue = true { didSet { updateCounter() } }
    private weak var counter: UIButton?
    private func updateCounter() {
        let title: String
        if isCounting {
            title = "Приостановить подсчёт"
        } else if canContinue {
            title = "Загрузить историю до 30 000"
        } else {
            let total = days.values.reduce(0) { $0 + $1.sent + $1.received }
            title = total >= 30000 ? "Учтено 30 000 сообщений" : "Подсчёт завершён"
        }
        counter?.setTitle(title, for: .normal)
        counter?.isEnabled = canContinue || isCounting
    }
    private var chartSpan = 1
    func renderChart(animated: Bool = false) {
        let header = UIView(frame:CGRect(x:0,y:0,width:tableView.bounds.width,height:224))
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.frame = header.bounds.insetBy(dx:22,dy:8)
        stack.autoresizingMask = [.flexibleWidth]
        header.addSubview(stack)
        func label(_ text:String,_ size:CGFloat,_ color:UIColor) {
            let textView = UILabel()
            textView.text = text
            textView.font = .systemFont(ofSize:size,weight:.semibold)
            textView.textColor = color
            textView.numberOfLines = 0
            stack.addArrangedSubview(textView)
        }
        let day = AuraTimeline.day(Date())
        let today = days[day]
        let active = pair?.state == .active
        let count = active ? (pair?.streak ?? 0) : self.count
        let theme = AuraRowStyle(AuraGramAppearance.style)
        let warm = UIColor(red: 1, green: 0.62, blue: 0.22, alpha: 1)
        let card = UIStackView()
        card.axis = .vertical
        card.spacing = 7
        card.isLayoutMarginsRelativeArrangement = true
        card.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 16, leading: 16, bottom: 18, trailing: 16)
        card.backgroundColor = theme.card
        card.layer.cornerRadius = 24
        card.layer.cornerCurve = .continuous
        stack.addArrangedSubview(card)
        func line(_ value:String,_ size:CGFloat,_ color:UIColor) {
            let item = UILabel()
            item.numberOfLines = 0
            item.text = value
            item.textColor = color
            item.font = AuraRowStyle.font(size, weight: size >= 20 ? .bold : .semibold)
            card.addArrangedSubview(item)
        }
        line(active ? "ОБЩАЯ СЕРИЯ" : pair?.state == .pending ? "ЖДЁМ СОГЛАСИЯ СОБЕСЕДНИКА" : "ПО ИСТОРИИ ЧАТА", 12, warm)
        line(count >= 3 ? "🔥 Серия · \(count) дн." : "До огонька · \(3-count) дн.",25,theme.primaryText)
        if active, let previous = pair?.restoreDays {
            line("Можно вернуть серию за \(previous) дн. до полуночи UTC. Откройте питомца.", 14, warm)
        }
        if networkPaused {
            line("Нет связи с сервером. Повторим синхронизацию автоматически.", 14, theme.secondaryText)
        } else if active {
            let reset = Date(timeIntervalSince1970: (floor(Date().timeIntervalSince1970 / 86400) + 1) * 86400)
            let time = DateFormatter.localizedString(from: reset, dateStyle: .none, timeStyle: .short)
            line(pair?.checkedInToday == true ? "Ваше сообщение зачтено. Для серии важен ответ обоих." : "Обменяйтесь сообщениями до \(time) по вашему времени.",14,theme.secondaryText)
        } else {
            line(today?.both == true ? "Сегодня вы оба ответили" : (today?.sent ?? 0) > 0 ? "Осталось дождаться ответа" : "Пишите друг другу каждый день",14,theme.secondaryText)
        }
        let goal = [3, 7, 14, 30, 50, 100, 200, 365].first(where: { $0 > count }) ?? (count / 100 + 1) * 100
        line("Следующая цель · \(count) из \(goal) дней", 13, .secondaryLabel)
        let progress = UIProgressView(progressViewStyle: .default)
        progress.progressTintColor = count < 7 ? .systemOrange : (count < 30 ? .systemRed : .systemPurple)
        progress.setProgress(Float(count) / Float(goal), animated: AuraOptions.motion)
        card.addArrangedSubview(progress)
        stack.setCustomSpacing(20, after: card)
        label("Активность в чате", 18, theme.primaryText)
        let picker = UIStackView()
        picker.spacing = 6
        picker.distribution = .fillEqually
        for (span, title) in [(1, "7 дней"), (4, "28 дней"), (0, "Все дни")] {
            let option = UIButton(type: .custom)
            let selected = chartSpan == span
            let accent = AuraGramAppearance.effectiveAccent
            option.setTitle(title, for: .normal)
            option.setTitleColor(selected ? AuraRowStyle.contrastingTextColor(for: accent) : .secondaryLabel, for: .normal)
            option.titleLabel?.font = AuraRowStyle.font(14, weight: .semibold)
            option.backgroundColor = selected ? accent : UIColor.secondarySystemFill
            option.layer.cornerRadius = 19
            option.heightAnchor.constraint(equalToConstant: 40).isActive = true
            if selected { option.accessibilityTraits.insert(.selected) }
            option.addAction(UIAction { [weak self] _ in
                guard let self, self.chartSpan != span else { return }
                self.chartSpan = span
                self.renderChart(animated: true)
            }, for: .touchUpInside)
            picker.addArrangedSubview(option)
        }
        stack.addArrangedSubview(picker)
        let chart = UIStackView()
        chart.spacing = 6
        chart.distribution = .fillEqually
        chart.heightAnchor.constraint(equalToConstant:62).isActive = true
        stack.addArrangedSubview(chart)
        let intervalDays = chartSpan == 0 ? AuraTimeline.fullSpan(days, ending: day) : chartSpan
        let buckets = AuraTimeline.buckets(days, ending: day, span: intervalDays)
        let totals = buckets.map { $0.sent + $0.received }
        let peak = max(1, totals.max() ?? 1)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = intervalDays > 52 ? "d MMM yy" : "d MMM"
        for i in 0..<7 {
            let holder = UIView()
            chart.addArrangedSubview(holder)
            let bar = UIView()
            bar.backgroundColor = totals[i] == 0 ? .tertiarySystemFill : buckets[i].both ? .systemOrange : AuraGramAppearance.effectiveAccent
            bar.layer.cornerRadius = 4
            bar.translatesAutoresizingMaskIntoConstraints = false
            holder.addSubview(bar)
            let total = UILabel()
            total.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
            total.text = "\(totals[i])"
            total.textAlignment = .center
            total.adjustsFontSizeToFitWidth = true
            total.minimumScaleFactor = 0.62
            total.translatesAutoresizingMaskIntoConstraints = false
            holder.addSubview(total)
            let height = max(3, 44 * CGFloat(totals[i]) / CGFloat(peak))
            NSLayoutConstraint.activate([
                bar.bottomAnchor.constraint(equalTo: holder.bottomAnchor), bar.widthAnchor.constraint(equalTo: holder.widthAnchor),
                bar.leadingAnchor.constraint(equalTo: holder.leadingAnchor), bar.heightAnchor.constraint(equalToConstant: height),
                total.bottomAnchor.constraint(equalTo: bar.topAnchor, constant: -2),
                total.widthAnchor.constraint(equalTo: holder.widthAnchor), total.centerXAnchor.constraint(equalTo: holder.centerXAnchor)
            ])
            let end = Calendar.current.date(byAdding: .day, value: (i - 6) * intervalDays, to: Date()) ?? Date()
            let start = Calendar.current.date(byAdding: .day, value: 1 - intervalDays, to: end) ?? end
            let interval = intervalDays == 1 ? formatter.string(from: end) : "\(formatter.string(from: start)) – \(formatter.string(from: end))"
            let info = "\(interval)\nОтправлено \(buckets[i].sent) · Получено \(buckets[i].received)"
            let inspect = UIButton(type: .custom)
            inspect.accessibilityLabel = info
            inspect.frame = holder.bounds
            inspect.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            inspect.addAction(UIAction { [weak self] _ in
                let dialog = AuraDialog(title: "Сообщения", message: info)
                dialog.addAction(AuraDialogAction(title: "Понятно", style: .default))
                self?.present(dialog, animated: false)
            }, for: .touchUpInside)
            holder.addSubview(inspect)
            if animated && AuraOptions.motion {
                let show = CABasicAnimation(keyPath: "opacity")
                show.fromValue = 0.1
                show.toValue = 1
                show.duration = 0.19 + Double(i) * 0.035
                holder.layer.add(show, forKey: "aura.interval")
            }
        }
        let caption = chartSpan == 0 ? "По загруженной истории" : chartSpan == 1 ? "Столбец за день" : "Столбец за 4 дня"
        label("\(caption) · нажми для подробностей", 12, .secondaryLabel)
        label("За период  ↑ \(buckets.reduce(0) { $0 + $1.sent })   ↓ \(buckets.reduce(0) { $0 + $1.received })", 14, .secondaryLabel)
        label("Дней общения \(days.count)   ↑ \(days.values.reduce(0){ $0+$1.sent })   ↓ \(days.values.reduce(0){ $0+$1.received })",16,.label)
        let more = UIButton(type: .system)
        more.backgroundColor = AuraGramAppearance.effectiveAccent.withAlphaComponent(0.13)
        more.tintColor = AuraGramAppearance.effectiveAccent
        more.titleLabel?.font = AuraRowStyle.font(15, weight: .semibold)
        more.titleLabel?.adjustsFontSizeToFitWidth = true
        more.heightAnchor.constraint(equalToConstant: 44).isActive = true
        more.layer.cornerRadius = 16
        more.addAction(UIAction { [weak self] _ in self?.toggleCount?() }, for: .touchUpInside)
        stack.addArrangedSubview(more)
        counter = more
        updateCounter()
        let required = stack.systemLayoutSizeFitting(CGSize(width: stack.bounds.width, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        header.frame.size.height = ceil(required.height) + 22
        stack.frame = header.bounds.insetBy(dx: 22, dy: 8)
        tableView.tableHeaderView = header
    }
    @objc private func close() { dismiss(animated:true) }
    override func numberOfSections(in tableView:UITableView) -> Int { messages.isEmpty ? 1 : 2 }
    override func tableView(_ tableView:UITableView,titleForFooterInSection section:Int) -> String? {
        section == 0 ? "График учитывает до 30 000 загруженных сообщений. При открытии добавляется до 1 000 более ранних сообщений. Уведомления iPhone настраиваются отдельно." : nil
    }
    override func tableView(_ tableView:UITableView,titleForHeaderInSection section:Int) -> String? {
        section == 1 ? "На экране · выделение текста и правки" : nil
    }
    override func tableView(_ tableView:UITableView,numberOfRowsInSection section:Int) -> Int { section == 0 ? rows.count : messages.count }
    override func tableView(_ tableView:UITableView,cellForRowAt indexPath:IndexPath) -> UITableViewCell {
        let row = (indexPath.section == 0 ? rows : messages)[indexPath.row]
        let cell = UITableViewCell(style:.default,reuseIdentifier:nil)
        let colors = AuraRowStyle(AuraGramAppearance.style)
        cell.backgroundColor = colors.card
        cell.textLabel?.font = AuraRowStyle.font(16, weight: .semibold)
        cell.textLabel?.textColor = row.0 == "trash" ? .systemRed : colors.primaryText
        cell.textLabel?.numberOfLines = indexPath.section == 0 ? 0 : 2
        cell.imageView?.tintColor = row.0 == "trash" ? .systemRed : AuraGramAppearance.effectiveAccent
        cell.textLabel?.text = row.1
        cell.imageView?.image = UIImage(systemName:row.0)
        cell.accessoryType = .disclosureIndicator
        return cell
    }
    override func tableView(_ tableView:UITableView,didSelectRowAt indexPath:IndexPath) {
        tableView.deselectRow(at:indexPath,animated:true)
        (indexPath.section == 0 ? rows : messages)[indexPath.row].2()
    }
}
