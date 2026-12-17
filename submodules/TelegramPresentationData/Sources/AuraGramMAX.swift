// SPDX-License-Identifier: GPL-3.0-only
import UIKit
import SafariServices

public struct AuraGramMAXChat: Codable, Equatable {
    public let id: Int
    public let title: String
    public let link: String
}

public enum AuraGramMAX {
    public static let changed = Notification.Name("AuraGramMAXChanged")
    private static let home = "https://web.max.ru/"

    // A small source mark immediately to the left of the name. No remote icon fetch.
    public static let badge: UIImage = {
        let size = CGSize(width: 38, height: 38)
        return UIGraphicsImageRenderer(size: size).image { renderer in
            let ctx = renderer.cgContext
            let rect = CGRect(origin: .zero, size: size)
            UIBezierPath(roundedRect: rect, cornerRadius: 12).addClip()
            let colors = [UIColor(red: 0.02, green: 0.75, blue: 1.0, alpha: 1).cgColor,
                          UIColor(red: 0.19, green: 0.31, blue: 1.0, alpha: 1).cgColor,
                          UIColor(red: 0.56, green: 0.10, blue: 0.98, alpha: 1).cgColor]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: nil) {
                ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 34, y: 38), options: [])
            }
            UIColor.white.setFill()
            let bubble = UIBezierPath()
            bubble.move(to: CGPoint(x: 7, y: 30))
            bubble.addCurve(to: CGPoint(x: 5, y: 18), controlPoint1: CGPoint(x: 8, y: 26), controlPoint2: CGPoint(x: 5, y: 24))
            bubble.addCurve(to: CGPoint(x: 19, y: 5), controlPoint1: CGPoint(x: 5, y: 10), controlPoint2: CGPoint(x: 11, y: 5))
            bubble.addCurve(to: CGPoint(x: 33, y: 19), controlPoint1: CGPoint(x: 27, y: 5), controlPoint2: CGPoint(x: 33, y: 11))
            bubble.addCurve(to: CGPoint(x: 14, y: 32), controlPoint1: CGPoint(x: 33, y: 29), controlPoint2: CGPoint(x: 24, y: 35))
            bubble.addQuadCurve(to: CGPoint(x: 7, y: 30), controlPoint: CGPoint(x: 6, y: 34))
            bubble.close()
            bubble.append(UIBezierPath(ovalIn: CGRect(x: 11, y: 11, width: 16, height: 16)))
            bubble.usesEvenOddFillRule = true
            bubble.fill()
        }
    }()

    static func checkedURL(_ value: String) -> URL? {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.utf8.count <= 1024, let parts = URLComponents(string: text), parts.scheme == "https",
              let host = parts.host?.lowercased(), ["web.max.ru", "max.ru"].contains(host),
              parts.port == nil, parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
              parts.percentEncodedPath.range(of: #"^/[a-zA-Z0-9_-]+(?:/[a-zA-Z0-9_-]+)*/?$"#, options: .regularExpression) != nil,
              !["login", "auth", "oauth", "logout", "sso"].contains(parts.path.split(separator: "/").first?.lowercased() ?? "")
        else { return nil }
        return parts.url
    }

    // Accept one link per line, optionally preceded by its display name.
    // Validate the entire batch before committing any changes.
    static func merging(_ text: String, into existing: [AuraGramMAXChat]) -> [AuraGramMAXChat]? {
        guard text.utf8.count <= 24576 else { return nil }
        let lines = text.split(whereSeparator: { $0.isNewline })
        guard (1...20).contains(lines.count) else { return nil }
        var pending: [AuraGramMAXChat] = []
        var used = Set<String>()
        var next = existing.map(\.id).min() ?? 0
        for line in lines {
            let parts = line.split(whereSeparator: { $0.isWhitespace })
            guard let last = parts.last, let url = checkedURL(String(last)) else { return nil }
            let link = url.absoluteString
            guard used.insert(link).inserted else { continue }
            let previous = existing.first(where: { $0.link == link })
            let label = parts.dropLast().joined(separator: " ")
            guard label.count <= 64, !label.contains("://") else { return nil }
            let title = label.isEmpty ? (previous?.title ?? String(url.lastPathComponent.prefix(64))) : label
            if previous == nil {
                guard next > Int.min + 2 else { return nil }
                next -= 1
            }
            pending.append(AuraGramMAXChat(id: previous?.id ?? next, title: title, link: link))
        }
        let result = pending + existing.filter { !used.contains($0.link) }
        return result.count <= 20 ? result : nil
    }

    private static func key(_ account: Int64) -> String { "auragram.max.links.v1.\(account)" }

    public static func chats(account: Int64) -> [AuraGramMAXChat] {
        guard let data = UserDefaults.standard.data(forKey: self.key(account)),
              let values = try? JSONDecoder().decode([AuraGramMAXChat].self, from: data) else { return [] }
        var seen = Set<Int>()
        return values.prefix(20).filter { $0.id < 0 && $0.id > Int.min + 1 && self.checkedURL($0.link) != nil && seen.insert($0.id).inserted }
    }

    static func save(_ items: [AuraGramMAXChat], account: Int64) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: self.key(account))
        NotificationCenter.default.post(name: self.changed, object: nil)
    }

    public static func open(_ item: AuraGramMAXChat? = nil, from controller: UIViewController) {
        let destination = item == nil ? URL(string: self.home) : self.checkedURL(item?.link ?? "")
        guard let url = destination else { return }
        let browser = SFSafariViewController(url: url)
        controller.present(browser, animated: !UIAccessibility.isReduceMotionEnabled)
    }

    public static func manage(account: Int64, from controller: UIViewController) {
        let list = AuraGramMAXList(style: .insetGrouped)
        list.account = account
        controller.present(AuraPanelNavigation(panel: list), animated: AuraOptions.motion)
    }
}

private final class AuraGramMAXList: UITableViewController {
    var account: Int64 = 0
    private var entries: [AuraGramMAXChat] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = "Чаты MAX"
        self.entries = AuraGramMAX.chats(account: self.account)
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(self.close))
    }

    @objc private func close() { self.dismiss(animated: !UIAccessibility.isReduceMotionEnabled) }

    override func numberOfSections(in tableView: UITableView) -> Int { return self.entries.isEmpty ? 1 : 2 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return section == 0 ? 3 : self.entries.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return section == 1 ? "В списке «Все чаты»" : nil
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        return section == 0 ? "Вставь одну или несколько ссылок, каждую с новой строки. Перед ссылкой можно указать имя. Переписка откроется в MAX Web." : "Смахни влево, чтобы убрать ссылку из AuraGram. Переписка останется в MAX."
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.accessoryType = .disclosureIndicator
        if indexPath.section == 0 {
            cell.imageView?.image = UIImage(systemName: ["safari", "plus.circle", "doc.on.clipboard"][indexPath.row])
            cell.textLabel?.text = ["Открыть MAX Web", "Добавить ссылку", "Вставить ссылки"][indexPath.row]
        } else {
            cell.imageView?.image = AuraGramMAX.badge
            cell.textLabel?.text = self.entries[indexPath.row].title
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        if indexPath.section == 1 {
            AuraGramMAX.open(self.entries[indexPath.row], from: self)
        } else if indexPath.row == 0 {
            AuraGramMAX.open(from: self)
        } else if indexPath.row == 1 {
            self.addLink()
        } else {
            self.pasteLinks()
        }
    }

    private func pasteLinks() {
        let input = UIPasteboard.general.string ?? ""
        guard let items = AuraGramMAX.merging(input, into: self.entries) else {
            let help = AuraDialog(title: "Проверь ссылки", message: "Подойдут прямые ссылки max.ru или web.max.ru без параметров. Каждую укажи с новой строки, например «Иван https://max.ru/u/ivan». Можно закрепить до 20 чатов.")
            help.addAction(AuraDialogAction(title: "Понятно", style: .default))
            self.present(help, animated: false)
            return
        }
        let links = Set(input.split(whereSeparator: { $0.isWhitespace }).compactMap { AuraGramMAX.checkedURL(String($0))?.absoluteString })
        let selected = items.filter { links.contains($0.link) }
        let message = selected.map { "\($0.title)\n\($0.link)" }.joined(separator: "\n\n")
        let confirmation = AuraDialog(title: "Закрепить чаты (\(selected.count))?", message: message)
        confirmation.addAction(AuraDialogAction(title: "Закрепить", style: .default) { [weak self] _ in
            guard let self else { return }
            self.entries = items
            AuraGramMAX.save(items, account: self.account)
            self.tableView.reloadData()
        })
        confirmation.addAction(AuraDialogAction(title: "Отмена", style: .cancel))
        self.present(confirmation, animated: false)
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool { return indexPath.section == 1 }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete, indexPath.section == 1 else { return }
        self.entries.remove(at: indexPath.row)
        AuraGramMAX.save(self.entries, account: self.account)
        self.tableView.reloadData()
    }

    private func addLink(title: String = "", link: String = "", error: String? = nil) {
        let dialog = AuraDialog(title: "Добавить чат MAX", message: error ?? "Вставь ссылку MAX. Имя можно оставить пустым или изменить, повторно добавив ту же ссылку.")
        dialog.addTextField { field in field.placeholder = "Название по желанию"; field.text = title }
        dialog.addTextField { field in
            field.placeholder = "https://web.max.ru/…"
            field.text = link
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.keyboardType = .URL
        }
        dialog.addAction(AuraDialogAction(title: "Отмена", style: .cancel))
        dialog.addAction(AuraDialogAction(title: "Добавить", style: .default) { [weak self, weak dialog] _ in
            guard let self, let fields = dialog?.textFields else { return }
            var name = String((fields[0].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
            let raw = fields[1].text ?? ""
            let old = self.entries.first { $0.link == raw.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard let url = AuraGramMAX.checkedURL(raw), old != nil || self.entries.count < 20 else {
                let message = self.entries.count >= 20 && old == nil ? "Можно закрепить до 20 чатов. Удали одну из ссылок." : "Введи прямую ссылку https://max.ru/… или https://web.max.ru/… без дополнительных параметров."
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.addLink(title: name, link: raw, error: message) }
                return
            }
            if name.isEmpty { name = old?.title ?? String(url.lastPathComponent.prefix(64)) }
            let id = old?.id ?? ((self.entries.map { $0.id }.min() ?? 0) - 1)
            self.entries.removeAll { $0.link == url.absoluteString }
            self.entries.insert(AuraGramMAXChat(id: id, title: name, link: url.absoluteString), at: 0)
            AuraGramMAX.save(self.entries, account: self.account)
            self.tableView.reloadData()
        })
        self.present(dialog, animated: false)
    }
}
