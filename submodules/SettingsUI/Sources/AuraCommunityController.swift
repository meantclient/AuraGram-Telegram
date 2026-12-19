// SPDX-License-Identifier: GPL-3.0-only
import UIKit
import TelegramCore
import TelegramPresentationData
import SwiftSignalKit
import AccountContext

final class AuraCommunityController: UITableViewController {
    private struct Row {
        let title: String
        let detail: String
        let icon: String
        let tap: (() -> Void)?
        init(_ title: String, _ detail: String, _ icon: String, _ tap: (() -> Void)? = nil) {
            self.title = title
            self.detail = detail
            self.icon = icon
            self.tap = tap
        }
    }

    private let context: AccountContext
    private let admin: Bool
    private var uid: Int64 { self.context.account.peerId.id._internalGetInt64Value() }
    private var sections: [(String, [Row])] = []
    private var task: URLSessionDataTask?
    private let resolution = MetaDisposable()
    private var saving = false
    init(context: AccountContext, admin: Bool) {
        self.context = context
        self.admin = admin
        super.init(style: .insetGrouped)
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { self.task?.cancel(); self.resolution.dispose() }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = self.admin ? "Панель создателя" : "Мой Aura ID"
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(self.close))
        self.navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(self.reload))
        self.reload()
    }
    @objc private func close() { self.dismiss(animated: !UIAccessibility.isReduceMotionEnabled) }

    @objc private func reload() {
        guard !self.saving else { return }
        self.task?.cancel()
        self.sections = [("", [Row("Загружаем…", "", "icloud")])]
        self.tableView.reloadData()
        self.task = AuraGramCloudGifts.dashboard(self.uid) { [weak self] result in
            guard let self else { return }
            switch result {
            case let .success(data): self.populate(data)
            case let .failure(error):
                if (error as NSError).code == NSURLErrorCancelled { return }
                self.sections = [("Подключение", [Row("Повторить", error.localizedDescription, "arrow.clockwise") { [weak self] in self?.reload() }])]
            }
            self.tableView.reloadData()
        }
    }

    private func populate(_ data: AuraDashboard) {
        self.sections.removeAll()
        if self.admin && !data.creator {
            self.sections = [("", [Row("Нет доступа", "Требуется подтверждённый аккаунт создателя.", "lock")])]
            return
        }
        let level = 1 + (data.published ? 1 : 0) + (data.badges.isEmpty ? 0 : 1) + (data.shelf.isEmpty ? 0 : 1) + (data.shelf.contains(where: { $0.featured }) ? 1 : 0)
        if self.admin, let stats = data.stats {
            self.sections.append(("Статистика", [Row("\(stats["members"] ?? 0) участников · \(stats["gifts"] ?? 0) подарков", "Синхронизация сегодня (UTC) · \(stats["today"] ?? 0) чел.", "chart.bar.fill")]))
            self.sections.append(("Управление", [
                Row("Короткий Aura ID", "Номера 1–999 для участников", "number") { [weak self] in self?.prompt("Выдать номер", "Новый номер", "number", target: true) },
                Row("Рекомендовать", "В профиле будут видны дата, причина и автор", "checkmark.seal.fill") { [weak self] in self?.prompt("Рекомендация", "Причина · до 150 символов", "recommend", target: true) },
                Row("Снять рекомендацию", "Убрать отметку из профиля", "minus.circle") { [weak self] in self?.prompt("Снять рекомендацию", "", "recommend", target: true) },
                Row("Бейджи", "Выдать или отозвать значок", "rosette") { [weak self] in self?.chooseBadge() },
                Row("Подарочный код", "Одна активация в течение семи дней", "ticket.fill") { [weak self] in self?.chooseBadge(code:true) },
                Row("Создать коллекцию", "Выбери её в конструкторе при выдаче", "square.stack.3d.up") { [weak self] in self?.prompt("Новая коллекция", "Название · до 36 символов", "collection") },
                Row("Опубликовать новость", "Покажется у всех в «Мой Aura ID»", "megaphone.fill") { [weak self] in self?.prompt("Новость", "Текст · до 450 символов", "news") }
            ]))
            if !data.collections.isEmpty { self.sections.append(("Коллекции", data.collections.map { Row($0, "AuraGram", "shippingbox.fill") })) }
            let flags = [("mood","Статусы"),("recommendations","Рекомендации"),("showcase","Витрина подарков")]
            self.sections.append(("Отображение у всех участников", flags.map { key, title in
                let enabled = data.features[key] ?? true
                return Row(title, enabled ? "Включено" : "Выключено", enabled ? "checkmark.circle.fill" : "circle") { [weak self] in
                    self?.confirm((enabled ? "Отключить " : "Включить ") + title.lowercased() + " для всех?", ["action":"flag","value":key,"enabled":!enabled])
                }
            }))
        } else {
            var profile = [Row("Aura ID \(data.number) · Уровень \(level)/5", "В AuraGram с \(data.since)", "person.crop.circle.fill")]
            if data.features["mood"] != false {
                profile.append(Row("Статус", data.mood ?? "Добавить подпись с анимацией", "sparkles") { [weak self] in self?.prompt("Статус", "Пустая строка снимет статус", "mood") })
            }
            self.sections.append(("Профиль",profile))
            let awards = [("Первый вход",true),("Опубликовано оформление",data.published),("Получен бейдж",!data.badges.isEmpty),("Первый подарок",!data.shelf.isEmpty),("Собрана витрина",data.shelf.contains(where: { $0.featured }))]
            self.sections.append(("Достижения",awards.map { Row($0.0, "", $0.1 ? "checkmark.seal.fill" : "circle") }))
            if data.features["showcase"] != false {
                let rows = data.shelf.map { gift in
                    Row(gift.name, gift.featured ? "Снять с витрины" : "Закрепить в профиле", gift.featured ? "pin.fill" : "gift") { [weak self] in
                        self?.submit(["action":"featureGift","id":gift.id,"enabled":!gift.featured])
                    }
                }
                self.sections.append(("Витрина · до 6 подарков",rows.isEmpty ? [Row("Пока пусто","Здесь появятся видимые подарки AuraGram","gift")] : rows))
            }
        }
        let news = data.news.map { item -> Row in
            if !self.admin { return Row(item.title, item.posted, "newspaper") }
            return Row(item.title, item.posted + " · Снять", "newspaper") { [weak self] in self?.confirm("Снять новость?",["action":"unnews","id":item.id]) }
        }
        self.sections.append(("Новости AuraGram",news.isEmpty ? [Row("Новостей пока нет","","newspaper")] : news))
    }

    private func chooseBadge(code:Bool = false) {
        let menu = AuraDialog(title: code ? "Награда за код" : "Выбери бейдж", message: nil)
        for badge in AuraGramCosmetics.badges {
            menu.addAction(AuraDialogAction(title: badge.title, style: .default) { [weak self] _ in
                if code {
                    let token = "AURA-" + String(UUID().uuidString.replacingOccurrences(of:"-",with:"").prefix(24))
                    self?.confirm("Создать одноразовый код на «\(badge.title)»?",["action":"issueCode","value":badge.id,"code":token])
                } else {
                    self?.prompt(badge.title, "", "badge", target: true, badge: badge.id)
                }
            })
        }
        if code {
            let frames = AuraGramCosmetics.frames.filter { $0.id != "none" }.map { ("Рамка · " + $0.title, "frame." + $0.id) }
            let gradients = AuraGramCosmetics.gradients.filter { $0.id != "solid" }.map { ("Градиент · " + $0.title, "gradient." + $0.id) }
            for (name, value) in frames + gradients {
                menu.addAction(AuraDialogAction(title: name, style: .secondary) { [weak self] _ in
                    let token = "AURA-" + String(UUID().uuidString.replacingOccurrences(of:"-",with:"").prefix(24))
                    self?.confirm("Создать одноразовый код на «\(name)»?", ["action":"issueCode","value":value,"code":token])
                })
            }
        }
        menu.addAction(AuraDialogAction(title: "Отмена", style: .cancel))
        self.present(menu, animated: false)
    }

    private func prompt(_ title: String, _ hint: String, _ action: String, target: Bool = false, badge: String? = nil) {
        let alert = AuraDialog(title: title, message: target ? "Участник должен войти в AuraGram." : nil)
        if target { alert.addTextField { $0.placeholder = "@username или Telegram ID"; $0.autocapitalizationType = .none; $0.autocorrectionType = .no } }
        if !hint.isEmpty { alert.addTextField { $0.placeholder = hint; if action == "number" { $0.keyboardType = .numberPad } } }
        let choices = badge == nil ? ["Далее"] : ["Выдать","Отозвать"]
        for (index, label) in choices.enumerated() {
            alert.addAction(AuraDialogAction(title: label, style: index == 1 ? .destructive : .default) { [weak self, weak alert] _ in
                guard let self, let fields = alert?.textFields else { return }
                let person = fields.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let value = hint.isEmpty ? "" : (fields.last?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if value.isEmpty && !hint.isEmpty && action != "mood" { self.notice("Заполни поле."); return }
                let done: (Int64?) -> Void = { [weak self] id in
                    guard let self else { return }
                    var body: [String:Any] = ["action":action,"value":badge ?? value]
                    if let id { body["uid"] = id }
                    if action == "number" { body["id"] = Int(value) ?? 0 }
                    if badge != nil { body["enabled"] = index == 0 }
                    let to = id.map { "\n\(person) · ID \($0)" } ?? ""
                    self.confirm((badge == nil ? "" : label + " ") + title + to + "\n" + value,body)
                }
                if !target { done(nil); return }
                if let id = Int64(person), id > 0 { done(id); return }
                let handle = person.hasPrefix("@") ? String(person.dropFirst()) : person
                self.resolution.set((self.context.engine.peers.resolvePeerByName(name: handle, referrer: nil, ageLimit: 0) |> deliverOnMainQueue).start(next: { [weak self] result in
                    guard case let .result(peer) = result else { return }
                    guard let peer, case let .user(user) = peer, user.botInfo == nil else { self?.notice("Пользователь не найден."); return }
                    done(peer.id.id._internalGetInt64Value())
                }))
            })
        }
        alert.addAction(AuraDialogAction(title: "Отмена", style: .cancel))
        self.present(alert, animated: false)
    }

    private func confirm(_ text: String, _ body: [String:Any]) {
        let alert = AuraDialog(title: "Подтвердить действие?", message: text)
        alert.addAction(AuraDialogAction(title: "Отмена", style: .cancel))
        alert.addAction(AuraDialogAction(title: "Подтвердить", style: .default) { [weak self] _ in self?.submit(body) })
        self.present(alert, animated: false)
    }
    private func submit(_ body: [String:Any]) {
        guard !self.saving else { return }
        self.saving = true
        self.tableView.isUserInteractionEnabled = false
        AuraGramCloudGifts.edit(self.uid, body) { [weak self] result in
            guard let self else { return }
            self.saving = false
            self.tableView.isUserInteractionEnabled = true
            switch result {
            case .success:
                self.reload()
                if let code = body["code"] as? String {
                    let alert = AuraDialog(title:"Код на 7 дней",message:code)
                    alert.addAction(AuraDialogAction(title:"Скопировать",style:.default) { _ in
                        UIPasteboard.general.setItems([["public.utf8-plain-text":code]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(600)])
                    })
                    alert.addAction(AuraDialogAction(title:"Готово",style:.cancel))
                    self.present(alert, animated: false)
                } else if self.admin { self.notice("Изменения сохранены.") }
            case let .failure(error): self.notice(error.localizedDescription)
            }
        }
    }
    private func notice(_ message: String) {
        let alert = AuraDialog(title: "AuraGram", message: message)
        alert.addAction(AuraDialogAction(title: "Понятно", style: .default))
        self.present(alert, animated: false)
    }

    override func numberOfSections(in tableView: UITableView) -> Int { self.sections.count }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { self.sections[section].1.count }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { self.sections[section].0 }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = self.sections[indexPath.section].1[indexPath.row]
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.textLabel?.text = row.title
        cell.textLabel?.numberOfLines = 0
        cell.detailTextLabel?.text = row.detail
        cell.detailTextLabel?.numberOfLines = 0
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.imageView?.image = UIImage(systemName: row.icon)
        cell.tintColor = AuraGramAppearance.effectiveAccent
        cell.accessoryType = row.tap == nil ? .none : .disclosureIndicator
        cell.selectionStyle = row.tap == nil ? .none : .default
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        self.sections[indexPath.section].1[indexPath.row].tap?()
    }
}
