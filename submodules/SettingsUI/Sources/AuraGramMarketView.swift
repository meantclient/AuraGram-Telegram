#if AURAGRAM_LEGACY_MARKET
// SPDX-License-Identifier: GPL-3.0-only
import UIKit
#if !AURAGRAM_PREVIEW
import TelegramPresentationData
#endif

/// Local Aura gift catalogue and resale view, following the native gift-store hierarchy.
final class AuraGramMarketView: UIView {
    var onCollectionChanged: ((String?) -> Void)?
    var collectionTitle: String? { self.collection.flatMap { value in AuraGramMarket.offers.first(where: { $0.collection == value })?.title } }
    func openCatalogue() { self.collection = nil; self.model = nil; self.backdrop = nil; self.pattern = nil; self.search.text = ""; self.build() }
    struct Snapshot {
        var collection: String?
        var model: String?
        var backdrop: String?
        var pattern: String?
        var sort: Int
        var tab: Int
        var query: String?
    }
    var snapshot: Snapshot { Snapshot(collection: self.collection, model: self.model, backdrop: self.backdrop, pattern: self.pattern, sort: self.sort, tab: self.tabs.selectedSegmentIndex, query: self.search.text) }
    private let env: AuraGramSettingsEnvironment
    private let palette: AuraGramThemePalette
    private let username: String
    private let content = UIStackView()
    private let grid = UIStackView()
    private let filters = UIStackView()
    private let search = UISearchTextField()
    private let countLabel = UILabel()
    private let tabs = UISegmentedControl(items: ["Все", "Мои", "Коллекционные"])
    private var collection: String?
    private var model: String?
    private var backdrop: String?
    private var pattern: String?
    private var sort = 0

    init(environment: AuraGramSettingsEnvironment, palette: AuraGramThemePalette, snapshot: Snapshot? = nil) {
        self.env = environment
        self.palette = palette
        self.username = environment.username ?? AuraGramCosmetics.activeUsername
        super.init(frame: .zero)
        if let snapshot {
            self.collection = snapshot.collection; self.model = snapshot.model
            self.backdrop = snapshot.backdrop; self.pattern = snapshot.pattern; self.sort = snapshot.sort
            self.search.text = snapshot.query
        }
        self.content.axis = .vertical
        self.content.spacing = 10
        self.content.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.content)
        NSLayoutConstraint.activate([
            self.content.topAnchor.constraint(equalTo: self.topAnchor),
            self.content.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            self.content.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            self.content.trailingAnchor.constraint(equalTo: self.trailingAnchor)
        ])
        self.grid.axis = .vertical
        self.grid.spacing = 8
        self.filters.axis = .horizontal
        self.filters.spacing = 4
        self.filters.distribution = .fillEqually
        self.search.placeholder = "Найти подарок или коллекцию"
        self.search.textColor = palette.primaryText
        self.search.backgroundColor = palette.card
        self.search.heightAnchor.constraint(equalToConstant: 42).isActive = true
        self.search.addAction(UIAction { [weak self] _ in self?.reloadGrid() }, for: .editingChanged)
        self.tabs.selectedSegmentIndex = snapshot?.tab ?? 0
        self.tabs.addAction(UIAction { [weak self] _ in self?.reloadGrid() }, for: .valueChanged)
        self.countLabel.font = AuraGramUI.font(13, weight: .regular)
        self.countLabel.textColor = palette.secondaryText
        self.build()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func label(_ text: String, size: CGFloat, weight: UIFont.Weight = .regular) -> UILabel {
        let view = AuraGramUI.label(text, size: size, weight: weight, color: self.palette.primaryText, lines: 0, align: .center)
        return view
    }

    private func clear(_ stack: UIStackView) {
        for view in stack.arrangedSubviews { stack.removeArrangedSubview(view); view.removeFromSuperview() }
    }

    private func build() {
        self.clear(self.content)
        if self.collection == nil {
            let avatar = self.label("✦", size: 38, weight: .bold)
            avatar.textColor = self.palette.accent
            self.content.addArrangedSubview(avatar)
            self.content.addArrangedSubview(self.label("Подарить Aura Premium", size: 20, weight: .semibold))
            self.content.addArrangedSubview(self.label("Открой рамки, градиенты и оформление AuraGram для себя или друга.", size: 14))
            let premium = UIStackView()
            premium.axis = .horizontal
            premium.spacing = 8
            premium.distribution = .fillEqually
            for (months, price, emoji) in [(3, 150, "🎁"), (6, 250, "🎀"), (12, 400, "🎊")] {
                let button = AuraGramGiftTile(emoji: emoji, title: "\(months) мес.\nAura Premium", price: "✦ \(price) Аура", number: nil, backdrop: nil, pattern: nil, ribbon: months == 12 ? "−33%" : nil, palette: self.palette)
                button.addAction(UIAction { [weak self] _ in self?.premiumGift(months: months, price: price) }, for: .touchUpInside)
                premium.addArrangedSubview(button)
            }
            self.content.addArrangedSubview(premium)
            self.content.addArrangedSubview(self.label("Отправить подарок", size: 20, weight: .semibold))
            self.content.addArrangedSubview(self.label("Подарки Аура можно хранить в профиле, дарить и выставлять на локальном рынке.", size: 14))
        }
        if self.collection == nil {
            self.content.addArrangedSubview(self.tabs)
        } else {
            self.content.addArrangedSubview(self.search)
            self.content.addArrangedSubview(self.countLabel)
            self.content.addArrangedSubview(self.filters)
        }
        self.content.addArrangedSubview(self.grid)
        self.updateFilters()
        self.reloadGrid()
        self.onCollectionChanged?(self.collectionTitle)
    }

    private func filterButton(title: String, values: [String], selected: String?, action: @escaping (String?) -> Void) -> UIButton {
        let button = UIButton(type: .system)
        button.titleLabel?.font = AuraGramUI.font(12, weight: .semibold)
        button.setTitle((selected ?? title) + " ⌄", for: .normal)
        button.setTitleColor(selected == nil ? self.palette.primaryText : self.palette.accent, for: .normal)
        button.heightAnchor.constraint(equalToConstant: 36).isActive = true
        var actions = [UIAction(title: "Все", state: selected == nil ? .on : .off) { _ in action(nil) }]
        actions += values.map { value in UIAction(title: value, state: value == selected ? .on : .off) { _ in action(value) } }
        button.menu = UIMenu(children: actions)
        button.showsMenuAsPrimaryAction = true
        return button
    }

    private func updateFilters() {
        self.clear(self.filters)
        let sortButton = UIButton(type: .system)
        sortButton.titleLabel?.font = AuraGramUI.font(12, weight: .semibold)
        sortButton.setTitle(["Цена ↑", "Цена ↓", "Номер", "Новые"][self.sort], for: .normal)
        sortButton.menu = UIMenu(children: ["Сначала дешевле", "Сначала дороже", "По номеру", "Сначала новые"].enumerated().map { index, text in
            UIAction(title: text, state: self.sort == index ? .on : .off) { [weak self] _ in
                self?.sort = index; self?.updateFilters(); self?.reloadGrid()
            }
        })
        sortButton.showsMenuAsPrimaryAction = true
        self.filters.addArrangedSubview(sortButton)
        self.filters.addArrangedSubview(self.filterButton(title: "Модель", values: ["Original", "Gold", "Neon"], selected: self.model) { [weak self] value in self?.model = value; self?.updateFilters(); self?.reloadGrid() })
        self.filters.addArrangedSubview(self.filterButton(title: "Фон", values: ["Aurora", "Golden", "Midnight"], selected: self.backdrop) { [weak self] value in self?.backdrop = value; self?.updateFilters(); self?.reloadGrid() })
        self.filters.addArrangedSubview(self.filterButton(title: "Узор", values: ["Diamonds", "Stars", "Sparkles"], selected: self.pattern) { [weak self] value in self?.pattern = value; self?.updateFilters(); self?.reloadGrid() })
    }

    private struct Item {
        let offer: AuraGramMarketOffer
        let nft: AuraGramVisualNFT?
        let listing: AuraGramMarketListing?
        var price: Int { self.listing?.price ?? self.offer.price }
    }

    private func items() -> [Item] {
        let wallet = AuraGramMarket.wallet(for: self.username)
        let listings = AuraGramMarket.listings()
        var items: [Item] = []
        if self.tabs.selectedSegmentIndex == 1 && self.collection == nil {
            for nft in wallet.ownedNFTs.values {
                if let offer = AuraGramMarket.offer(for: nft) {
                    items.append(Item(offer: offer, nft: nft, listing: listings.first(where: { $0.nft.id == nft.id })))
                }
            }
        } else {
            let offers = AuraGramMarket.offers.filter { !$0.premium && (self.collection == nil ? (!$0.id.contains(":") && (self.tabs.selectedSegmentIndex != 2 || $0.collectible)) : $0.collection == self.collection) }
            items = offers.map { Item(offer: $0, nft: wallet.ownedNFTs[$0.id], listing: nil) }
            if let collection = self.collection {
                items += listings.compactMap { listing in
                    guard let offer = AuraGramMarket.offers.first(where: { $0.id == listing.offerId }), offer.collection == collection else { return nil }
                    return Item(offer: offer, nft: listing.nft, listing: listing)
                }
            }
        }
        let query = self.search.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        items = items.filter { item in
            (query.isEmpty || item.offer.title.localizedCaseInsensitiveContains(query) || String(item.nft?.number ?? 0).contains(query)) &&
            (self.model == nil || self.model == item.offer.model) &&
            (self.backdrop == nil || self.backdrop == item.offer.backdrop) &&
            (self.pattern == nil || self.pattern == item.offer.pattern)
        }
        items.sort {
            if self.sort == 1 { return $0.price > $1.price }
            if self.sort == 2 { return ($0.nft?.number ?? 0) < ($1.nft?.number ?? 0) }
            if self.sort == 3 { return ($0.listing?.date ?? 0) > ($1.listing?.date ?? 0) }
            return $0.price < $1.price
        }
        return items
    }

    private func reloadGrid() {
        self.clear(self.grid)
        let items = self.items()
        let name = self.collection.flatMap { id in AuraGramMarket.offers.first(where: { $0.collection == id })?.title }
        self.countLabel.text = (name.map { $0 + " · " } ?? "") + "\(items.count) " + (self.collection == nil ? "подарков" : "предложений")
        if items.isEmpty {
            self.grid.addArrangedSubview(self.label(self.tabs.selectedSegmentIndex == 1 ? "Пока нет подарков. Купи подарок в каталоге или активируй промокод Аура." : "Ничего не найдено. Измени фильтры.", size: 15))
            return
        }
        var row: UIStackView?
        for (index, item) in items.enumerated() {
            if index % 3 == 0 {
                let next = UIStackView()
                next.axis = .horizontal; next.spacing = 8; next.distribution = .fillEqually
                self.grid.addArrangedSubview(next); row = next
            }
            let isVariant = self.collection != nil || self.tabs.selectedSegmentIndex == 1
            let owned = item.nft != nil && AuraGramMarket.wallet(for: self.username).ownedNFTs.values.contains(where: { $0.id == item.nft?.id })
            let price = owned && item.listing == nil ? "В профиле" : "✦ \(item.price)"
            let tile = AuraGramGiftTile(emoji: item.offer.emoji, title: isVariant ? item.offer.model : nil, price: price, number: item.nft.map { "#\($0.number)" }, backdrop: isVariant ? item.offer.backdropHex : nil, pattern: isVariant ? item.offer.pattern : nil, ribbon: !isVariant && item.offer.collectible ? "Маркет" : (item.listing != nil ? "Продажа" : nil), palette: self.palette)
            tile.accessibilityLabel = item.offer.title + ", " + price + " Аура"
            tile.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.endEditing(true)
                if !isVariant && item.offer.collectible { self.collection = item.offer.collection; self.build() }
                else { self.presentItem(item) }
            }, for: .touchUpInside)
            row?.addArrangedSubview(tile)
        }
        if items.count % 3 != 0 { for _ in 0..<(3 - items.count % 3) { row?.addArrangedSubview(UIView()) } }
    }

    private func presentItem(_ item: Item) {
        let wallet = AuraGramMarket.wallet(for: self.username)
        let owned = item.nft.map { nft in wallet.ownedNFTs.values.contains(where: { $0.id == nft.id }) } ?? false
        let body = UIStackView()
        body.axis = .vertical; body.spacing = 12
        body.addArrangedSubview(AuraGramGiftTile(emoji: item.offer.emoji, title: item.offer.title, price: "✦ \(item.price) Аура", number: item.nft.map { "#\($0.number)" }, backdrop: item.offer.backdropHex, pattern: item.offer.pattern, ribbon: nil, palette: self.palette))
        body.addArrangedSubview(self.label("Модель: \(item.offer.model)\nФон: \(item.offer.backdrop)\nУзор: \(item.offer.pattern)\nВладелец: \(item.listing.map { "@" + $0.seller } ?? (owned ? "ты" : "Аура"))", size: 14))
        typealias Action = (title: String, isPrimary: Bool, isDestructive: Bool, handler: (() -> Void)?)
        var actions: [Action] = []
        if owned, let nft = item.nft {
            actions.append(("Надеть в профиле", true, false, {
                AuraGramCosmetics.updateProfile(for: self.username) { $0.activeNFTId = nft.id }
            }))
            actions.append(("Выставить на продажу", false, false, { [weak self] in self?.sell(nft: nft, price: item.price) }))
            actions.append(("Подарить", false, false, { [weak self] in self?.transfer(nft: nft) }))
            if let listing = item.listing {
                actions.append(("Снять с продажи", false, false, { [weak self] in self?.perform { try AuraGramMarket.unlist(listing.id, by: self?.username ?? "") } }))
            }
        } else {
            actions.append(("Купить за \(item.price) Аура", true, false, { [weak self] in
                guard let self else { return }
                self.perform {
                    if let listing = item.listing { try AuraGramMarket.buyListing(listing.id, for: self.username) }
                    else { try AuraGramMarket.purchase(item.offer.id, for: self.username) }
                }
            }))
        }
        actions.append(("Закрыть", false, false, nil))
        self.env.onPresent(AuraGramModalAlertController(title: item.offer.title, message: "Коллекционный подарок Аура · локальный предмет", bodyView: body, actions: actions))
    }

    private func perform(_ action: () throws -> Void) {
        do { try action(); self.reloadGrid() }
        catch { self.env.onPresent(AuraGramModalAlertController(title: "Аура", message: error.localizedDescription, actions: [("Понятно", true, false, nil)])) }
    }

    private func sell(nft: AuraGramVisualNFT, price: Int) {
        let alert = UIAlertController(title: "Продать \(nft.name)", message: "Укажи цену в Аура. Объявление доступно локальным профилям на этом устройстве.", preferredStyle: .alert)
        alert.addTextField { field in field.keyboardType = .numberPad; field.text = "\(price)" }
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        alert.addAction(UIAlertAction(title: "Выставить", style: .default) { [weak self, weak alert] _ in
            guard let self else { return }
            self.perform { try AuraGramMarket.list(nftId: nft.id, price: Int(alert?.textFields?.first?.text ?? "") ?? 0, by: self.username) }
        })
        self.env.onPresent(alert)
    }

    private func transfer(nft: AuraGramVisualNFT) {
        let alert = UIAlertController(title: "Подарить \(nft.name)", message: "Укажи локальный профиль получателя. Между устройствами подарки пока не передаются.", preferredStyle: .alert)
        alert.addTextField { field in field.placeholder = "@username"; field.autocapitalizationType = .none; field.autocorrectionType = .no }
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        alert.addAction(UIAlertAction(title: "Подарить", style: .default) { [weak self, weak alert] _ in
            guard let self else { return }
            self.perform { try AuraGramMarket.transfer(nftId: nft.id, to: alert?.textFields?.first?.text ?? "", by: self.username) }
        })
        self.env.onPresent(alert)
    }

    private func premiumGift(months: Int, price: Int) {
        let alert = UIAlertController(title: "Aura Premium · \(months) мес.", message: "\(price) Аура. Укажи локальный профиль получателя. Открывает оформление AuraGram.", preferredStyle: .alert)
        alert.addTextField { field in field.text = "@" + self.username; field.autocapitalizationType = .none; field.autocorrectionType = .no }
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        alert.addAction(UIAlertAction(title: "Подарить за \(price) Аура", style: .default) { [weak self, weak alert] _ in
            guard let self else { return }
            self.perform { try AuraGramMarket.giftPremium(months: months, to: alert?.textFields?.first?.text ?? "", by: self.username) }
        })
        self.env.onPresent(alert)
    }

    #if AURAGRAM_PREVIEW
    func previewCollection(_ value: String) { self.collection = value; self.build() }
    func previewVerifyFilters() {
        self.model = "Neon"; self.backdrop = "Golden"; self.pattern = "Stars"
        precondition(self.items().count == 1)
        self.search.text = "missing-gift-xyz"
        precondition(self.items().isEmpty)
        self.search.text = ""; self.updateFilters(); self.reloadGrid()
    }
    func previewDetail() { if let item = self.items().first { self.presentItem(item) } }
    #endif
}

private final class AuraGramGiftTile: UIButton {
    private let art = UILabel()
    private let caption = UILabel()
    private let priceLabel = UILabel()
    private let corner = UILabel()
    private let gradient = CAGradientLayer()
    private var patterns: [UILabel] = []

    init(emoji: String, title: String?, price: String, number: String?, backdrop: String?, pattern: String?, ribbon: String?, palette: AuraGramThemePalette) {
        super.init(frame: .zero)
        self.layer.cornerRadius = 14; self.clipsToBounds = true
        self.backgroundColor = UIColor(red: 0.075, green: 0.11, blue: 0.145, alpha: 1)
        self.heightAnchor.constraint(equalToConstant: 168).isActive = true
        if let backdrop, let color = AuraGramAppearance.color(fromHex: backdrop) {
            self.gradient.colors = [color.withAlphaComponent(0.85).cgColor, color.cgColor]
            self.layer.addSublayer(self.gradient)
        }
        if let pattern {
            for _ in 0..<12 {
                let view = UILabel()
                view.text = pattern == "Stars" ? "✦" : (pattern == "Sparkles" ? "✧" : "◆")
                view.font = .systemFont(ofSize: 15); view.textColor = .black.withAlphaComponent(0.13)
                self.addSubview(view); self.patterns.append(view)
            }
        }
        self.art.text = emoji; self.art.font = .systemFont(ofSize: 54); self.art.textAlignment = .center
        self.caption.text = title; self.caption.font = AuraGramUI.font(11, weight: .semibold)
        self.caption.textColor = .white; self.caption.textAlignment = .center; self.caption.numberOfLines = 2
        self.priceLabel.text = price; self.priceLabel.font = AuraGramUI.font(12, weight: .semibold)
        self.priceLabel.textColor = UIColor(red: 1, green: 0.79, blue: 0.28, alpha: 1)
        self.priceLabel.textAlignment = .center; self.priceLabel.backgroundColor = UIColor.black.withAlphaComponent(0.19)
        self.priceLabel.layer.cornerRadius = 12; self.priceLabel.clipsToBounds = true
        self.priceLabel.adjustsFontSizeToFitWidth = true; self.priceLabel.minimumScaleFactor = 0.75
        self.corner.text = ribbon ?? number
        self.corner.font = AuraGramUI.font(10, weight: .semibold); self.corner.textAlignment = .center
        self.corner.textColor = ribbon == nil ? .white : UIColor(red: 0.06, green: 0.15, blue: 0.22, alpha: 1)
        self.corner.backgroundColor = ribbon == nil ? UIColor.black.withAlphaComponent(0.15) : UIColor(red: 0.34, green: 0.68, blue: 0.96, alpha: 1)
        self.corner.isHidden = ribbon == nil && number == nil
        for view in [self.art, self.caption, self.priceLabel, self.corner] { view.isUserInteractionEnabled = false; self.addSubview(view) }
        self.isAccessibilityElement = true
        self.accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layoutSubviews() {
        super.layoutSubviews()
        self.gradient.frame = self.bounds
        let width = self.bounds.width
        for (i, view) in self.patterns.enumerated() { view.frame = CGRect(x: CGFloat(i % 3) * width / 3 + 9, y: CGFloat(i / 3) * 40 + 7, width: 20, height: 20) }
        self.art.frame = CGRect(x: 0, y: 25, width: width, height: 68)
        self.caption.frame = CGRect(x: 4, y: 96, width: width - 8, height: 30)
        self.priceLabel.frame = CGRect(x: 8, y: 132, width: width - 16, height: 26)
        self.corner.bounds = CGRect(x: 0, y: 0, width: 88, height: 19)
        self.corner.center = CGPoint(x: width - 18, y: 18)
        self.corner.transform = CGAffineTransform(rotationAngle: .pi / 4)
    }
}
#endif
