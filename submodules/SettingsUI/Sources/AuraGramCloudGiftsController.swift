// SPDX-License-Identifier: GPL-3.0-only
import UIKit
#if !AURAGRAM_PREVIEW
import AccountContext
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
#endif

final class AuraGramCloudGiftsController: UIViewController {
    #if AURAGRAM_PREVIEW
    private let designer = AuraGramGiftDesigner()
    #else
    private lazy var designer = AuraGramGiftDesigner(context: self.context)
    #endif
    private let scroll = UIScrollView()
    private let issue = UIButton(type: .custom)
    private weak var issueFooter: UIView?
    private let backdrop = CAGradientLayer()
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdrop.frame = view.bounds
        CATransaction.commit()
    }
    private let stack = UIStackView()
    private let creator = UIStackView()
    private let accountPanel = UIStackView()
    private let history = UIStackView()
    private let issuedList = UIStackView()
    private let tabs = UISegmentedControl(items: ["Профиль", "Выдать", "Выдано"])
    private let tryAgain = UIButton(type: .system)
    private let historyMore = UIButton(type: .system)
    private var requestedIssue = false
    private var roleRevision = 0
    private var creatorRole = false
    private var isCreator: Bool {
        #if AURAGRAM_PREVIEW
        return creatorRole
        #else
        return creatorRole && AuraGramCosmetics.isAdmin(username: username) && AuraGramCloudGifts.hasCreatorSession(accountId)
        #endif
    }
    private var cursor: Int64?
    private var listRequest: URLSessionDataTask?
    private var listGeneration = 0
    private let publish = UIButton(type: .custom)
    private let unpublish = UIButton(type: .system)
    private let status = UILabel()
    private let connect = UIButton(type: .custom)
    private let collectionButton = UIButton(type: .system)
    private var collectionName: String?
    private let recipient = UITextField()
    private let template = UITextField()
    private let number = UITextField()
    private let revokeId = UITextField()
    private var retry: (payload: String, key: String)?
    private var connected = false

    #if !AURAGRAM_PREVIEW
    private let context: AccountContext
    private let resolution = MetaDisposable()
    private let operation = MetaDisposable()
    private var accountId: Int64 { self.context.account.peerId.id._internalGetInt64Value() }

    private let username: String
    init(context: AccountContext, username: String?, openIssue: Bool) {
        self.requestedIssue = openIssue
        self.username = username ?? "account_\(context.account.peerId.toInt64())"
        self.context = context
        super.init(nibName: nil, bundle: nil)
    }

    deinit {
        self.listRequest?.cancel()
        self.resolution.dispose()
        self.operation.dispose()
    }
    #else
    init() { super.init(nibName: nil, bundle: nil) }

    func previewScrollToEnd() {
        guard let scroll = self.stack.superview as? UIScrollView else { return }
        let bottom = scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom
        scroll.setContentOffset(CGPoint(x: 0, y: max(0, bottom)), animated: false)
    }

    func previewDesignChange() {
        self.designer.sampleChange()
        self.number.text = "321"
    }

    func previewHistory() {
        self.tabs.selectedSegmentIndex = 2
        self.switchTab()
    }

    func previewCreator() {
        self.requestedIssue = true
        self.setRole(true, admin: true)
        self.recipient.text = "@example"
        self.designer.sample()
        self.template.text = "https://t.me/nft/ToyBear-1234"
        self.number.text = "77"
    }
    #endif

    required init?(coder: NSCoder) { fatalError() }

    private func label(_ text: String, header: Bool = false) -> UILabel {
        let view = UILabel()
        view.font = AuraGramUI.font(header ? 17 : 14, weight: header ? .bold : .medium)
        view.adjustsFontForContentSizeCategory = true
        view.textColor = header ? .label : .secondaryLabel
        view.numberOfLines = 0
        view.text = text
        return view
    }

    private func field(_ field: UITextField, _ hint: String, _ type: UIKeyboardType, in panel: UIStackView) {
        field.placeholder = hint
        field.accessibilityLabel = hint
        field.keyboardType = type
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.backgroundColor = AuraGramThemePalette.current().cardElevated
        field.layer.cornerRadius = 13
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 1))
        field.leftViewMode = .always
        field.clearButtonMode = .whileEditing
        field.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        panel.addArrangedSubview(field)
    }

    private func button(_ view: UIButton, _ text: String, _ action: Selector, color: UIColor = .systemBlue) {
        view.setTitle(text, for: .normal)
        view.setTitleColor(.white, for: .normal)
        view.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        view.titleLabel?.numberOfLines = 0
        view.titleLabel?.textAlignment = .center
        view.layer.cornerRadius = 16
        view.backgroundColor = color
        view.heightAnchor.constraint(greaterThanOrEqualToConstant: 50).isActive = true
        view.addTarget(self, action: action, for: .touchUpInside)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = "Синхронизация"
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(self.closePage))
        let palette = AuraGramThemePalette.current()
        self.overrideUserInterfaceStyle = .dark
        let bar = UINavigationBarAppearance()
        bar.configureWithTransparentBackground()
        bar.titleTextAttributes = [.foregroundColor: palette.primaryText, .font: AuraGramUI.font(17, weight: .bold)]
        self.navigationItem.standardAppearance = bar
        self.navigationItem.scrollEdgeAppearance = bar
        self.navigationItem.compactAppearance = bar
        self.view.backgroundColor = palette.backgroundBottom
        self.view.tintColor = palette.accent
        self.backdrop.colors = [palette.backgroundTop.cgColor, palette.backgroundBottom.cgColor]
        self.view.layer.insertSublayer(self.backdrop, at: 0)
        self.tabs.selectedSegmentTintColor = palette.activeTile
        self.tabs.setTitleTextAttributes([.foregroundColor: palette.activeTileText], for: .selected)
        let scroll = self.scroll
        scroll.keyboardDismissMode = .interactive
        let accessory = UIToolbar()
        accessory.items = [UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(self.finishEditing))]
        accessory.sizeToFit()
        for field in [self.recipient, self.number, self.template, self.revokeId] { field.inputAccessoryView = accessory }
        self.view.addSubview(scroll)
        NotificationCenter.default.addObserver(self, selector: #selector(self.keyboardChanged(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(self.keyboardChanged(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        self.stack.axis = .vertical
        self.stack.spacing = 14
        scroll.addSubview(self.stack)
        self.stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
            self.stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            self.stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 20),
            self.stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -20),
            self.stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            self.stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -40)
        ])
        self.tabs.addTarget(self, action: #selector(self.switchTab), for: .valueChanged)
        self.stack.addArrangedSubview(self.tabs)
        self.status.numberOfLines = 0
        self.status.font = .preferredFont(forTextStyle: .subheadline)
        self.status.textColor = .secondaryLabel
        self.status.textAlignment = .center
        self.stack.addArrangedSubview(self.status)
        self.tryAgain.setTitle("Повторить подключение", for: .normal)
        self.tryAgain.addTarget(self, action: #selector(self.refreshRole), for: .touchUpInside)
        self.stack.addArrangedSubview(self.tryAgain)
        for panel in [self.accountPanel, self.creator, self.history, self.issuedList] {
            panel.axis = .vertical
            panel.spacing = 12
        }
        self.stack.addArrangedSubview(self.accountPanel)
        self.stack.addArrangedSubview(self.creator)
        self.stack.addArrangedSubview(self.history)
        self.accountPanel.addArrangedSubview(self.label("Профиль AuraGram", header: true))
        self.accountPanel.addArrangedSubview(self.label("Оформление и подарки видны участникам AuraGram. Владение NFT, подписка и баланс Telegram не меняются."))
        self.button(self.publish, "Опубликовать оформление", #selector(self.publishTapped))
        self.accountPanel.addArrangedSubview(self.publish)
        self.unpublish.setTitle("Снять с публикации", for: .normal)
        self.unpublish.setTitleColor(.systemRed, for: .normal)
        self.unpublish.addTarget(self, action: #selector(self.unpublishTapped), for: .touchUpInside)
        self.accountPanel.addArrangedSubview(self.unpublish)
        self.button(self.connect, "", #selector(self.connectTapped))
        self.accountPanel.addArrangedSubview(self.connect)
        self.accountPanel.addArrangedSubview(self.label("При входе сервер получает подписанные данные профиля Telegram. Для синхронизации отправляются ID открытых профилей. Сообщения и контакты не передаются."))
        self.collectionButton.isHidden = true
        self.collectionButton.showsMenuAsPrimaryAction = true
        self.creator.addArrangedSubview(self.collectionButton)
        self.creator.addArrangedSubview(self.label("Номер подарка", header: true))
        self.field(self.number, "Как в оригинале", .numberPad, in: self.creator)
        self.number.addTarget(self, action: #selector(self.updateNumber), for: .editingChanged)
        self.creator.addArrangedSubview(self.fieldHeading("Получатель", action: "Себе", selector: #selector(self.fillSelf)))
        self.field(self.recipient, "@имя или Telegram ID", .asciiCapable, in: self.creator)
        self.button(issue, "Проверить и выдать", #selector(self.issueTapped), color: palette.accent)
        issue.setTitleColor(palette.activeTileText, for: .normal)
        issue.layer.cornerRadius = 25
        issue.translatesAutoresizingMaskIntoConstraints = false
        let footer = UIView()
        footer.backgroundColor = palette.backgroundBottom
        footer.translatesAutoresizingMaskIntoConstraints = false
        self.view.addSubview(footer)
        footer.addSubview(issue)
        self.issueFooter = footer
        NSLayoutConstraint.activate([
            footer.topAnchor.constraint(equalTo: issue.topAnchor, constant: -6),
            footer.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
            footer.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
            issue.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 20),
            issue.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -20),
            issue.bottomAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.bottomAnchor, constant: -8)
        ])
        self.creator.addArrangedSubview(self.fieldHeading("Из ссылки", action: "Вставить", selector: #selector(self.pasteGift)))
        self.field(self.template, "t.me/nft/PlushPepe-1234", .URL, in: self.creator)
        self.template.addTarget(self, action: #selector(self.sourceEdited), for: .editingChanged)
        self.template.addTarget(self, action: #selector(self.showSource), for: .editingDidEndOnExit)
        let show = UIButton(type: .system)
        show.setTitle("Показать", for: .normal)
        show.addTarget(self, action: #selector(self.showSource), for: .touchUpInside)
        self.creator.addArrangedSubview(show)
        self.history.addArrangedSubview(self.label("Мои активные выдачи", header: true))
        self.history.addArrangedSubview(self.issuedList)
        self.historyMore.addTarget(self, action: #selector(self.loadMore), for: .touchUpInside)
        self.history.addArrangedSubview(self.historyMore)
        self.history.addArrangedSubview(self.label("Отозвать по ID", header: true))
        self.field(self.revokeId, "ID выдачи", .numberPad, in: self.history)
        let revoke = UIButton(type: .system)
        self.button(revoke, "Отозвать по ID", #selector(self.revokeTapped), color: .systemRed)
        self.history.addArrangedSubview(revoke)
        self.setRole(false, admin: false)
        self.refreshRole()
    }

    private func fieldHeading(_ title: String, action: String, selector: Selector) -> UIView {
        let button = UIButton(type: .system)
        button.setTitle(action, for: .normal)
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.addTarget(self, action: selector, for: .touchUpInside)
        let row = UIStackView(arrangedSubviews: [self.label(title, header: true), button])
        row.spacing = 8
        return row
    }

    @objc private func fillSelf() {
        guard self.isCreator else { return }
        #if !AURAGRAM_PREVIEW
        self.recipient.text = String(self.accountId)
        #else
        self.recipient.text = "@example"
        #endif
    }

    @objc private func updateNumber() {
        guard self.isCreator else { return }
        self.designer.setNumber(self.number.text ?? "")
    }

    private var sourceSlug: String {
        let input = (self.template.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let slug = input.components(separatedBy: CharacterSet(charactersIn: "?#")).first?
            .replacingOccurrences(of: #"^(?:https?://)?(?:www\.)?t\.me/nft/"#, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: CharacterSet(charactersIn: "/")) ?? ""
        return slug
    }

    @objc private func sourceEdited() {
        guard self.isCreator else { return }
        #if !AURAGRAM_PREVIEW
        if self.designer.slug != self.sourceSlug || self.designer.slug.isEmpty { self.designer.reset() }
        #endif
    }

    @objc private func showSource() {
        guard self.isCreator else { return }
        #if !AURAGRAM_PREVIEW
        self.view.endEditing(true)
        let slug = self.sourceSlug
        guard slug.range(of: #"^[A-Za-z][A-Za-z0-9_]{0,79}-[1-9][0-9]{0,9}$"#, options: .regularExpression) != nil else {
            self.alert("Укажи ссылку на подарок вида t.me/nft/PlushPepe-1234.")
            return
        }
        self.designer.lookup(slug)
        self.scroll.setContentOffset(CGPoint(x: 0, y: -self.scroll.adjustedContentInset.top), animated: !UIAccessibility.isReduceMotionEnabled)
        #endif
    }

    @objc private func pasteGift() {
        guard self.isCreator else { return }
        if let value = UIPasteboard.general.string {
            self.template.text = value.trimmingCharacters(in: .whitespacesAndNewlines)
            self.number.text = nil
            self.updateNumber()
            self.showSource()
        } else {
            self.alert("Скопируй ссылку на подарок в Telegram.")
        }
    }

    @objc private func refreshRole() {
        #if !AURAGRAM_PREVIEW
        guard AuraGramCloudGifts.isConnected(accountId: self.accountId) else {
            self.setRole(false, admin: false)
            return
        }
        self.roleRevision += 1
        let revision = self.roleRevision
        self.setRole(false, admin: false)
        self.tryAgain.isHidden = true
        self.busy("Проверяем подключение…")
        AuraGramCloudGifts.checkRole(accountId: self.accountId) { [weak self] result in
            guard let self, self.roleRevision == revision else { return }
            switch result {
            case let .success(admin):
                self.setRole(true, admin: admin)
            case let .failure(error):
                if (error as NSError).domain == "AuraGramCloud" && (error as NSError).code == 401 {
                    AuraGramCloudGifts.disconnect(accountId: self.accountId)
                    self.setRole(false, admin: false)
                    self.status.text = "Сессия истекла. Подключись заново."
                } else {
                    self.busy(nil)
                    self.accountPanel.isHidden = true
                    self.tryAgain.isHidden = false
                    self.status.text = "Не удалось проверить доступ. Вход сохранён."
                }
            }
        }
        #endif
    }

    // Keep the viewport fixed while the sheet moves. Only adjust the inset for a keyboard.
    @objc private func keyboardChanged(_ notification: Notification) {
        guard let window = self.view.window, let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let keyboard = self.scroll.convert(frame, from: window.screen.coordinateSpace)
        let overlap = notification.name == UIResponder.keyboardWillHideNotification ? 0 : self.scroll.bounds.intersection(keyboard).height
        self.issue.isHidden = self.creator.isHidden || overlap > 0
        self.issueFooter?.isHidden = self.issue.isHidden
        self.scroll.contentInset.bottom = self.issue.isHidden ? overlap : 70
        self.scroll.verticalScrollIndicatorInsets.bottom = self.scroll.contentInset.bottom
        if overlap > 0, let field = [self.recipient, self.template, self.number, self.revokeId].first(where: { $0.isFirstResponder }) {
            self.scroll.scrollRectToVisible(field.convert(field.bounds, to: self.scroll).insetBy(dx: 0, dy: -12), animated: !UIAccessibility.isReduceMotionEnabled)
        }
    }

    @objc private func finishEditing() { self.view.endEditing(true) }

    @objc private func closePage() {
        self.dismiss(animated: !UIAccessibility.isReduceMotionEnabled)
    }

    private func setRole(_ connected: Bool, admin: Bool) {
        self.connected = connected
        self.publish.isHidden = !connected
        self.unpublish.isHidden = !connected
        self.creatorRole = connected && admin
        let permitted = self.isCreator && self.requestedIssue
        if permitted && !self.creator.arrangedSubviews.contains(where: { $0 is AuraGramGiftDesigner }) {
            self.creator.insertArrangedSubview(self.designer, at: 0)
            self.designer.setSource = { [weak self] slug in
                guard let self, self.isCreator else { return }
                self.template.text = slug.isEmpty ? nil : "https://t.me/nft/" + slug
            }
        } else if !permitted {
            self.collectionName = nil
            self.collectionButton.menu = nil
            self.collectionButton.isHidden = true
            self.issuedList.arrangedSubviews.forEach { $0.removeFromSuperview() }
            for panel in self.creator.arrangedSubviews where panel is AuraGramGiftDesigner {
                panel.removeFromSuperview()
            }
            self.template.text = nil
            self.number.text = nil
            self.recipient.text = nil
        }
        self.creator.isUserInteractionEnabled = permitted
        self.issue.isEnabled = permitted
        #if !AURAGRAM_PREVIEW
        if permitted {
            AuraGramCloudGifts.dashboard(self.accountId) { [weak self] result in
                guard let self, self.requestedIssue, case let .success(data) = result else { return }
                guard data.creator, self.isCreator else {
                    self.setRole(self.connected, admin: false)
                    return
                }
                guard !data.collections.isEmpty else { return }
                self.collectionButton.isHidden = false
                self.collectionButton.setTitle("Коллекция · " + (self.collectionName ?? "По образцу"), for: .normal)
                self.collectionButton.menu = UIMenu(children: (["По образцу"] + data.collections).enumerated().map { index, name in
                    UIAction(title: name) { [weak self] _ in
                        self?.collectionName = index == 0 ? nil : name
                        self?.collectionButton.setTitle("Коллекция · " + name, for: .normal)
                    }
                })
            }
        }
        #endif
        self.tryAgain.isHidden = true
        self.tabs.isHidden = !permitted
        self.tabs.selectedSegmentIndex = permitted && self.requestedIssue ? 1 : 0
        self.switchTab()
        UIView.performWithoutAnimation {
            self.connect.setTitle(connected ? "Отключить аккаунт" : "Подключить через @auraloginbot", for: .normal)
            self.connect.layoutIfNeeded()
        }
        self.connect.backgroundColor = connected ? .systemIndigo : .systemBlue
        self.busy(nil)
    }

    @objc private func switchTab() {
        self.view.endEditing(true)
        self.listRequest?.cancel()
        self.listGeneration += 1
        let tab = self.requestedIssue && self.connected && self.isCreator ? self.tabs.selectedSegmentIndex : 0
        self.title = tab == 1 ? "Выдать подарок" : (tab == 2 ? "Выданные подарки" : "Синхронизация")
        self.accountPanel.isHidden = tab != 0
        self.creator.isHidden = tab != 1
        self.issue.isHidden = tab != 1
        self.issueFooter?.isHidden = self.issue.isHidden
        self.scroll.contentInset.bottom = tab == 1 ? 70 : 0
        self.scroll.verticalScrollIndicatorInsets.bottom = self.scroll.contentInset.bottom
        self.history.isHidden = tab != 2
        self.scroll.setContentOffset(CGPoint(x: 0, y: -self.scroll.adjustedContentInset.top), animated: false)
        #if !AURAGRAM_PREVIEW
        if tab == 1 && self.isCreator { self.designer.start() }
        #endif
        if tab == 2 { self.reloadHistory() }
    }

    private func reloadHistory() {
        self.cursor = nil
        self.issuedList.arrangedSubviews.forEach { $0.removeFromSuperview() }
        self.loadMore()
    }

    @objc private func loadMore() {
        self.historyMore.isEnabled = false
        self.historyMore.isHidden = false
        self.historyMore.setTitle("Загружаем…", for: .normal)
        #if AURAGRAM_PREVIEW
        self.addGrant(id: 12, recipient: 1234567, slug: "PlushPepe-1234", number: 77)
        self.addGrant(id: 11, recipient: 1234567, slug: "DurovsCap-21", number: 21)
        self.historyMore.isHidden = true
        #else
        self.listRequest?.cancel()
        self.listGeneration += 1
        let generation = self.listGeneration
        self.listRequest = AuraGramCloudGifts.issued(accountId: self.accountId, before: self.cursor) { [weak self] result in
            guard let self, generation == self.listGeneration else { return }
            self.historyMore.isEnabled = true
            switch result {
            case let .success(items):
                for item in items {
                    self.addGrant(id: item.id, recipient: item.recipient_id, slug: item.template_slug, number: item.display_number, variants: item.variants, collection: item.collection_name)
                }
                if items.isEmpty && self.cursor == nil {
                    self.issuedList.addArrangedSubview(self.label("Ты ещё не выдавал подарки или все выдачи отозваны."))
                }
                self.cursor = items.last?.id
                self.historyMore.isHidden = items.count < 20
                self.historyMore.setTitle("Показать ещё", for: .normal)
            case .failure:
                self.historyMore.setTitle("Не удалось загрузить. Повторить", for: .normal)
            }
        }
        #endif
    }

    private func addGrant(id: Int64, recipient: Int64, slug: String, number: Int32, variants: [String]? = nil, collection: String? = nil) {
        let name = collection ?? slug.components(separatedBy: "-").first ?? slug
        let details = "\(name) #\(number)\nПолучатель \(recipient) · Выдача №\(id)"
        let box = UIStackView()
        box.axis = .vertical
        box.spacing = 4
        box.isLayoutMarginsRelativeArrangement = true
        box.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 14, leading: 14, bottom: 6, trailing: 14)
        box.backgroundColor = .secondarySystemGroupedBackground
        box.layer.cornerRadius = 16
        box.addArrangedSubview(self.label(details))
        let repeatButton = UIButton(type: .system)
        repeatButton.setTitle("Заполнить форму", for: .normal)
        repeatButton.addAction(UIAction { [weak self] _ in
            guard let self, self.connected, self.isCreator else { return }
            self.collectionName = collection
            self.collectionButton.setTitle("Коллекция · " + (collection ?? "По образцу"), for: .normal)
            self.recipient.text = String(recipient)
            self.template.text = "https://t.me/nft/" + slug
            self.number.text = String(number)
            self.updateNumber()
            #if !AURAGRAM_PREVIEW
            self.designer.lookup(slug, restore: variants)
            #endif
            self.tabs.selectedSegmentIndex = 1
            self.switchTab()
        }, for: .touchUpInside)
        let remove = UIButton(type: .system)
        remove.setTitle("Отозвать", for: .normal)
        remove.tintColor = .systemRed
        remove.addAction(UIAction { [weak self] _ in
            self?.confirmRevoke(id, details: details)
        }, for: .touchUpInside)
        let row = UIStackView(arrangedSubviews: [repeatButton, UIView(), remove])
        row.spacing = 6
        box.addArrangedSubview(row)
        self.issuedList.addArrangedSubview(box)
    }

    private func busy(_ text: String?) {
        self.status.text = text ?? (self.connected ? (self.isCreator ? "Подключено · Создатель" : "Подключено") : (self.requestedIssue ? "Для выдачи подтверди аккаунт создателя" : "Аккаунт не подключён"))
        self.stack.isUserInteractionEnabled = text == nil
        self.issue.isEnabled = text == nil && self.isCreator && self.requestedIssue
        self.issue.alpha = text == nil ? 1 : 0.6
        self.connect.alpha = text == nil ? 1 : 0.6
    }

    private func alert(_ text: String, confirm: String? = nil, action: (() -> Void)? = nil) {
        self.busy(nil)
        let dialog = AuraDialog(title: "AuraGram", message: text)
        if let confirm {
            dialog.addAction(AuraDialogAction(title: "Отмена", style: .cancel))
            dialog.addAction(AuraDialogAction(title: confirm, style: .default) { _ in action?() })
        } else {
            dialog.addAction(AuraDialogAction(title: "OK", style: .default))
        }
        self.present(dialog, animated: false)
    }

    @objc private func publishTapped() {
        #if !AURAGRAM_PREVIEW
        guard var style = AuraGramCosmetics.style(for: self.username) else { return }
        var message = "Рамка, цвет имени, эффекты, подпись, звёзды и выбранное украшение будут видны другим пользователям AuraGram."
        if let frame = style.frame, !(UserDefaults.standard.stringArray(forKey: "auragram.earned.\(self.accountId)") ?? []).contains("frame." + frame) {
            style.frame = nil
        }
        if !self.isCreator, let badge = style.badge, !(UserDefaults.standard.stringArray(forKey:"auragram.earned.\(self.accountId)") ?? []).contains(badge) {
            style.badge = nil
            message += "\nВыбранный значок пока не подтверждён сервером. Опубликовать остальные изменения?"
        }
        let published = style
        self.alert(message, confirm: "Опубликовать") { [weak self] in
            self?.submit(published)
        }
        #endif
    }

    @objc private func unpublishTapped() {
        #if !AURAGRAM_PREVIEW
        self.alert("Удалить оформление с сервера? На этом устройстве настройки сохранятся. Выданные подарки останутся во вкладке «Подарки».", confirm: "Снять") { [weak self] in
            self?.submit(nil)
        }
        #endif
    }

    #if !AURAGRAM_PREVIEW
    private func submit(_ style: AuraGramProfileStyle?) {
        self.busy("Сохраняем…")
        AuraGramCloudGifts.publish(style, accountId: self.accountId) { [weak self] result in
            switch result {
            case .success: self?.alert(style == nil ? "Оформление снято с публикации." : "Оформление опубликовано.")
            case let .failure(error): self?.alert(error.localizedDescription)
            }
        }
    }
    #endif

    @objc private func connectTapped() {
        #if !AURAGRAM_PREVIEW
        if self.connected {
            AuraGramCloudGifts.disconnect(accountId: self.accountId)
            self.setRole(false, admin: false)
            return
        }
        self.busy("Открываем @auraloginbot…")
        self.resolve(AuraGramCloudGifts.botUsername, bot: true) { [weak self] peer in
            guard let self else { return }
            self.operation.set((self.context.engine.messages.requestWebView(peerId: peer.id, botId: peer.id, url: AuraGramCloudGifts.serverURL, payload: nil, themeParams: nil, fromMenu: true, replyToMessageId: nil, threadId: nil)
            |> deliverOnMainQueue).start(next: { [weak self] result in
                self?.confirmLogin(result.url)
            }, error: { [weak self] _ in
                self?.alert("Не удалось подтвердить вход. Открой чат с @auraloginbot, нажми «Старт» и повтори попытку.")
            }))
        }
        #endif
    }

    @objc private func issueTapped() {
        #if !AURAGRAM_PREVIEW
        guard self.connected, self.isCreator else { return }
        self.view.endEditing(true)
        let recipient = (self.recipient.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let slug = self.sourceSlug
        guard !slug.isEmpty, self.designer.slug == slug else {
            if slug.isEmpty { self.alert("Выбери подарок из коллекции или вставь ссылку.") }
            else { self.showSource() }
            return
        }
        let number = (self.number.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard slug.range(of: #"^[A-Za-z][A-Za-z0-9_]{0,79}-[1-9][0-9]{0,9}$"#, options: .regularExpression) != nil,
              number.isEmpty || (Int32(number) ?? 0) > 0 else {
            self.alert("Укажи ссылку t.me/nft/… и положительный номер или оставь номер пустым.")
            return
        }
        self.busy("Проверяем получателя и подарок…")
        if let id = Int64(recipient), id > 0, id < (1 << 52) {
            self.validateGift(slug, number: Int32(number), recipientId: id, name: recipient)
        } else if recipient.range(of: #"^@?[A-Za-z][A-Za-z0-9_]{3,31}$"#, options: .regularExpression) != nil {
            self.resolve(recipient.hasPrefix("@") ? String(recipient.dropFirst()) : recipient, bot: false) { [weak self] peer in
                self?.validateGift(slug, number: Int32(number), recipientId: peer.id.id._internalGetInt64Value(), name: recipient)
            }
        } else {
            self.alert("Укажи @имя пользователя или числовой Telegram ID.")
        }
        #endif
    }

    @objc private func revokeTapped() {
        #if !AURAGRAM_PREVIEW
        self.view.endEditing(true)
        guard let id = Int64(self.revokeId.text ?? ""), id > 0 else { self.alert("Введи ID выдачи из подтверждения."); return }
        self.confirmRevoke(id, details: "Выдача №\(id)")
        #endif
    }

    private func confirmRevoke(_ id: Int64, details: String) {
        #if !AURAGRAM_PREVIEW
        self.alert("\(details)\n\nУбрать подарок из профиля?", confirm: "Отозвать") { [weak self] in
            guard let self else { return }
            self.busy("Отзываем…")
            AuraGramCloudGifts.update(accountId: self.accountId, grantId: id, visibility: nil) { [weak self] result in
                switch result {
                case .success: self?.revokeId.text = ""; self?.reloadHistory(); self?.alert("Выдача отозвана.")
                case let .failure(error): self?.alert(error.localizedDescription)
                }
            }
        }
        #endif
    }

    #if !AURAGRAM_PREVIEW
    private func resolve(_ name: String, bot: Bool, completion: @escaping (EnginePeer) -> Void) {
        self.resolution.set((self.context.engine.peers.resolvePeerByName(name: name, referrer: nil, ageLimit: 0)
        |> deliverOnMainQueue).start(next: { [weak self] result in
            guard case let .result(peer) = result else { return }
            guard let peer, case let .user(user) = peer, (user.botInfo != nil) == bot, !bot || peer.id.id._internalGetInt64Value() == 8745873057 else {
                self?.alert(bot ? "Бот @auraloginbot недоступен." : "Пользователь не найден.")
                return
            }
            completion(peer)
        }))
    }

    private func confirmLogin(_ url: String) {
        // Accept proofs for the configured bot menu only.
        guard let parts = URLComponents(string: url), parts.scheme == "https",
              let endpoint = URL(string: AuraGramCloudGifts.serverURL),
              parts.host == endpoint.host, parts.path == endpoint.path, parts.port == nil,
              parts.user == nil, parts.password == nil,
              let fragment = parts.percentEncodedFragment,
              let fields = URLComponents(string: "https://localhost/?" + fragment)?.queryItems?.filter({ $0.name == "tgWebAppData" }),
              fields.count == 1, let proof = fields[0].value, !proof.isEmpty else {
            self.alert("Telegram не вернул данные для входа. Проверь настройки Mini App.")
            return
        }
        self.alert("Подключить профиль к серверу AuraGram через @auraloginbot? Сервер получит данные профиля и ID просматриваемых профилей.", confirm: "Подключить") { [weak self] in
            guard let self else { return }
            self.busy("Подтверждаем аккаунт…")
            AuraGramCloudGifts.authenticate(initData: proof, accountId: self.accountId) { [weak self] result in
                switch result {
                case let .success(admin): self?.setRole(true, admin: admin)
                case let .failure(error): self?.alert(error.localizedDescription)
                }
            }
        }
    }

    private func validateGift(_ slug: String, number: Int32?, recipientId: Int64, name: String) {
        self.operation.set((self.context.engine.payments.getUniqueStarGift(slug: slug)
        |> timeout(15.0, queue: .mainQueue(), alternate: .fail(.generic))
        |> deliverOnMainQueue).start(next: { [weak self] gift in
            guard let self else { return }
            let display = number ?? gift.number
            guard self.isCreator else { return }
            guard gift.slug == self.designer.slug else { self.alert("Подарок изменился. Проверь предпросмотр."); return }
            let variants = self.designer.variants
            let detail = self.designer.details
            let collection = self.collectionName
            let payload = "\(recipientId)/\(gift.slug)/\(display)/" + (variants ?? []).joined(separator: "/") + "/" + (collection ?? "")
            let key = self.retry?.payload == payload ? self.retry?.key ?? UUID().uuidString : UUID().uuidString
            let target = name == String(recipientId) ? "ID \(recipientId)" : "\(name) · ID \(recipientId)"
            self.alert("\(collection ?? gift.title) #\(display)\n\(detail)\nПолучатель — \(target)\n\nПодарок AuraGram", confirm: "Выдать") { [weak self] in
                guard let self else { return }
                self.retry = (payload, key)
                self.busy("Выдаём…")
                AuraGramCloudGifts.issue(accountId: self.accountId, requestKey: key, recipientId: recipientId, templateSlug: gift.slug, number: display, variants: variants, collection: collection) { [weak self] result in
                    switch result {
                    case let .success(grant):
                        self?.retry = nil
                        self?.recipient.text = nil
                        self?.alert("Подарок выдан. Запись №\(grant.id) доступна во вкладке «Выдано».")
                    case let .failure(error): self?.alert(error.localizedDescription)
                    }
                }
            }
        }, error: { [weak self] _ in
            self?.alert("Telegram не подтвердил подарок. Проверь ссылку и подключение.")
        }))
    }
    #endif
}
