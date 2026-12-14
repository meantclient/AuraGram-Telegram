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
        self.table.rowHeight = 66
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
        self.heading.frame = CGRect(x: 22, y: 28, width: self.view.bounds.width - 44, height: 44)
        self.note.frame = CGRect(x: 22, y: 78, width: self.view.bounds.width - 44, height: 20)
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
        self.table.backgroundColor = self.view.backgroundColor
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
            let side = AuraRowStyle.outerInset
            let plate = UIView(frame:CGRect(x:side,y:1,width:width - 2 * side,height:height - 2))
            plate.backgroundColor = AuraRowStyle.fill(style,pinned:pinned)
            plate.layer.cornerRadius = AuraRowStyle.radius(style)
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
            time.text = "22:19"
            time.textColor = .white
            time.font = .systemFont(ofSize:12,weight:.bold)
            time.backgroundColor = UIColor(white:1,alpha:0.14)
            time.textAlignment = .center
            let tw = ceil(time.intrinsicContentSize.width) + 2 * AuraRowStyle.timePadding
            time.frame = CGRect(x:width-20-tw,y:10,width:tw,height:20)
            time.layer.cornerRadius = 10
            time.clipsToBounds = true
            cell.contentView.addSubview(time)
            let trailing = UILabel(frame:time.frame.offsetBy(dx:0,dy:24))
            trailing.textAlignment = .right
            trailing.text = pinned ? "⚑" : (indexPath.row % 2 == 0 ? " 54 " : "")
            trailing.textColor = .white
            trailing.font = .systemFont(ofSize:13,weight:.bold)
            cell.contentView.addSubview(trailing)
            for i in 0...1 {
                let x = avatar.frame.maxX + 12
                let label = UILabel(frame:CGRect(x:x,y:i == 0 ? 9 : 32,width:max(0,time.frame.minX-x-12),height:21))
                label.font = .systemFont(ofSize:i == 0 ? 16 : 14,weight:i == 0 ? .bold : .medium)
                label.textColor = i == 0 ? .white : UIColor(white:0.91,alpha:1)
                label.text = i == 0 ? name : ["Это лучше","Фото","Новая версия готова","Созвонимся сегодня?"][indexPath.row % 4]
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
