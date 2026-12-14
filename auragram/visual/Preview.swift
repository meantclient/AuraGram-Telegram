// Copyright (C) 2026 AuraGram contributors. SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import UIKit

@main
final class PreviewApp: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        return true
    }
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default", sessionRole: session.role)
        configuration.delegateClass = PreviewScene.self
        return configuration
    }
}

final class PreviewScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .dark
        window.rootViewController = PreviewController()
        self.window = window
        window.makeKeyAndVisible()
    }
}

private final class PreviewController: UIViewController, UITableViewDataSource {
    private let table = UITableView(frame: .zero, style: .plain)
    private let heading = UILabel()
    private let note = UILabel()
    private let backdrop = AuraListBackdrop()
    private let dock = AuraGramDockView(frame: .zero)
    private let items = [
        UITabBarItem(title: "Чаты", image: UIImage(systemName: "bubble.left.and.bubble.right.fill"), tag: 0),
        UITabBarItem(title: "Контакты", image: UIImage(systemName: "person.2.fill"), tag: 1),
        UITabBarItem(title: "Настройки", image: UIImage(systemName: "gearshape.fill"), tag: 2)
    ]
    private var selected = 0
    private var scheduled = false
    private var startTimer: Timer?
    private var appliedSize = CGSize.zero
    private var appliedSafeInsets = UIEdgeInsets.zero
    private let names = ["Александр", "Избранное", "Дизайн AuraGram", "Мария", "Разработка", "Новости", "Друзья", "Екатерина", "Музыка", "Фотографии"]

    override var prefersStatusBarHidden: Bool { return true }
    override func viewDidLoad() {
        super.viewDidLoad()
        self.table.dataSource = self
        self.table.rowHeight = 72
        self.table.separatorStyle = .none
        self.table.separatorInset.left = 72
        self.heading.font = .systemFont(ofSize: 32, weight: .bold)
        self.heading.textColor = .white
        self.note.font = .systemFont(ofSize: 12, weight: .medium)
        self.note.textColor = .lightGray
        self.note.text = "AuraGram · проверка компонента · тестовые данные"
        for child in [self.table, self.heading, self.note, self.dock] { self.view.addSubview(child) }
        self.items[0].badgeValue = "24"
        self.dock.selectedAction = { [weak self] index, _ in self?.show(style: AuraGramAppearance.style, selected: index, animated: true) }
        self.assertGeometry()
        AuraGramAppearance.style = .liquidGlass
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard self.appliedSize != self.view.bounds.size || self.appliedSafeInsets != self.view.safeAreaInsets else { return }
        self.appliedSize = self.view.bounds.size
        self.appliedSafeInsets = self.view.safeAreaInsets
        self.heading.frame = CGRect(x: 22, y: 43, width: self.view.bounds.width - 44, height: 44)
        self.note.frame = CGRect(x: 22, y: 85, width: self.view.bounds.width - 44, height: 20)
        self.table.frame = CGRect(x: 0, y: 110, width: self.view.bounds.width, height: self.view.bounds.height - 110)
        self.table.contentInset.bottom = self.view.safeAreaInsets.bottom + 86
        self.show(style: AuraGramAppearance.style, selected: self.selected, animated: false)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try! "Window visible".write(to: documents.appendingPathComponent("ready.txt"), atomically: true, encoding: .utf8)
        self.startTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] timer in
            if FileManager.default.fileExists(atPath: documents.appendingPathComponent("start.txt").path) {
                timer.invalidate()
                self?.startPhases()
            }
        }
    }

    private func startPhases() {
        if !self.scheduled {
            self.scheduled = true
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            try! "Phase zero".write(to: documents.appendingPathComponent("started.txt"), atomically: true, encoding: .utf8)
            let phases: [(Double, AuraGramAppearanceStyle, Int, Bool)] = [
                (3, .liquidGlass, 1, false), (5, .liquidGlass, 2, false), (7, .liquidGlass, 0, false),
                (9, .material3, 0, false), (11, .nothing, 1, false),
                (13, .nothing, 2, true), (15, .nothing, 0, true)
            ]
            for (delay, style, selected, reduceMotion) in phases {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard let self else { return }
                    self.dock.reduceMotionOverride = reduceMotion
                    self.show(style: style, selected: selected, animated: true)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.12) { [weak self] in
                guard let self else { return }
                self.items[0].badgeValue = "25"
                self.dock.update(items: self.items, selected: self.selected, maximumWidth: self.view.bounds.width - 32, animated: false)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 17) { [weak self] in
                self?.table.setContentOffset(CGPoint(x: 0, y: 300), animated: true)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 18) {
                let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("completed.txt")
                try! "All fixture phases completed".write(to: url, atomically: true, encoding: .utf8)
            }
        }
    }

    private func show(style: AuraGramAppearanceStyle, selected: Int, animated: Bool) {
        self.selected = selected
        AuraGramAppearance.style = style
        self.heading.text = self.items[selected].title
        self.view.backgroundColor = style == .nothing ? .black : UIColor(red: 0.06, green: 0.08, blue: 0.13, alpha: 1)
        self.backdrop.update(in: self.view.layer, size: self.view.bounds.size, visible: selected == 0)
        self.table.backgroundColor = selected == 0 ? .clear : self.view.backgroundColor
        self.heading.font = AuraRowStyle.font(28, weight: .bold)
        self.note.textColor = AuraRowStyle(style).secondaryText
        self.table.reloadData()
        let size = self.dock.update(items: self.items, selected: selected, maximumWidth: self.view.bounds.width - 32, animated: animated)
        let frame = CGRect(x: (self.view.bounds.width - size.width) / 2, y: self.view.bounds.height - self.view.safeAreaInsets.bottom - 12 - 62, width: size.width, height: size.height)
        if animated && !self.dock.reduceMotionOverride {
            UIView.animate(withDuration: 0.36, delay: 0, usingSpringWithDamping: 0.86, initialSpringVelocity: 0, options: [.beginFromCurrentState], animations: { self.dock.frame = frame })
        } else {
            UIView.performWithoutAnimation { self.dock.frame = frame }
        }
        print("AURAGRAM_PHASE style=\(style.rawValue) selected=\(selected) reduceMotion=\(self.dock.reduceMotionOverride)")
    }

    private func assertGeometry() {
        for width: CGFloat in [288, 343, 398, 812] {
            for style in AuraGramAppearanceStyle.allCases {
                AuraGramAppearance.style = style
                let probe = AuraGramDockView(frame: .zero)
                for selected in 0..<self.items.count {
                    let size = probe.update(items: self.items, selected: selected, maximumWidth: width, animated: false)
                    probe.frame = CGRect(origin: .zero, size: size)
                    let e = probe.geometryEvidence()
                    assert(size.width <= width)
                    assert(e["capsuleHeight"] as? CGFloat == 62)
                    assert(e["settingsDiameter"] as? CGFloat == 62)
                    assert(e["gap"] as? CGFloat == 12)
                    if selected != 2 { assert(e["selectionHeight"] as? CGFloat == 50) }
                    assert(e["gapPassesTouches"] as? Bool == true)
                    assert((e["iconSizes"] as! [[CGFloat]]).allSatisfy { $0 == [22, 22] })
                }
            }
        }
        print("AURAGRAM_GEOMETRY_PASS 36 cases: size, icons, platters, selection and touch passthrough")
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("geometry.json")
        try! JSONSerialization.data(withJSONObject: ["status": "pass", "cases": 36]).write(to: url)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return self.selected == 2 ? 18 : 280 }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = .clear
        if self.selected == 0 {
            let style = AuraGramAppearance.style
            let pinned = indexPath.row < 2
            let height = self.table.rowHeight
            let width = tableView.bounds.width
            let palette = AuraRowStyle(style)
            let first = indexPath.row == 0 || indexPath.row == 2
            let last = indexPath.row == 1 || indexPath.row == tableView.numberOfRows(inSection: 0) - 1
            let plate = UIView(frame: AuraRowStyle.frame(in: CGRect(x: 0, y: 0, width: width, height: height), first: first, last: last))
            plate.backgroundColor = palette.card
            plate.layer.cornerRadius = AuraRowStyle.radius
            plate.layer.maskedCorners = AuraRowStyle.corners(first: first, last: last)
            plate.layer.cornerCurve = .continuous
            cell.contentView.addSubview(plate)
            let avatar = UILabel()
            let diameter = AuraRowStyle.diameter(17)
            let name = self.names[indexPath.row % self.names.count]
            avatar.frame = CGRect(x:AuraRowStyle.avatarInset,y:(height-diameter)/2,width:diameter,height:diameter)
            avatar.layer.cornerRadius = diameter/2
            avatar.clipsToBounds = true
            avatar.textColor = .white
            avatar.backgroundColor = [UIColor.systemBlue,.systemPurple,.systemPink,.systemTeal][indexPath.row % 4]
            avatar.text = String(name.prefix(1))
            avatar.textAlignment = .center
            avatar.font = .systemFont(ofSize:20,weight:.bold)
            cell.contentView.addSubview(avatar)
            let time = UILabel()
            let right = width - AuraRowStyle.avatarInset
            let x = avatar.frame.maxX + AuraRowStyle.textGap
            time.text = ["22:19", "21:59", "20:16", "19:32", "17:51", "14:09", "12:02", "09:56", "Вчера", "Пт"][indexPath.row % 10]
            time.textColor = palette.secondaryText
            time.font = AuraRowStyle.font(12, weight: .medium)
            let tw = ceil(time.intrinsicContentSize.width)
            time.frame = CGRect(x: right - tw, y: 16, width: tw, height: 16)
            cell.contentView.addSubview(time)
            var remaining = right
            if pinned {
                let pin = UIImageView(image: UIImage(systemName: "pin.fill"))
                pin.contentMode = .scaleAspectFit
                pin.tintColor = palette.secondaryText
                pin.frame = CGRect(x: right - 16, y: 39, width: 16, height: 16)
                remaining = pin.frame.minX - 10
                cell.contentView.addSubview(pin)
            } else if indexPath.row.isMultiple(of: 2) {
                let count = UILabel()
                count.text = ["24", "9", "54", "3", "999+"][indexPath.row / 2 % 5]
                count.textAlignment = .center
                count.font = AuraRowStyle.font(12, weight: .semibold)
                let accent = AuraGramAppearance.effectiveAccent
                count.backgroundColor = accent
                count.textColor = AuraRowStyle.contrastingTextColor(for: accent)
                let diameter = max(20, ceil(count.intrinsicContentSize.width) + 10)
                count.frame = CGRect(x: right - diameter, y: height - 34, width: diameter, height: 20)
                count.layer.cornerRadius = 10
                count.clipsToBounds = true
                remaining = count.frame.minX - 10
                cell.contentView.addSubview(count)
            }
            if !last {
                let line = UIView(frame: CGRect(x: x, y: height - 0.5, width: max(0, right - x), height: 0.5))
                line.backgroundColor = palette.separator
                cell.contentView.addSubview(line)
            }
            for i in 0...1 {
                let maxX = i == 0 ? time.frame.minX - 10 : remaining
                let label = UILabel(frame: CGRect(x: x, y: i == 0 ? 14 : 37, width: max(0, maxX - x), height: 20))
                label.font = AuraRowStyle.font(i == 0 ? 16 : 14, weight: i == 0 ? .semibold : .regular)
                label.textColor = i == 0 ? palette.primaryText : palette.secondaryText
                label.text = i == 0 ? name : ["Это лучше", "Фото", "Новая версия готова", "Созвонимся сегодня?", "Посмотри, что получилось с новой темой", "Вышло обновление"][indexPath.row % 6]
                cell.contentView.addSubview(label)
            }
            return cell
        }
        cell.textLabel?.textColor = .white
        cell.textLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        cell.detailTextLabel?.textColor = .lightGray
        cell.detailTextLabel?.font = .systemFont(ofSize: 14)
        cell.imageView?.tintColor = AuraGramAppearance.style.accent
        cell.imageView?.image = UIImage(systemName: self.selected == 2 ? "gearshape.circle.fill" : "person.crop.circle.fill")
        cell.textLabel?.text = self.selected == 2 ? ["Мой профиль", "Настройки мода", "Уведомления", "Конфиденциальность", "Данные и память", "Оформление"][indexPath.row % 6] : "\(self.names[indexPath.row % self.names.count]) \(indexPath.row + 1)"
        cell.detailTextLabel?.text = self.selected == 2 ? "Тестовый фон для проверки таббара" : "Пример сообщения для проверки прокрутки"
        return cell
    }
}
