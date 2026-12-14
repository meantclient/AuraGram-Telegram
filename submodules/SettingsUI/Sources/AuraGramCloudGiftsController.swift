// SPDX-License-Identifier: GPL-3.0-only
import UIKit
#if !AURAGRAM_PREVIEW
import AccountContext
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
#endif

final class AuraGramCloudGiftsController: UIViewController {
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let creator = UIStackView()
    private let publish = UIButton(type: .custom)
    private let unpublish = UIButton(type: .system)
    private let status = UILabel()
    private let connect = UIButton(type: .custom)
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
    init(context: AccountContext, username: String?) {
        self.username = username ?? "account_\(context.account.peerId.toInt64())"
        self.context = context
        super.init(nibName: nil, bundle: nil)
    }

    deinit {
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

    func previewCreator() {
        self.setRole(true, admin: true)
        self.recipient.text = "@example"
        self.template.text = "https://t.me/nft/PlushPepe-1234"
        self.number.text = "77"
    }
    #endif

    required init?(coder: NSCoder) { fatalError() }

    private func label(_ text: String, header: Bool = false) -> UILabel {
        let view = UILabel()
        view.font = .preferredFont(forTextStyle: header ? .headline : .subheadline)
        view.adjustsFontForContentSizeCategory = true
        view.textColor = header ? .label : .secondaryLabel
        view.numberOfLines = 0
        view.text = text
        return view
    }

    private func field(_ field: UITextField, _ hint: String, _ type: UIKeyboardType) {
        field.placeholder = hint
        field.accessibilityLabel = hint
        field.keyboardType = type
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.backgroundColor = .secondarySystemGroupedBackground
        field.layer.cornerRadius = 13
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 1))
        field.leftViewMode = .always
        field.clearButtonMode = .whileEditing
        field.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        self.creator.addArrangedSubview(field)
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
        self.title = "Профиль Telegram"
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(self.closePage))
        self.view.backgroundColor = .systemGroupedBackground
        let scroll = self.scroll
        scroll.keyboardDismissMode = .interactive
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
        let symbol = UIImageView(image: UIImage(systemName: "gift.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 46)))
        symbol.contentMode = .center
        symbol.tintColor = .systemBlue
        symbol.heightAnchor.constraint(equalToConstant: 66).isActive = true
        self.stack.addArrangedSubview(symbol)
        self.status.numberOfLines = 0
        self.status.font = .preferredFont(forTextStyle: .headline)
        self.status.textAlignment = .center
        self.stack.addArrangedSubview(self.status)
        let note = self.label("В AuraGram оформление видно в профиле Telegram, а визуальные копии — во вкладке «Подарки». Права на NFT, Premium и баланс Telegram не меняются.")
        note.textAlignment = .center
        self.stack.addArrangedSubview(note)
        self.button(self.connect, "", #selector(self.connectTapped))
        self.stack.addArrangedSubview(self.connect)
        self.button(self.publish, "Опубликовать оформление", #selector(self.publishTapped))
        self.stack.addArrangedSubview(self.publish)
        self.unpublish.setTitle("Снять с публикации", for: .normal)
        self.unpublish.setTitleColor(.systemRed, for: .normal)
        self.unpublish.addTarget(self, action: #selector(self.unpublishTapped), for: .touchUpInside)
        self.stack.addArrangedSubview(self.unpublish)
        self.creator.axis = .vertical
        self.creator.spacing = 10
        self.stack.addArrangedSubview(self.creator)
        self.creator.addArrangedSubview(self.label("Выдать подарок", header: true))
        self.field(self.recipient, "@имя или Telegram ID", .asciiCapable)
        self.field(self.template, "https://t.me/nft/PlushPepe-1234", .URL)
        self.field(self.number, "Номер · можно оставить пустым", .numberPad)
        let issue = UIButton(type: .system)
        self.button(issue, "Проверить подарок", #selector(self.issueTapped))
        self.creator.addArrangedSubview(issue)
        self.creator.addArrangedSubview(self.label("Отозвать подарок", header: true))
        self.field(self.revokeId, "ID выдачи AuraGram", .numberPad)
        let revoke = UIButton(type: .system)
        self.button(revoke, "Отозвать", #selector(self.revokeTapped), color: .systemRed)
        self.creator.addArrangedSubview(revoke)
        self.stack.addArrangedSubview(self.label("При подключении сервер получит подписанные Telegram данные профиля, включая ID и имя. Для показа подарков ему передаются ID открытых профилей. Сообщения и контакты не отправляются."))
        self.setRole(false, admin: false)
        #if !AURAGRAM_PREVIEW
        if AuraGramCloudGifts.isConnected(accountId: self.accountId) {
            self.busy("Проверяем подключение…")
            AuraGramCloudGifts.checkRole(accountId: self.accountId) { [weak self] result in
                guard let self else { return }
                switch result {
                case let .success(admin): self.setRole(true, admin: admin)
                case let .failure(error):
                    let expired = (error as NSError).domain == "AuraGramCloud" && (error as NSError).code == 401
                    if expired { AuraGramCloudGifts.disconnect(accountId: self.accountId) }
                    self.setRole(!expired, admin: false)
                    self.status.text = expired ? "Подключись заново" : "Сервер временно недоступен"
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
        self.scroll.contentInset.bottom = overlap
        self.scroll.verticalScrollIndicatorInsets.bottom = overlap
        if overlap > 0, let field = self.creator.arrangedSubviews.first(where: { $0.isFirstResponder }) {
            self.scroll.scrollRectToVisible(field.convert(field.bounds, to: self.scroll).insetBy(dx: 0, dy: -12), animated: !UIAccessibility.isReduceMotionEnabled)
        }
    }

    @objc private func closePage() {
        self.dismiss(animated: !UIAccessibility.isReduceMotionEnabled)
    }

    private func setRole(_ connected: Bool, admin: Bool) {
        self.connected = connected
        self.publish.isHidden = !connected
        self.unpublish.isHidden = !connected
        self.creator.isHidden = !admin
        UIView.performWithoutAnimation {
            self.connect.setTitle(connected ? "Отключить" : "Подключить через @auraloginbot", for: .normal)
            self.connect.layoutIfNeeded()
        }
        self.connect.backgroundColor = connected ? .systemIndigo : .systemBlue
        self.busy(nil)
    }

    private func busy(_ text: String?) {
        self.status.text = text ?? (self.connected ? (self.creator.isHidden ? "Подключено" : "Подключено · Создатель") : "Подарки в профиле")
        self.stack.isUserInteractionEnabled = text == nil
        self.connect.alpha = text == nil ? 1 : 0.6
    }

    private func alert(_ text: String, confirm: String? = nil, action: (() -> Void)? = nil) {
        self.busy(nil)
        let dialog = UIAlertController(title: "AuraGram", message: text, preferredStyle: .alert)
        if let confirm {
            dialog.addAction(UIAlertAction(title: "Отмена", style: .cancel))
            dialog.addAction(UIAlertAction(title: confirm, style: .default) { _ in action?() })
        } else {
            dialog.addAction(UIAlertAction(title: "OK", style: .default))
        }
        self.present(dialog, animated: !UIAccessibility.isReduceMotionEnabled)
    }

    @objc private func publishTapped() {
        #if !AURAGRAM_PREVIEW
        guard let style = AuraGramCosmetics.style(for: self.username) else { return }
        self.alert("Бейдж, рамка, цвет имени, эффекты, подпись, звёзды и выбранное украшение будут видны другим пользователям AuraGram. После изменений нажми эту кнопку снова.", confirm: "Опубликовать") { [weak self] in
            self?.submit(style)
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
        self.view.endEditing(true)
        let recipient = (self.recipient.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let input = (self.template.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let slug = input.hasPrefix("https://t.me/nft/") ? String(input.dropFirst("https://t.me/nft/".count)) : input
        let number = self.number.text ?? ""
        guard slug.range(of: #"^[A-Za-z][A-Za-z0-9]{0,63}-[1-9][0-9]{0,9}$"#, options: .regularExpression) != nil,
              number.isEmpty || (Int32(number) ?? 0) > 0 else {
            self.alert("Укажи ссылку t.me/nft/… и положительный номер или оставь номер пустым.")
            return
        }
        self.busy("Проверяем получателя и подарок…")
        if let id = Int64(recipient), id > 0, id < (1 << 52) {
            self.validateGift(slug, number: Int32(number), recipientId: id, name: recipient)
        } else if recipient.range(of: #"^@?[A-Za-z][A-Za-z0-9_]{3,31}$"#, options: .regularExpression) != nil {
            self.resolve(recipient, bot: false) { [weak self] peer in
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
        self.alert("Удалить выдачу №\(id) из профиля?", confirm: "Отозвать") { [weak self] in
            guard let self else { return }
            self.busy("Отзываем…")
            AuraGramCloudGifts.update(accountId: self.accountId, grantId: id, visibility: nil) { [weak self] result in
                switch result {
                case .success: self?.revokeId.text = ""; self?.alert("Выдача отозвана.")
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
        |> deliverOnMainQueue).start(next: { [weak self] gift in
            guard let self else { return }
            let display = number ?? gift.number
            let payload = "\(recipientId)/\(gift.slug)/\(display)"
            let key = self.retry?.payload == payload ? self.retry?.key ?? UUID().uuidString : UUID().uuidString
            self.alert("\(gift.title) #\(display)\nПолучатель \(name) · ID \(recipientId)\n\nТолько визуальная копия в AuraGram.", confirm: "Выдать") { [weak self] in
                guard let self else { return }
                self.retry = (payload, key)
                self.busy("Выдаём…")
                AuraGramCloudGifts.issue(accountId: self.accountId, requestKey: key, recipientId: recipientId, templateSlug: gift.slug, number: display) { [weak self] result in
                    switch result {
                    case let .success(grant):
                        self?.retry = nil
                        self?.revokeId.text = String(grant.id)
                        self?.alert("Подарок выдан. ID выдачи \(grant.id). Сохрани этот номер для отзыва.")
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
