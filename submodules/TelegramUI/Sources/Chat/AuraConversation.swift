// SPDX-License-Identifier: GPL-3.0-only
import UIKit
import LocalAuthentication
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
    private var lastBatch = Date.distantPast
    private let flame = UIButton(type:.system)
    private var motion: UIMotionEffectGroup?
    private var visible: [(Int32,String)] = []
    private var started = Date()
    private var locked: Bool { peer.map { AuraContacts.locked(account,$0.toInt64()) } ?? false }

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self,selector:#selector(background),name:UIApplication.didEnterBackgroundNotification,object:nil)
        NotificationCenter.default.addObserver(self,selector:#selector(background),name:UIApplication.willResignActiveNotification,object:nil)
    }
    deinit { ticker?.invalidate(); delayTimer?.invalidate(); request?.dispose() }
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
        let dock = UIStackView()
        dock.spacing = 4
        dock.translatesAutoresizingMaskIntoConstraints = false
        let veil = UIButton(type:.system)
        veil.setImage(UIImage(systemName:"eye.slash.fill"),for:.normal)
        veil.accessibilityLabel = "Размыть чат"
        veil.addTarget(self,action:#selector(conceal),for:.touchUpInside)
        flame.addTarget(self,action:#selector(tools),for:.touchUpInside)
        for button in [flame,veil] {
            button.tintColor = .white
            button.backgroundColor = UIColor(red:0.065,green:0.11,blue:0.18,alpha:0.88)
            button.layer.cornerRadius = 16
            if AuraGramAppearance.style == .liquidGlass && !UIAccessibility.isReduceTransparencyEnabled {
                button.backgroundColor = .clear
                AuraOptions.glass(button,radius:16)
            }
            button.titleLabel?.font = .monospacedDigitSystemFont(ofSize:13,weight:.bold)
            button.widthAnchor.constraint(greaterThanOrEqualToConstant:34).isActive = true
            button.heightAnchor.constraint(equalToConstant:32).isActive = true
            dock.addArrangedSubview(button)
        }
        owner.view.addSubview(dock)
        NSLayoutConstraint.activate([dock.trailingAnchor.constraint(equalTo:owner.view.safeAreaLayoutGuide.trailingAnchor,constant:-10),dock.topAnchor.constraint(equalTo:owner.view.safeAreaLayoutGuide.topAnchor,constant:52)])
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
        if locked && AuraOptions.choice("chatLockTime") == 0 { conceal() }
        clip?.stop()
        ticker?.invalidate()
        cancel()
        stopHistory()
        if let motion { owner?.chatDisplayNode.backgroundNode.view.removeMotionEffect(motion); self.motion = nil }
        flush()
    }
    @objc private func background() {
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
    }
    // A user-initiated batch is bounded. Stop on dismissal, background, or a request failure.
    private func older(_ page:AuraChatTools, remaining:Int, generation:Int) {
        guard self.generation == generation, active, let owner, let peer, let offset = nextPage, cover == nil else { return }
        page.title = "Подсчёт · \(timeline.count)"
        loading = true
        request?.dispose()
        request = (AuraHistory.page(account:owner.context.account,peerId:peer,before:offset) |> deliverOnMainQueue).start(next:{ [weak self,weak page] result in
            guard let self, self.generation == generation else { return }
            guard let page, page.viewIfLoaded?.window != nil else { self.stopHistory(); return }
            guard let result else { self.stopHistory(); page.title = "Пауза · попробуй позже"; return }
            for row in result.entries {
                if self.timeline.record(id:row.id,date:Date(timeIntervalSince1970:Double(row.timestamp)),incoming:row.incoming) { self.dirty = true }
            }
            self.nextPage = result.next.flatMap { offset == 0 || $0 < offset ? $0 : nil }
            self.update()
            page.days = self.timeline.days
            page.count = self.timeline.streak(today:AuraTimeline.day(Date()))
            page.renderChart()
            if remaining > 1, self.nextPage != nil, self.timeline.count < 30000 {
                DispatchQueue.main.asyncAfter(deadline:.now()+0.85) { [weak self, weak page] in
                    guard let page else { self?.stopHistory(); return }
                    self?.older(page,remaining:remaining-1,generation:generation)
                }
            } else {
                self.loading = false
                self.flush()
                page.title = self.nextPage == nil ? "До начала переписки" : "Учтено · \(self.timeline.count)"
            }
        })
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
            let fresh = !self.timeline.contains(id) && date > self.started && abs(date.timeIntervalSinceNow) < 4
            if self.timeline.record(id:id,date:date,incoming:incoming,text:save ? text : nil,edited:message.attributes.contains(where:{ $0 is EditedMessageAttribute })) { self.dirty = true }
            if fresh {
                let mode = AuraOptions.choice("enter")
                if mode != 0 && AuraOptions.motion {
                    let animation = CAKeyframeAnimation(keyPath:mode == 1 ? "opacity" : "transform.scale")
                    animation.values = mode == 1 ? [0.2,1.0] : [0.9,1.025,1.0]
                    animation.duration = 0.32
                    node.view.layer.add(animation,forKey:"aura.in")
                }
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
        update()
        flush()
    }
    private func update() {
        let day = AuraTimeline.day(Date())
        let n = timeline.streak(today:day)
        let needsReply = timeline.days[day]?.both != true
        let value = n >= 3 ? (needsReply ? " 🔥 \(n) ⏳ " : " 🔥 \(n) ") : " ◈ "
        if flame.title(for:.normal) != value {
            flame.setTitle(value,for:.normal)
            if n >= 3 && AuraOptions.motion {
                let pop = CAKeyframeAnimation(keyPath: "transform.scale")
                pop.values = [0.94,1.12,1]
                pop.duration = 0.32
                flame.layer.add(pop,forKey:"aura.streak")
            }
        }
        flame.accessibilityLabel = "Инструменты чата. Серия \(n) дн."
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
            self.owner?.chatDisplayNode.historyNode.view.accessibilityElementsHidden = false
            if self.loaded { self.begin() }
        }
        if locked { verify(reveal) } else { reveal() }
    }
    @objc private func tools() {
        guard let owner, let peer, cover == nil, loaded else { return }
        scan()
        let id = peer.toInt64()
        let page = AuraChatTools(style:.insetGrouped)
        let favorite = AuraContacts.favorites(account)[String(id)] != nil
        let user = owner.presentationInterfaceState.renderedPeer?.peer as? TelegramUser
        let name = user?.firstName ?? user?.lastName ?? user?.username ?? "Чат"
        let today = AuraTimeline.day(Date())
        page.days = timeline.days
        page.count = timeline.streak(today:today)
        page.onClose = { [weak self] in self?.stopHistory(); self?.flush() }
        page.rows = [
            ("chart.bar","Учесть ещё до 1000 сообщений",{ [weak self,weak page] in
                guard let self, let page, !self.loading else { return }
                if self.timeline.count >= 30000 { page.title = "Достигнут лимит истории"; return }
                guard self.nextPage != nil else { page.title = "Начало достигнуто"; return }
                self.stopHistory()
                self.older(page,remaining:10,generation:self.generation)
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
                let alert = UIAlertController(title:"Очистить данные этого чата?",message:"Серия начнёт считаться заново по доступной истории.",preferredStyle:.alert)
                alert.addAction(UIAlertAction(title:"Отмена",style:.cancel))
                alert.addAction(UIAlertAction(title:"Очистить",style:.destructive) { _ in
                    guard let self else { return }
                    self.stopHistory()
                    self.nextPage = 0
                    self.timeline = AuraTimeline()
                    self.dirty = true
                    self.flush()
                    self.update()
                    page?.dismiss(animated:true)
                })
                page?.present(alert,animated:true)
            })
        ]
        for (key,text) in visible.sorted(by:{ $0.0 > $1.0 }) {
            let entries = timeline.history(key)
            let history = entries.count > 1 ? entries.reversed().map { DateFormatter.localizedString(from:$0.time,dateStyle:.short,timeStyle:.short) + "\n" + $0.text }.joined(separator:"\n\n") : text
            page.messages.append((entries.count > 1 ? "clock.arrow.circlepath" : "text.cursor",text,{ [weak page] in
                let viewer = UIViewController()
                viewer.title = entries.count > 1 ? "История правок" : "Выделить текст"
                let body = UITextView()
                body.textContainerInset = UIEdgeInsets(top:20,left:16,bottom:20,right:16)
                body.isEditable = false
                body.isSelectable = true
                body.font = .preferredFont(forTextStyle:.body)
                body.text = history
                viewer.view = body
                page?.navigationController?.pushViewController(viewer,animated:true)
            }))
        }
        let nav = UINavigationController(rootViewController:page)
        if #available(iOS 15.0, *) { nav.sheetPresentationController?.prefersGrabberVisible = true }
        owner.present(nav,animated:true)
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
    var count = 0
    var days: [Int:AuraTimeline.Day] = [:]
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Переписка"
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem:.done,target:self,action:#selector(close))
        renderChart()
    }
    func renderChart() {
        let header = UIView(frame:CGRect(x:0,y:0,width:view.bounds.width,height:224))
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
        label(count >= 3 ? "🔥 Серия · \(count) дн." : "До огонька · \(3-count) дн.",23,.label)
        label(today?.both == true ? "Сегодня вы оба ответили" : (today?.sent ?? 0) > 0 ? "Осталось дождаться ответа" : "Для серии пишите друг другу каждый день",14,.secondaryLabel)
        let goal = [3, 7, 14, 30, 50, 100, 200, 365].first(where: { $0 > count }) ?? (count / 100 + 1) * 100
        label("Следующая цель · \(count) из \(goal) дней", 13, .secondaryLabel)
        let progress = UIProgressView(progressViewStyle: .default)
        progress.progressTintColor = count < 7 ? .systemOrange : (count < 30 ? .systemRed : .systemPurple)
        progress.setProgress(Float(count) / Float(goal), animated: AuraOptions.motion)
        stack.addArrangedSubview(progress)
        let chart = UIStackView()
        chart.spacing = 6
        chart.distribution = .fillEqually
        chart.heightAnchor.constraint(equalToConstant:62).isActive = true
        stack.addArrangedSubview(chart)
        let week = ((day - 6)...day).map { days[$0] }
        let totals = week.map { ($0?.sent ?? 0) + ($0?.received ?? 0) }
        let peak = max(1,totals.max() ?? 1)
        for i in 0..<7 {
            let holder = UIView()
            chart.addArrangedSubview(holder)
            let bar = UIView()
            bar.backgroundColor = week[i]?.both == true ? .systemOrange : .systemBlue
            bar.layer.cornerRadius = 3
            bar.translatesAutoresizingMaskIntoConstraints = false
            holder.addSubview(bar)
            let total = UILabel()
            total.font = .monospacedDigitSystemFont(ofSize:11,weight:.medium)
            total.text = "\(totals[i])"
            total.translatesAutoresizingMaskIntoConstraints = false
            holder.addSubview(total)
            NSLayoutConstraint.activate([bar.bottomAnchor.constraint(equalTo:holder.bottomAnchor),bar.widthAnchor.constraint(equalTo:holder.widthAnchor),bar.leadingAnchor.constraint(equalTo:holder.leadingAnchor),bar.heightAnchor.constraint(equalToConstant:max(3,44*CGFloat(totals[i])/CGFloat(peak))),total.bottomAnchor.constraint(equalTo:bar.topAnchor,constant:-2),total.centerXAnchor.constraint(equalTo:holder.centerXAnchor)])
        }
        label("7 дней до сегодня · оранжевым отмечены взаимные",12,.secondaryLabel)
        label("Дней общения \(days.count)   ↑ \(days.values.reduce(0){ $0+$1.sent })   ↓ \(days.values.reduce(0){ $0+$1.received })",16,.label)
        let required = stack.systemLayoutSizeFitting(CGSize(width: stack.bounds.width, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        header.frame.size.height = ceil(required.height) + 22
        stack.frame = header.bounds.insetBy(dx: 22, dy: 8)
        tableView.tableHeaderView = header
    }
    @objc private func close() { dismiss(animated:true) }
    override func numberOfSections(in tableView:UITableView) -> Int { messages.isEmpty ? 1 : 2 }
    override func tableView(_ tableView:UITableView,titleForFooterInSection section:Int) -> String? {
        section == 0 ? "Сначала учитываются 100 последних и просмотренные. Подгружай предыдущие порциями до 1000. Всего до 30 000 сообщений на устройстве. Защита входа использует биометрию или код iPhone. Поиск и уведомления остаются доступны." : nil
    }
    override func tableView(_ tableView:UITableView,titleForHeaderInSection section:Int) -> String? {
        section == 1 ? "На экране · выделение текста и правки" : nil
    }
    override func tableView(_ tableView:UITableView,numberOfRowsInSection section:Int) -> Int { section == 0 ? rows.count : messages.count }
    override func tableView(_ tableView:UITableView,cellForRowAt indexPath:IndexPath) -> UITableViewCell {
        let row = (indexPath.section == 0 ? rows : messages)[indexPath.row]
        let cell = UITableViewCell(style:.default,reuseIdentifier:nil)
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
