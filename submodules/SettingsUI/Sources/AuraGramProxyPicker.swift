// SPDX-License-Identifier: GPL-3.0-only
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramCore
import SwiftSignalKit
import MtProtoKit
#endif

// Only explicit public IPv4 literals from a fixed catalog. Never forward a feed URL to the OS.
struct AuraGramProxyCandidate {
    let host: String
    let port: Int32
    let secret: String

    static func parse(_ line: String) -> AuraGramProxyCandidate? {
        guard line.utf8.count <= 900, let url = URLComponents(string: line),
              url.scheme == "tg", url.host == "proxy", url.user == nil, url.password == nil, url.port == nil,
              url.path.isEmpty, url.fragment == nil, let items = url.queryItems, items.count == 3,
              let host = items.first(where: { $0.name == "server" })?.value,
              let rawPort = items.first(where: { $0.name == "port" })?.value, let port = Int32(rawPort),
              port == 443 || port == 80 || (1024...65535).contains(port),
              let secret = items.first(where: { $0.name == "secret" })?.value, secret.count <= 550,
              secret.count.isMultiple(of: 2), secret.utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }),
              secret.count == 32 || (secret.count == 34 && secret.lowercased().hasPrefix("dd")) || (secret.count > 34 && secret.lowercased().hasPrefix("ee"))
        else { return nil }
        let bytes = host.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt8($0) }
        guard bytes.count == 4, bytes.map({ String($0) }).joined(separator: ".") == host else { return nil }
        let a = bytes[0], b = bytes[1], c = bytes[2]
        guard a > 0, a < 224, a != 10, a != 127,
              !(a == 100 && (64...127).contains(b)), !(a == 169 && b == 254),
              !(a == 172 && (16...31).contains(b)), !(a == 192 && (b == 0 || b == 168 || (b == 88 && c == 99))),
              !(a == 198 && (b == 18 || b == 19 || (b == 51 && c == 100))),
              !(a == 203 && b == 0 && c == 113) else { return nil }
        return AuraGramProxyCandidate(host: host, port: port, secret: secret)
    }
}

final class AuraGramProxyPicker: UITableViewController {
    private var message = "Проверь доступность публичных MTProto-прокси с этого телефона и выбери сервер."
    private var busy = false
    private var results: [(address: String, ping: Int, select: () -> Void)] = []
    #if !AURAGRAM_PREVIEW
    private let network: Network
    private let accountManager: AccountManager<TelegramAccountManagerTypes>
    private var task: URLSessionDataTask?
    private var statuses: ProxyServersStatuses?
    private let monitoring = MetaDisposable()
    private let connection = MetaDisposable()
    private var generation = 0
    private var lastBatch = Set<String>()

    init(network: Network, accountManager: AccountManager<TelegramAccountManagerTypes>) {
        self.network = network
        self.accountManager = accountManager
        super.init(style: .insetGrouped)
    }

    deinit {
        self.task?.cancel()
        self.monitoring.dispose()
        self.connection.dispose()
    }
    #else
    init() { super.init(style: .insetGrouped) }
    #endif

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = "Telegram без VPN"
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(self.close))
    }

    @objc private func close() { self.dismiss(animated: !UIAccessibility.isReduceMotionEnabled) }

    override func numberOfSections(in tableView: UITableView) -> Int { return self.results.isEmpty ? 1 : 2 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return section == 0 ? 1 : self.results.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return section == 0 ? self.message : "Доступные серверы"
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        return section == 0 ? "По нажатию загрузится каталог iwizard7/MTProxy_list с GitHub и начнётся проверка до пяти сторонних серверов. Они увидят твой IP. Подключайся только к тем, кому доверяешь. Выбор действует для всех аккаунтов Telegram. Отключить можно в «Мои прокси»." : "Чем меньше задержка, тем быстрее отклик. Доступность может меняться."
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        cell.textLabel?.numberOfLines = 0
        if indexPath.section == 0 {
            cell.imageView?.image = UIImage(systemName: "network")
            cell.textLabel?.text = self.busy ? "Проверяем…" : (self.results.isEmpty ? "Подобрать прокси" : "Проверить другие")
            cell.textLabel?.textColor = self.busy ? .secondaryLabel : .systemBlue
            cell.selectionStyle = self.busy ? .none : .default
        } else {
            let item = self.results[indexPath.row]
            cell.textLabel?.text = item.address
            cell.detailTextLabel?.text = "\(item.ping) мс"
            cell.detailTextLabel?.textColor = .systemGreen
            cell.accessoryType = .disclosureIndicator
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard !self.busy else { return }
        if indexPath.section == 0 {
            #if !AURAGRAM_PREVIEW
            self.fetch()
            #endif
        } else {
            let item = self.results[indexPath.row]
            let alert = UIAlertController(title: "Подключить MTProto?", message: "Трафик Telegram пойдёт через \(item.address). В списке чатов может появиться канал владельца прокси.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
            alert.addAction(UIAlertAction(title: "Подключить", style: .default) { _ in item.select() })
            self.present(alert, animated: !UIAccessibility.isReduceMotionEnabled)
        }
    }

    #if !AURAGRAM_PREVIEW
    private func fetch() {
        guard let url = URL(string: "https://iwizard7.github.io/MTProxy_list/best.txt") else { return }
        self.generation += 1
        self.connection.set(nil)
        self.results = []
        self.busy = true
        self.message = "Загружаем каталог"
        self.tableView.reloadData()
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 15
        config.httpCookieStorage = nil
        let session = URLSession(configuration: config)
        self.task = session.dataTask(with: url) { [weak self] data, response, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                guard let response = response as? HTTPURLResponse, response.statusCode == 200, response.url == url,
                      let data, data.count <= 65536, let text = String(data: data, encoding: .utf8) else {
                    self.finish("Каталог недоступен. Повтори попытку или добавь свой прокси.")
                    return
                }
                var seen = Set<String>()
                var servers: [ProxyServerSettings] = []
                for line in text.split(whereSeparator: { $0.isNewline }) {
                    guard let entry = AuraGramProxyCandidate.parse(String(line)),
                          let secret = MTProxySecret.parse(entry.secret), seen.insert(entry.host).inserted else { continue }
                    servers.append(ProxyServerSettings(host: entry.host, port: entry.port, connection: .mtp(secret: secret.serialize())))
                }
                let fresh = servers.filter { !self.lastBatch.contains($0.host) }
                let batch = Array((fresh.isEmpty ? servers : fresh).prefix(5))
                if fresh.isEmpty { self.lastBatch.removeAll() }
                self.lastBatch.formUnion(batch.map { $0.host })
                self.check(batch)
            }
        }
        self.task?.resume()
        session.finishTasksAndInvalidate()
    }

    private func finish(_ message: String) {
        self.generation += 1
        self.monitoring.set(nil)
        self.statuses = nil
        self.message = message
        self.busy = false
        self.tableView.reloadData()
    }

    private func check(_ servers: [ProxyServerSettings]) {
        guard !servers.isEmpty else { self.finish("В каталоге нет подходящих серверов."); return }
        self.message = "Проверяем доступность MTProto"
        self.tableView.reloadData()
        let current = self.generation
        let probe = ProxyServersStatuses(network: self.network, servers: .single(servers))
        self.statuses = probe
        let complete: () -> Void = { [weak self] in
            guard let self, self.generation == current else { return }
            self.results.sort { $0.ping < $1.ping }
            self.finish(self.results.isEmpty ? "Серверы не ответили. Попробуй другую группу." : "Выбери сервер для подключения")
        }
        self.monitoring.set((probe.statuses() |> deliverOnMainQueue).start(next: { [weak self] values in
            guard let self, current == self.generation else { return }
            var completed = 0
            self.results.removeAll()
            for server in servers {
                switch values[server] ?? .checking {
                case .checking: continue
                case .notAvailable: completed += 1
                case let .available(delay):
                    completed += 1
                    self.results.append(("\(server.host):\(server.port)", Int(delay * 1000), { [weak self] in self?.enable(server) }))
                }
            }
            if completed == servers.count { complete() }
        }))
        DispatchQueue.main.asyncAfter(deadline: .now() + 8.0, execute: complete)
    }

    private func enable(_ server: ProxyServerSettings) {
        self.message = "Подключаемся к \(server.host)"
        self.tableView.reloadData()
        let _ = (updateProxySettingsInteractively(accountManager: self.accountManager, { previous in
            var value = previous
            if !value.servers.contains(server) { value.servers.insert(server, at: 0) }
            value.activeServer = server
            value.enabled = true
            return value
        }) |> deliverOnMainQueue).startStandalone(completed: { [weak self] in
            guard let self else { return }
            self.connection.set((self.network.connectionStatus |> deliverOnMainQueue).start(next: { [weak self] status in
                guard let self else { return }
                switch status {
                case let .online(address) where address == server.host:
                    self.message = "Telegram подключён через \(server.host)"
                case .waitingForNetwork:
                    self.message = "Нет доступа к сети"
                case let .connecting(_, issues) where issues:
                    self.message = "Сервер не отвечает. Выбери другой."
                default:
                    self.message = "Проверяем подключение к \(server.host)"
                }
                self.tableView.reloadData()
            }))
        })
    }
    #endif
}
