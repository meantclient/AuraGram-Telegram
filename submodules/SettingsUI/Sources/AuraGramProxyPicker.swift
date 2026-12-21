// SPDX-License-Identifier: GPL-3.0-only
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramPresentationData
#endif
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
    private var automatic = false
    private let preferences = MetaDisposable()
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
        self.preferences.dispose()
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
        #if !AURAGRAM_PREVIEW
        self.preferences.set((auraProxySettings(self.accountManager) |> deliverOnMainQueue).start(next:{ [weak self] settings in
            self?.automatic = settings.auraAuto
            self?.tableView.reloadData()
        }))
        #endif
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(self.close))
    }

    @objc private func close() { self.dismiss(animated: !UIAccessibility.isReduceMotionEnabled) }

    override func numberOfSections(in tableView: UITableView) -> Int { return self.results.isEmpty ? 1 : 2 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return section == 0 ? 2 : self.results.count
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
        if indexPath.section == 0 && indexPath.row == 1 {
            let toggle = UISwitch()
            #if !AURAGRAM_PREVIEW
            toggle.isOn = self.automatic
            toggle.addAction(UIAction { [weak self,weak toggle] _ in
                guard let self else { return }
                toggle?.setOn(self.automatic,animated:true)
                self.toggleAuto()
            },for:.valueChanged)
            #endif
            cell.imageView?.image = UIImage(systemName:"arrow.triangle.2.circlepath")
            cell.textLabel?.text = "Автоподбор при сбое"
            cell.accessoryView = toggle
            return cell
        }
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
        if indexPath.section == 0 && indexPath.row == 1 {
            #if !AURAGRAM_PREVIEW
            self.toggleAuto()
            #endif
            return
        }
        guard !self.busy else { return }
        if indexPath.section == 0 {
            #if !AURAGRAM_PREVIEW
            self.fetch()
            #endif
        } else {
            let item = self.results[indexPath.row]
            let alert = AuraDialog(title: "Подключить MTProto?", message: "Трафик Telegram пойдёт через \(item.address). В списке чатов может появиться канал владельца прокси.")
            alert.addAction(AuraDialogAction(title: "Отмена", style: .cancel))
            alert.addAction(AuraDialogAction(title: "Подключить", style: .default) { _ in item.select() })
            self.present(alert, animated: false)
        }
    }

    #if !AURAGRAM_PREVIEW
    private func toggleAuto() {
        let enabled = !self.automatic
        let manager = self.accountManager
        let apply: () -> Void = { setAuraAutomaticProxy(manager, enabled: enabled) }
        if !enabled { apply(); return }
        let alert = AuraDialog(title:"Подбирать прокси автоматически?",message:"Если Telegram долго не подключается, пока приложение открыто, AuraGram проверит публичные серверы из каталога GitHub и сменит маршрут всех аккаунтов. Серверы увидят IP. Возможны каналы спонсоров. При ручной смене прокси автоподбор отключится.")
        alert.addAction(AuraDialogAction(title:"Отмена",style:.cancel))
        alert.addAction(AuraDialogAction(title:"Включить",style:.default) { _ in apply() })
        self.present(alert, animated: false)
    }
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
            value.auraAuto = false
            value.auraManaged = nil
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

#if !AURAGRAM_PREVIEW
func setAuraAutomaticProxy(_ manager: AccountManager<TelegramAccountManagerTypes>, enabled: Bool) {
            let _ = updateProxySettingsInteractively(accountManager:manager,auraSelection:true,{ current in
                var next = current
                next.auraAuto = enabled
                if !enabled, let managed = next.auraManaged {
                    next.servers.removeAll { $0 == managed }
                    if next.activeServer == managed { next.activeServer = nil; next.enabled = false }
                    next.auraManaged = nil
                }
                return next
            }).startStandalone()
}

func auraProxySettings(_ manager: AccountManager<TelegramAccountManagerTypes>) -> Signal<ProxySettings, NoError> {
    return manager.sharedData(keys:[SharedDataKeys.proxySettings]) |> map { data in
        data.entries[SharedDataKeys.proxySettings]?.get(ProxySettings.self) ?? ProxySettings.defaultSettings
    } |> distinctUntilChanged
}

/// Owned by the foreground account, independently of whether Settings is visible.
public final class AuraAutoProxy {
    private let network: Network
    private let manager: AccountManager<TelegramAccountManagerTypes>
    private let watch = MetaDisposable()
    private let monitoring = MetaDisposable()
    private var probe: ProxyServersStatuses?
    private var task: URLSessionDataTask?
    private var generation = 0
    private var lastBatch = Set<String>()
    private var failed = Set<String>()
    private var pause: TimeInterval = 15
    private var pending: ProxySettings?
    private static let key = "auragram.proxy.public.v1"
    private static let catalog = URL(string:"https://iwizard7.github.io/MTProxy_list/best.txt")!

    public init(network: Network, manager: AccountManager<TelegramAccountManagerTypes>, foreground: Signal<Bool,NoError>) {
        self.network = network
        self.manager = manager
        self.watch.set((combineLatest(auraProxySettings(manager),network.connectionStatus,foreground)
        |> deliverOnMainQueue).start(next: { [weak self] settings, state, active in
            guard let self else { return }
            guard settings.auraAuto && active else { self.cancel(); return }
            switch state {
            case .online, .updating:
                self.cancel()
                self.failed.removeAll()
                self.lastBatch.removeAll()
                self.pause = 15
            case .waitingForNetwork:
                self.cancel()
            case let .connecting(_, issues):
                if self.pending == settings { return }
                self.cancel()
                self.pending = settings
                let token = self.generation
                DispatchQueue.main.asyncAfter(deadline:.now() + (issues ? 1.5 : 6.0)) { [weak self] in
                    guard let self, self.generation == token else { return }
                    if let host = settings.effectiveActiveServer?.host { self.failed.insert(host) }
                    let lines = UserDefaults.standard.stringArray(forKey:Self.key) ?? []
                    self.check(lines,token:token,cached:true)
                }
            }
        }))
    }
    deinit { self.watch.dispose(); self.task?.cancel(); self.monitoring.dispose() }

    private func cancel() {
        self.generation += 1
        self.pending = nil
        self.task?.cancel()
        self.task = nil
        self.monitoring.set(nil)
        self.probe = nil
    }
    private func fetch(_ token:Int) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 15
        config.httpCookieStorage = nil
        let session = URLSession(configuration:config)
        self.task = session.dataTask(with:Self.catalog) { [weak self] data,response,_ in
            DispatchQueue.main.async {
                guard let self, token == self.generation else { return }
                guard let response = response as? HTTPURLResponse, response.statusCode == 200,response.url == Self.catalog,
                      let data, data.count <= 65536, let text = String(data:data,encoding:.utf8) else { self.retry(token); return }
                let lines = text.split(whereSeparator:{ $0.isNewline }).map(String.init).filter { AuraGramProxyCandidate.parse($0) != nil }
                if !lines.isEmpty { UserDefaults.standard.set(Array(lines.prefix(40)),forKey:Self.key) }
                self.check(lines,token:token,cached:false)
            }
        }
        self.task?.resume()
        session.finishTasksAndInvalidate()
    }
    private func retry(_ token:Int) {
        guard token == self.generation else { return }
        let delay = self.pause
        self.pause = min(300,delay*2)
        DispatchQueue.main.asyncAfter(deadline:.now()+delay) { [weak self] in
            guard let self, token == self.generation else { return }
            if self.pause >= 120 { self.failed.removeAll(); self.lastBatch.removeAll() }
            self.check(UserDefaults.standard.stringArray(forKey:Self.key) ?? [],token:token,cached:true)
        }
    }
    private func check(_ lines:[String], token:Int, cached:Bool) {
        guard token == self.generation, let previous = self.pending else { return }
        var batch:[ProxyServerSettings] = []
        for line in lines {
            guard let item = AuraGramProxyCandidate.parse(line),item.host != previous.effectiveActiveServer?.host,
                  !self.failed.contains(item.host), !self.lastBatch.contains(item.host),
                  let secret = MTProxySecret.parse(item.secret) else { continue }
            self.lastBatch.insert(item.host)
            batch.append(ProxyServerSettings(host:item.host,port:item.port,connection:.mtp(secret:secret.serialize())))
            if batch.count == 5 { break }
        }
        if batch.isEmpty {
            if cached { self.fetch(token) } else { self.lastBatch.removeAll(); self.retry(token) }
            return
        }
        let servers = batch
        let probe = ProxyServersStatuses(network:self.network,servers:.single(servers))
        self.probe = probe
        var fastest: (ProxyServerSettings,Double)?
        let finish: () -> Void = { [weak self,weak probe] in
            guard let self, let probe, token == self.generation, self.probe === probe else { return }
            self.probe = nil
            self.monitoring.set(nil)
            guard let candidate = fastest?.0 else {
                // Try a different batch before waiting for backoff. Each host is tried once per pass.
                if self.lastBatch.count < 40 && lines.count > self.lastBatch.count {
                    DispatchQueue.main.async { [weak self] in self?.check(lines, token: token, cached: cached) }
                } else if cached { self.fetch(token) } else { self.retry(token) }
                return
            }
            let _ = updateProxySettingsInteractively(accountManager:self.manager, auraSelection:true, { current in
                guard current.auraAuto && current == previous else { return current }
                var updated = current
                if let managed = current.auraManaged { updated.servers.removeAll { $0 == managed } }
                updated.auraManaged = updated.servers.contains(candidate) ? nil : candidate
                if updated.auraManaged != nil { updated.servers.insert(candidate,at:0) }
                updated.activeServer = candidate
                updated.enabled = true
                return updated
            }).startStandalone()
        }
        self.monitoring.set((probe.statuses() |> deliverOnMainQueue).start(next: { values in
            var complete = 0
            for server in servers {
                switch values[server] ?? .checking {
                case .checking: continue
                case .notAvailable: complete += 1
                case let .available(delay):
                    complete += 1
                    if delay < (fastest?.1 ?? .infinity) { fastest = (server, delay) }
                }
            }
            if complete == servers.count || (fastest?.1 ?? .infinity) < 0.20 { finish() }
        }))
        DispatchQueue.main.asyncAfter(deadline:.now()+8,execute:finish)
    }
}
#endif
