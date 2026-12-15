// SPDX-License-Identifier: GPL-3.0-only
import UIKit
#if !AURAGRAM_PREVIEW
import AccountContext
import ComponentFlow
import GiftItemComponent
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
#endif

private final class AuraGiftTile: UIView {
    #if !AURAGRAM_PREVIEW
    private let component = ComponentView<Empty>()

    func render(_ context: AccountContext, _ subject: GiftItemComponent.Subject, side: CGFloat, animate: Bool) {
        let data = context.sharedContext.currentPresentationData.with { $0 }
        let _ = self.component.update(transition: .immediate, component: AnyComponent(GiftItemComponent(
            context: context, theme: data.theme, strings: data.strings, subject: subject,
            mode: .grid, cornerRadius: animate ? 22 : 14, allowAnimations: animate && !UIAccessibility.isReduceMotionEnabled
        )), environment: {}, containerSize: CGSize(width: side, height: side))
        if let tile = self.component.view {
            if tile.superview == nil { self.addSubview(tile) }
            tile.frame = CGRect(x: 0, y: 0, width: side, height: side)
            tile.isUserInteractionEnabled = false
        }
    }
    #else
    // Layout tests have no Telegram session or media box.
    func sample(_ symbol: String, _ color: UIColor, _ pattern: String, side: CGFloat) {
        self.subviews.forEach { $0.removeFromSuperview() }
        self.layer.cornerRadius = side / 6
        self.clipsToBounds = true
        self.backgroundColor = color
        for i in 0..<8 {
            let item = UIImageView(image: UIImage(systemName: pattern))
            item.tintColor = .white.withAlphaComponent(0.23)
            let angle = CGFloat(i) * .pi / 4
            item.frame = CGRect(x: side * (0.44 + cos(angle) * 0.39), y: side * (0.44 + sin(angle) * 0.39), width: side * 0.12, height: side * 0.12)
            self.addSubview(item)
        }
        let view = UIImageView(image: UIImage(systemName: symbol))
        view.contentMode = .scaleAspectFit
        view.tintColor = .white
        view.frame = CGRect(x: side * 0.24, y: side * 0.24, width: side * 0.52, height: side * 0.52)
        self.addSubview(view)
    }
    #endif
}

private final class AuraGiftCell: UICollectionViewCell {
    let tile = AuraGiftTile()
    let caption = UILabel()
    override init(frame: CGRect) {
        super.init(frame: frame)
        self.tile.frame = CGRect(x: 3, y: 3, width: 76, height: 76)
        self.tile.isUserInteractionEnabled = false
        self.contentView.addSubview(self.tile)
        self.caption.frame = CGRect(x: 0, y: 82, width: 82, height: 20)
        self.caption.font = .systemFont(ofSize: 12, weight: .medium)
        self.caption.adjustsFontSizeToFitWidth = true
        self.caption.minimumScaleFactor = 0.85
        self.caption.textAlignment = .center
        self.contentView.addSubview(self.caption)
        self.isAccessibilityElement = true
    }
    required init?(coder: NSCoder) { fatalError() }
}

final class AuraGramGiftDesigner: UIStackView, UICollectionViewDataSource, UICollectionViewDelegate {
    private let hero = AuraGiftTile()
    private let caption = UILabel()
    private let summary = UILabel()
    private let message = UILabel()
    private let tabs = UISegmentedControl(items: ["Подарок", "Модель", "Фон", "Узор"])
    private let search = UISearchTextField()
    private let list: UICollectionView
    private var titles: [String: String] = [:]
    private var groups = [[String]](repeating: [], count: 4)
    private var current = [String](repeating: "", count: 4)
    private var filtered: [String] = []
    private var number = ""
    private var original: [String] = []
    private var titleText = ""
    private var sourceNumber = ""
    private(set) var slug = ""
    var setSource: ((String) -> Void)?
    var variants: [String]? {
        let keys = Array(self.current.dropFirst())
        return keys.contains("") || keys == self.original ? nil : keys
    }
    var details: String { self.current.dropFirst().compactMap { self.titles[$0] }.joined(separator: " · ") }

    #if !AURAGRAM_PREVIEW
    private let context: AccountContext
    private let catalog = MetaDisposable()
    private let load = MetaDisposable()
    private let options = MetaDisposable()
    private var gifts: [String: StarGift.Gift] = [:]
    private var attributes: [String: StarGift.UniqueGift.Attribute] = [:]
    private var generation = 0
    private var started = false

    init(context: AccountContext) {
        self.context = context
        self.list = Self.makeList()
        super.init(frame: .zero)
        self.configure()
    }
    deinit { self.updateCatalog.dispose(); self.catalog.dispose(); self.load.dispose(); self.options.dispose() }
    #else
    init() {
        self.list = Self.makeList()
        super.init(frame: .zero)
        self.configure()
    }
    #endif
    required init(coder: NSCoder) { fatalError() }

    private static func makeList() -> UICollectionView {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 82, height: 104)
        layout.minimumLineSpacing = 9
        return UICollectionView(frame: .zero, collectionViewLayout: layout)
    }

    private func configure() {
        self.axis = .vertical
        self.spacing = 10
        let text = UIStackView(arrangedSubviews: [self.caption, self.summary])
        text.axis = .vertical
        text.spacing = 6
        self.caption.font = .preferredFont(forTextStyle: .headline)
        self.caption.numberOfLines = 0
        self.summary.font = .preferredFont(forTextStyle: .subheadline)
        self.summary.textColor = .secondaryLabel
        self.summary.numberOfLines = 0
        let card = UIStackView(arrangedSubviews: [self.hero, text])
        card.spacing = 14
        card.alignment = .center
        card.isLayoutMarginsRelativeArrangement = true
        card.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
        card.backgroundColor = AuraGramThemePalette.current().card
        card.layer.cornerRadius = 24
        self.hero.widthAnchor.constraint(equalToConstant: 128).isActive = true
        self.hero.heightAnchor.constraint(equalToConstant: 128).isActive = true
        self.hero.backgroundColor = .tertiarySystemFill
        self.hero.layer.cornerRadius = 22
        self.addArrangedSubview(card)
        self.tabs.selectedSegmentIndex = 0
        self.tabs.addTarget(self, action: #selector(self.changeTab), for: .valueChanged)
        self.addArrangedSubview(self.tabs)
        self.search.autocorrectionType = .no
        self.search.placeholder = "Поиск по названию"
        self.search.addTarget(self, action: #selector(self.filterList), for: .editingChanged)
        let searchHeight = self.search.heightAnchor.constraint(equalToConstant: 38)
        searchHeight.priority = .defaultHigh
        searchHeight.isActive = true
        self.addArrangedSubview(self.search)
        self.list.backgroundColor = .clear
        self.list.showsHorizontalScrollIndicator = false
        self.list.register(AuraGiftCell.self, forCellWithReuseIdentifier: "choice")
        self.list.dataSource = self
        self.list.delegate = self
        let listHeight = self.list.heightAnchor.constraint(equalToConstant: 106)
        listHeight.priority = .defaultHigh
        listHeight.isActive = true
        self.addArrangedSubview(self.list)
        self.message.font = .preferredFont(forTextStyle: .footnote)
        self.message.textColor = .secondaryLabel
        self.message.numberOfLines = 0
        self.addArrangedSubview(self.message)
        self.refresh()
        self.changeTab()
    }

    func setNumber(_ text: String) {
        self.number = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.caption.text = self.slug.isEmpty ? "Выбери подарок" : "\(self.titleText)\n#\(self.number.isEmpty ? self.sourceNumber : self.number)"
    }

    private func refresh(_ note: String = "") {
        self.setNumber(self.number)
        self.summary.text = self.slug.isEmpty ? "Из коллекции или по ссылке" : self.current.dropFirst().compactMap { self.titles[$0] }.joined(separator: "\n")
        self.message.text = note
        self.message.isHidden = note.isEmpty
        self.hero.subviews.forEach { $0.isHidden = self.slug.isEmpty }
        for i in 1...3 { self.tabs.setEnabled(!self.groups[i].isEmpty && !self.slug.isEmpty, forSegmentAt: i) }
        guard !self.slug.isEmpty else { return }
        self.draw(self.hero, choices: self.current, side: 128, main: true)
    }

    @objc private func changeTab() {
        self.search.text = nil
        self.filterList()
        if let index = self.filtered.firstIndex(of: self.current[self.tabs.selectedSegmentIndex]) {
            self.list.layoutIfNeeded()
            self.list.scrollToItem(at: IndexPath(item: index, section: 0), at: .centeredHorizontally, animated: false)
        }
    }

    @objc private func filterList() {
        let query = self.search.text ?? ""
        let items = self.groups[self.tabs.selectedSegmentIndex]
        self.filtered = items.filter { query.isEmpty || self.titles[$0]?.localizedCaseInsensitiveContains(query) == true }
        self.search.isHidden = items.count < 5
        self.list.isHidden = items.isEmpty
        self.list.reloadData()
        self.list.setContentOffset(.zero, animated: false)
        let empty = UILabel()
        empty.text = "Ничего не найдено"
        empty.textAlignment = .center
        empty.textColor = .secondaryLabel
        self.list.backgroundView = self.filtered.isEmpty ? empty : nil
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { self.filtered.count }
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "choice", for: indexPath) as! AuraGiftCell
        let key = self.filtered[indexPath.item]
        let tab = self.tabs.selectedSegmentIndex
        let selected = self.current[tab] == key
        cell.accessibilityLabel = self.titles[key]
        cell.accessibilityTraits = selected ? [.button, .selected] : .button
        cell.caption.text = self.titles[key]
        cell.caption.textColor = selected ? .systemBlue : .label
        cell.tile.layer.borderWidth = selected ? 3 : 0
        cell.tile.layer.borderColor = UIColor.systemBlue.cgColor
        cell.tile.layer.cornerRadius = 14
        var choices = self.current
        choices[tab] = key
        self.draw(cell.tile, choices: choices, side: 76, main: false)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        self.search.resignFirstResponder()
        let tab = self.tabs.selectedSegmentIndex
        let key = self.filtered[indexPath.item]
        if tab == 0 {
            #if !AURAGRAM_PREVIEW
            self.pick(key)
            #endif
        } else {
            self.current[tab] = key
            self.refresh()
            self.list.reloadData()
        }
    }

    private func draw(_ tile: AuraGiftTile, choices: [String], side: CGFloat, main: Bool) {
        #if !AURAGRAM_PREVIEW
        let subject: GiftItemComponent.Subject
        if !main, self.tabs.selectedSegmentIndex == 0, let gift = self.gifts[choices[0]] {
            subject = .starGift(gift: gift, price: "")
        } else {
            let keys = !main && self.tabs.selectedSegmentIndex == 3 ? [choices[3]] : Array(choices.dropFirst())
            subject = .preview(attributes: keys.compactMap { self.attributes[$0] }, rarity: nil)
        }
        tile.render(self.context, subject, side: side, animate: main)
        #else
        let symbol = ["bear":"teddybear.fill", "cap":"graduationcap.fill", "crown":"crown.fill", "moon":"moon.fill", "heart":"heart.fill"][choices[1]] ?? "gift.fill"
        let color: UIColor = choices[2] == "aqua" ? .systemTeal : .systemIndigo
        tile.sample(symbol, color, choices[3] == "stars" ? "star.fill" : "heart.fill", side: side)
        #endif
    }

    #if !AURAGRAM_PREVIEW
    func start() {
        guard !self.started else { return }
        self.started = true
        let payments = self.context.engine.payments
        self.catalog.set((payments.cachedStarGifts() |> deliverOnMainQueue).start(next: { [weak self] items in
            guard let self else { return }
            self.groups[0].removeAll()
            for item in items ?? [] {
                guard case let .generic(gift) = item, let title = gift.title, !title.isEmpty else { continue }
                let key = String(gift.id)
                self.gifts[key] = gift
                self.titles[key] = title
                self.groups[0].append(key)
            }
            if self.tabs.selectedSegmentIndex == 0 { self.filterList() }
            if self.groups[0].isEmpty && self.slug.isEmpty { self.refresh("Каталог пока пуст. Вставь ссылку на подарок ниже.") }
        }))
        self.updateCatalog.set(payments.keepStarGiftsUpdated().start())
    }
    private let updateCatalog = MetaDisposable()

    func reset(_ note: String = "") {
        self.generation += 1
        self.load.set(nil)
        self.options.set(nil)
        self.slug = ""
        self.attributes.removeAll()
        self.current = ["", "", "", ""]
        for i in 1...3 { self.groups[i].removeAll() }
        self.tabs.selectedSegmentIndex = 0
        self.refresh(note)
        self.changeTab()
    }

    private func pick(_ key: String) {
        guard let gift = self.gifts[key], let title = gift.title else { return }
        self.reset("Загружаем " + title + "…")
        self.setSource?("")
        self.current[0] = key
        self.list.reloadData()
        let ticket = self.generation
        self.load.set((AuraGramCloudGifts.example(account: self.context.account, giftId: gift.id)
        |> timeout(9.0, queue: .mainQueue(), alternate: .single(nil))
        |> deliverOnMainQueue).start(next: { [weak self] example in
            guard let self, self.generation == ticket else { return }
            if let example {
                self.show(example, restore: nil)
            } else {
                let name = title.replacingOccurrences(of: "[^a-zA-Z0-9]", with: "", options: .regularExpression)
                self.lookup(name + "-1", expected: gift.id)
            }
        }))
    }

    func lookup(_ slug: String, restore: [String]? = nil, expected: Int64? = nil) {
        self.reset("Загружаем подарок…")
        let ticket = self.generation
        self.load.set((self.context.engine.payments.getUniqueStarGift(slug: slug)
        |> timeout(12.0, queue: .mainQueue(), alternate: .fail(.generic))
        |> deliverOnMainQueue).start(next: { [weak self] example in
            guard let self, self.generation == ticket else { return }
            if let expected, example.giftId != expected {
                self.reset("Укажи ссылку на экземпляр этой коллекции.")
                return
            }
            self.show(example, restore: restore)
        }, error: { [weak self] _ in
            guard let self, self.generation == ticket else { return }
            self.reset("Подарок не загрузился. Вставь рабочую ссылку и повтори попытку.")
        }))
    }

    private func add(_ items: [StarGift.UniqueGift.Attribute]) {
        for item in items {
            guard let choice = item.auraChoice, self.attributes[choice.key] == nil else { continue }
            let tab = choice.key.hasPrefix("m:") ? 1 : (choice.key.hasPrefix("b:") ? 2 : 3)
            self.groups[tab].append(choice.key)
            self.titles[choice.key] = choice.name
            self.attributes[choice.key] = item
        }
    }

    private func show(_ gift: StarGift.UniqueGift, restore: [String]?) {
        self.slug = gift.slug
        self.titleText = gift.title
        self.sourceNumber = String(gift.number)
        self.setSource?(gift.slug)
        self.add(gift.attributes)
        self.current[0] = String(gift.giftId)
        for i in 1...3 { self.current[i] = self.groups[i].first ?? "" }
        self.original = Array(self.current.dropFirst())
        self.refresh("Загружаем модели, фоны и узоры…")
        self.tabs.selectedSegmentIndex = 1
        self.changeTab()
        let ticket = self.generation
        self.options.set((self.context.engine.payments.getStarGiftUpgradeAttributes(giftId: gift.giftId)
        |> timeout(12.0, queue: .mainQueue(), alternate: .single(nil))
        |> deliverOnMainQueue).start(next: { [weak self] items in
            guard let self, self.generation == ticket else { return }
            self.add(items ?? [])
            var note = self.groups[1].count < 2 ? "Доступен исходный вид. Для повторной загрузки нажми «Показать»." : ""
            if let restore, restore.count == 3, self.current.dropFirst().elementsEqual(self.original) {
                if restore.allSatisfy({ self.attributes[$0] != nil }) {
                    self.current = [String(gift.giftId)] + restore
                } else {
                    note = "Часть сохранённых вариантов недоступна. Сейчас показан оригинал."
                }
            }
            self.refresh(note)
            self.filterList()
        }))
    }
    #else
    func sample() {
        self.groups = [["sample"], ["bear","cap","crown","moon","heart"], ["indigo","aqua"], ["stars","hearts"]]
        self.titles = ["sample":"Toy Bear","bear":"Classic","cap":"Scholar","crown":"Royal","moon":"Moon","heart":"Love","indigo":"Indigo","aqua":"Aqua","stars":"Stars","hearts":"Hearts"]
        self.current = ["sample","bear","indigo","stars"]
        self.titleText = "Toy Bear"
        self.slug = "ToyBear-1234"
        self.setNumber("77")
        self.refresh()
        self.tabs.selectedSegmentIndex = 1
        self.changeTab()
    }
    func sampleChange() {
        self.collectionView(self.list, didSelectItemAt: IndexPath(item: 2, section: 0))
        self.tabs.selectedSegmentIndex = 2
        self.changeTab()
        self.collectionView(self.list, didSelectItemAt: IndexPath(item: 1, section: 0))
        self.setNumber("321")
        precondition(self.current[1] == "crown" && self.current[2] == "aqua")
    }
    #endif
}
