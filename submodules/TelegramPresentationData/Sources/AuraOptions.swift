// SPDX-License-Identifier: GPL-3.0-only
import UIKit
import CoreText
import ImageIO

public enum AuraOptions {
    // Display state only. Never used for entitlements, wallet or purchase authorization.
    public static func visualPremium(_ account: Int64) -> Bool {
        UserDefaults.standard.bool(forKey: "auragram.visualPremium.\(account)")
    }
    public static func setVisualPremium(_ account: Int64, _ value: Bool) {
        UserDefaults.standard.set(value, forKey: "auragram.visualPremium.\(account)")
    }
    public static func visualStatusFileId(_ account: Int64) -> Int64? {
        guard account > 0, visualPremium(account) else { return nil }
        return (UserDefaults.standard.object(forKey: "auragram.visualStatus.\(account)") as? NSNumber)?.int64Value
    }

    public static func selectVisualStatus(_ account: Int64, fileId: Int64?) {
        guard account > 0, visualPremium(account) else { return }
        let key = "auragram.visualStatus.\(account)"
        if let fileId, fileId != 0, fileId != visualStatusFileId(account) {
            UserDefaults.standard.set(NSNumber(value: fileId), forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
        NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil)
    }

    public static func displayValues(_ account: Int64, _ field: String) -> [String] {
        UserDefaults.standard.stringArray(forKey: "auragram.visual.\(account).\(field)") ?? []
    }

    @discardableResult public static func saveDisplay(_ account: Int64, _ field: String, _ input: String) -> Bool {
        guard ["phone","aliases","collectibles"].contains(field), input.utf8.count <= 512 else { return false }
        let raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
        var values: [String] = []
        if field == "phone" {
            if !raw.isEmpty {
                let phone = raw.filter { !$0.isWhitespace && !"-()".contains($0) }
                guard phone.range(of: #"^\+?[0-9]{5,15}$"#, options: .regularExpression) != nil else { return false }
                values = [phone.hasPrefix("+") ? phone : "+" + phone]
            }
        } else {
            var seen = Set<String>()
            for token in raw.split(whereSeparator: { $0 == "," || $0.isWhitespace }) {
                let value = token.hasPrefix("@") ? String(token.dropFirst()) : String(token)
                guard value.range(of: #"^[a-zA-Z0-9_]{1,32}$"#, options: .regularExpression) != nil else { return false }
                if seen.insert(value.lowercased()).inserted { values.append("@" + value) }
            }
            guard (raw.isEmpty || !values.isEmpty), values.count <= 8 else { return false }
        }
        UserDefaults.standard.set(values, forKey: "auragram.visual.\(account).\(field)")
        NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil)
        return true
    }

    public static var markVisuals: Bool { !AuraGramAppearance.modBool("hideAuraPrefix") }
    public static func choice(_ name: String) -> Int {
        let key = "auragram.choice." + name
        if name == "dockOrder", UserDefaults.standard.object(forKey: key) == nil { return AuraGramAppearance.chatsFirstTab ? 2 : 0 }
        if name == "enter", UserDefaults.standard.object(forKey: key) == nil { return 2 }
        return UserDefaults.standard.integer(forKey: key)
    }
    public static func set(_ name: String, _ option: Int) {
        UserDefaults.standard.set(option, forKey: "auragram.choice." + name)
        // The active control owns its transition. Rebuilding the entire page here
        // destroys its slider and preview before the first frame is displayed.
        NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil,
            userInfo: [AuraGramAppearance.toggleChangeKey: name != "glassTone"])
    }
    public static var motion: Bool { AuraGramAppearance.animationsEnabled && !UIAccessibility.isReduceMotionEnabled }
    // Arrival is delivered by the list once, independently of history/statistics sampling.
    @discardableResult
    public static func animateMessage(_ layer: CALayer, incoming: Bool, preview: Bool = false) -> Bool {
        guard preview || AuraGramAppearance.customChats else { return false }
        let selected = choice("enter")
        let mode = preview && selected == 0 ? 3 : selected
        guard (1...3).contains(mode), motion else { return false }
        let rise = mode == 3
        let spring = mode == 2
        let duration = spring ? 0.39 : (rise ? 0.33 : 0.27)
        let distance: CGFloat = rise ? 24 : (incoming ? -22 : 22)
        let slide = CAKeyframeAnimation(keyPath: rise ? "position.y" : "position.x")
        slide.isAdditive = true
        slide.values = spring ? [distance, -distance * 0.095, distance * 0.026, 0] : [distance * 0.6, 0]
        if spring { slide.keyTimes = [0, 0.54, 0.8, 1] }
        slide.duration = duration
        slide.timingFunction = CAMediaTimingFunction(name: .easeOut)
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.12
        fade.toValue = layer.opacity
        fade.duration = 0.16
        let group = CAAnimationGroup()
        var parts: [CAAnimation] = [slide, fade]
        if spring && layer.bounds.height < 210 {
            let pop = CAKeyframeAnimation(keyPath: "transform.scale")
            pop.isAdditive = true
            pop.values = [-0.08, 0.017, -0.003, 0]
            pop.keyTimes = [0, 0.5, 0.78, 1]
            pop.duration = duration
            parts.append(pop)
        }
        group.animations = parts
        group.duration = duration
        layer.add(group, forKey: "aura.message")
        return true
    }

    public static func setGradient(_ index: Int, _ color: UInt32) {
        guard (0...1).contains(index) else { return }
        UserDefaults.standard.set(Int(color & 0xFFFFFF), forKey: "auragram.gradient.\(index)")
        NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil)
    }

    public static var bubbleColors: [UInt32] {
        let accent = AuraGramAppearance.effectiveAccentUInt32
        switch choice("bubbles") {
        case 1:
            return [accent, 0x6454CC].enumerated().map { index, fallback in
                (UserDefaults.standard.object(forKey: "auragram.gradient.\(index)") as? NSNumber)?.uint32Value ?? fallback
            }
        case 2: return [0x263855, 0x1F2A46]
        case 3: return [0x087675, 0x075488]
        default: return AuraGramAppearance.style == .nothing ? [0x1C1C1F, 0x161618] : [accent, accent]
        }
    }

    public static var wallColors: [UInt32] {
        switch choice("wall") {
        case 1: return [0x152B4A, 0x0C434A, 0x24316C, 0x111526]
        case 2: return [0x522840, 0x422A62, 0x1B234B, 0x182446]
        case 3: return [0x1D2330, 0x393B48, 0x27232F, 0x10141C]
        case 0 where AuraGramAppearance.style == .material3: return [0x182338]
        default: return [AuraGramAppearance.style == .nothing ? 0x000000 : 0x0D111A]
        }
    }

    public static let captureChanged = Notification.Name("AuraGram.captureChanged")
    public static var captured = false
    public static var hideNumber: Bool { (captured && AuraGramAppearance.modBool("hidePhone")) }

    public static func messageFontKey(_ account: Int64, _ chat: Int64) -> String {
        "auragram.font.\(account).\(chat)"
    }

    private static let reactionPalette: NSCache<NSString, UIColor> = {
        let cache = NSCache<NSString, UIColor>()
        cache.countLimit = 160
        return cache
    }()

    // Sample a small glyph once. Weight saturated pixels to keep highlights from washing out the halo.
    public static func reactionColor(_ glyph: String) -> UIColor {
        if let color = reactionPalette.object(forKey: glyph as NSString) { return color }
        var pixels = [UInt8](repeating: 0, count: 32 * 32 * 4)
        pixels.withUnsafeMutableBytes { bytes in
            guard let cg = CGContext(data: bytes.baseAddress, width: 32, height: 32, bitsPerComponent: 8,
                bytesPerRow: 128, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else { return }
            cg.translateBy(x: 0, y: 32)
            cg.scaleBy(x: 1, y: -1)
            UIGraphicsPushContext(cg)
            defer { UIGraphicsPopContext() }
            (glyph as NSString).draw(at: CGPoint(x: 1,y: 0), withAttributes: [.font: UIFont.systemFont(ofSize: 26)])
        }
        var r = 0.0, g = 0.0, b = 0.0, sum = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) where pixels[i+3] > 170 {
            let red = Double(pixels[i]), green = Double(pixels[i+1]), blue = Double(pixels[i+2])
            let peak = max(red, green, blue)
            let weight = peak * (35 + peak - min(red, green, blue))
            r += red * weight
            g += green * weight
            b += blue * weight
            sum += weight
        }
        guard sum > 0 else { return AuraGramAppearance.effectiveAccent }
        let norm = max(r,g,b,1)
        let color = UIColor(red: CGFloat(r/norm), green: CGFloat(g/norm), blue: CGFloat(b/norm), alpha: 1)
        reactionPalette.setObject(color, forKey: glyph as NSString)
        return color
    }

    public static func reactionHalo(_ layer: CALayer, glyph: String?, pill: CGRect? = nil) {
        let name = "auragram.reaction.halo"
        let old = layer.sublayers?.first { $0.name == name }
        guard let glyph, AuraGramAppearance.modBool("emojiGlow"), !UIAccessibility.isReduceTransparencyEnabled else {
            old?.removeFromSuperlayer()
            return
        }
        let color = reactionColor(glyph)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let glow = old ?? CALayer()
        glow.name = name
        glow.shadowColor = color.cgColor
        glow.shadowOffset = .zero
        glow.shadowRadius = pill == nil ? 7 : 9
        glow.shadowOpacity = pill == nil ? 0.62 : 0.82
        glow.backgroundColor = color.withAlphaComponent(pill == nil ? 0.10 : 0.34).cgColor
        let box = pill ?? layer.bounds
        glow.frame = box.insetBy(dx: 2, dy: 2)
        glow.cornerRadius = min(glow.bounds.height,glow.bounds.width) * 0.5
        glow.shadowPath = UIBezierPath(roundedRect: glow.bounds, cornerRadius: glow.cornerRadius).cgPath
        if old == nil { layer.insertSublayer(glow, at: 0) }
    }

    public static func emojiGlow(_ layer: CALayer, active: Bool) {
        if active && AuraGramAppearance.modBool("emojiGlow") {
            layer.shadowColor = UIColor(red: 1, green: 0.77, blue: 0.42, alpha: 1).cgColor
            layer.shadowRadius = 4
            layer.shadowOffset = .zero
            layer.shadowOpacity = 0.38
        } else if layer.shadowOpacity == 0.38 {
            layer.shadowOpacity = 0
        }
    }

    public static func glass(_ target: UIView, radius: CGFloat) {
        guard AuraGramAppearance.style == .liquidGlass, !UIAccessibility.isReduceTransparencyEnabled else { return }
        let effect: UIVisualEffect
        let tone = choice("glassTone")
        if #available(iOS 26.0, *) { effect = UIGlassEffect(style: tone == 1 ? .clear : .regular) }
        else { effect = UIBlurEffect(style: tone == 1 ? .systemUltraThinMaterialDark : .systemThinMaterialDark) }
        let layer = UIVisualEffectView(effect: effect)
        if tone == 2 { layer.contentView.backgroundColor = UIColor.black.withAlphaComponent(0.35) }
        layer.overrideUserInterfaceStyle = .dark
        layer.isUserInteractionEnabled = false
        layer.frame = target.bounds
        layer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        layer.layer.cornerCurve = .continuous
        layer.layer.cornerRadius = radius
        layer.clipsToBounds = true
        target.insertSubview(layer, at: 0)
    }
    public static let wallChanged = Notification.Name("AuraGramVideoWallChanged")
    public static func videoWallURL(_ account: Int64) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("wall-\(account).mov")
    }
    public static func wallShade(_ account: Int64) -> Float {
        let value = UserDefaults.standard.float(forKey: "aura.wall.dim.\(account)")
        return (0.15...0.85).contains(value) ? value : 0.45
    }

    public static func soundURL(_ key:String) -> URL {
        let file = key == "inSound" ? "aura-incoming.audio" : "aura-outgoing.audio"
        return FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent(file)
    }
    public static func bannerURL(account: Int64) -> URL {
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("aura-\(account).gif")
    }
    // Downsample before decoding. Limit total pixel count on slow devices.
    public static func gif(_ data: Data, animate: Bool) -> UIImage? {
        guard data.count <= 6_000_000, data.prefix(3) == Data("GIF".utf8),
              let src = CGImageSourceCreateWithData(data as CFData,nil) else { return nil }
        let count = CGImageSourceGetCount(src)
        guard count > 0 else { return nil }
        var frames: [UIImage] = []
        var seconds = 0.0
        let step = animate ? max(1, (count + 29) / 30) : count
        let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true, kCGImageSourceThumbnailMaxPixelSize:480, kCGImageSourceShouldCacheImmediately:true]
        for index in stride(from: 0, to: count, by: step) {
            guard let cg = CGImageSourceCreateThumbnailAtIndex(src,index,options as CFDictionary) else { continue }
            let properties = CGImageSourceCopyPropertiesAtIndex(src,index,nil) as? [CFString:Any]
            let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString:Any]
            seconds += max(0.04, gif?[kCGImagePropertyGIFDelayTime] as? Double ?? 0.1) * Double(step)
            frames.append(UIImage(cgImage: cg))
        }
        guard frames.count > 1 else { return frames.first }
        return UIImage.animatedImage(with: frames, duration: seconds)
    }
}

public final class AuraProfileBadges: UIView {
    private var lastKey = ""
    private var measuredWidth: CGFloat = 0

    public func configure(selected: String?, issued: [String], premium: Bool, available: CGFloat) -> CGFloat {
        let slots = max(0, Int(available / 28))
        let hidePrefix = !AuraOptions.markVisuals
        let key = "\(selected ?? "")|\(issued.joined(separator: ","))|\(premium)|\(hidePrefix)|\(slots)"
        if key == lastKey { return measuredWidth }
        lastKey = key
        for child in subviews { child.removeFromSuperview() }
        var entries: [AuraGramBadgeInfo] = []
        if premium {
            entries.append(AuraGramBadgeInfo(id: "aura.star", title: hidePrefix ? "Premium" : "Aura Premium",
                subtitle: "", details: "Значок профиля. Подписка Telegram оформляется отдельно.",
                iconName: "star.fill", colorHex: "#AA7CFF"))
        }
        for id in [selected].compactMap({ $0 }) + issued {
            if let badge = AuraGramCosmetics.badges.first(where: { $0.id == id }), !entries.contains(badge) {
                entries.append(badge)
            }
        }
        let count = min(slots, entries.count)
        isHidden = count == 0
        for i in 0..<count {
            let item = entries[i]
            let button = UIButton(type: .system)
            let more = i == count - 1 && count < entries.count
            let symbol = more ? "ellipsis.circle.fill" : item.iconName
            let config = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
            button.frame = CGRect(x: CGFloat(i) * 28, y: 0, width: 28, height: 38)
            button.tintColor = more ? .systemBlue : AuraGramAppearance.color(fromHex: item.colorHex) ?? .systemBlue
            button.setImage(UIImage(systemName: symbol, withConfiguration: config) ?? UIImage(systemName: "seal.fill"), for: .normal)
            button.accessibilityLabel = more ? "Другие бейджи" : item.title
            if more {
                let remaining = Array(entries.dropFirst(i))
                button.accessibilityIdentifier = "aura.badges.more"
                button.addAction(UIAction { [weak self] _ in
                    guard let self else { return }
                    let dialog = AuraDialog(title: "Бейджи")
                    for badge in remaining {
                        dialog.addAction(AuraDialogAction(title: badge.title, style: .secondary) { [weak self] _ in
                            self?.showBadge(badge)
                        })
                    }
                    dialog.addAction(AuraDialogAction(title: "Закрыть", style: .cancel))
                    AuraDialog.show(dialog, from: self.window?.rootViewController)
                }, for: .touchUpInside)
            } else {
                button.addAction(UIAction { [weak self] _ in self?.showBadge(item) }, for: .touchUpInside)
            }
            addSubview(button)
        }
        measuredWidth = CGFloat(count) * 28
        return measuredWidth
    }

    private func showBadge(_ badge: AuraGramBadgeInfo) {
        var host = window?.rootViewController
        while let child = host?.presentedViewController { host = child }
        host?.present(AuraEmblemSheet(badge.title, badge.details, badge.iconName,
            AuraGramAppearance.color(fromHex: badge.colorHex) ?? .systemBlue), animated: AuraOptions.motion)
    }
}

public final class AuraEmblemSheet: UIViewController {
    private let heading: String
    private let info: String
    private let icon: String
    private let tint: UIColor
    public init(_ title: String, _ detail: String, _ icon: String, _ tint: UIColor) {
        self.heading = title
        self.info = detail
        self.icon = icon
        self.tint = tint
        super.init(nibName: nil, bundle: nil)
        self.modalPresentationStyle = .overFullScreen
        self.modalTransitionStyle = .crossDissolve
    }
    required init?(coder: NSCoder) { fatalError() }
    public override func viewDidLoad() {
        super.viewDidLoad()
        self.view.backgroundColor = UIColor.black.withAlphaComponent(0.64)
        let canvas = UIScrollView()
        canvas.translatesAutoresizingMaskIntoConstraints = false
        self.view.addSubview(canvas)
        let body = UIView()
        body.translatesAutoresizingMaskIntoConstraints = false
        canvas.addSubview(body)
        let card = UIStackView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.axis = .vertical
        card.spacing = 14
        card.backgroundColor = UIColor(red:0.14,green:0.16,blue:0.20,alpha:1)
        card.layer.cornerRadius = 30
        card.isLayoutMarginsRelativeArrangement = true
        card.directionalLayoutMargins = NSDirectionalEdgeInsets(top:24, leading:22, bottom:20, trailing:22)
        body.addSubview(card)
        if AuraOptions.motion {
            let open = CAKeyframeAnimation(keyPath: "transform.scale")
            open.values = [0.87, 1.025, 1.0]
            open.keyTimes = [0, 0.65, 1]
            open.duration = 0.38
            card.layer.add(open, forKey: "aura.badge")
        }
        for (index,line) in [self.heading,self.info].enumerated() {
            let text = UILabel()
            text.text = line
            text.textColor = index == 0 ? .white : UIColor(white:0.81,alpha:1)
            text.font = UIFont.systemFont(ofSize:index == 0 ? 24 : 15, weight:index == 0 ? .heavy : .semibold)
            text.numberOfLines = 0
            card.addArrangedSubview(text)
        }
        let symbol = UIImageView(image:UIImage(systemName:self.icon))
        symbol.contentMode = .scaleAspectFit
        symbol.tintColor = self.tint
        symbol.heightAnchor.constraint(equalToConstant:94).isActive = true
        card.addArrangedSubview(symbol)
        let close = UIButton(type:.system)
        close.setTitle("Понятно",for:.normal)
        close.titleLabel?.font = .boldSystemFont(ofSize:16)
        close.backgroundColor = AuraGramAppearance.effectiveAccent
        close.setTitleColor(.white,for:.normal)
        close.layer.cornerRadius = 22
        close.heightAnchor.constraint(equalToConstant:44).isActive = true
        close.addAction(UIAction { [weak self] _ in self?.dismiss(animated:AuraOptions.motion) },for:.touchUpInside)
        card.addArrangedSubview(close)
        let width = card.widthAnchor.constraint(equalTo:body.widthAnchor,constant:-52)
        width.priority = .defaultHigh
        let height = body.heightAnchor.constraint(equalTo:canvas.frameLayoutGuide.heightAnchor)
        height.priority = .defaultLow
        NSLayoutConstraint.activate([
            canvas.leadingAnchor.constraint(equalTo:self.view.safeAreaLayoutGuide.leadingAnchor),
            canvas.trailingAnchor.constraint(equalTo:self.view.safeAreaLayoutGuide.trailingAnchor),
            canvas.topAnchor.constraint(equalTo:self.view.safeAreaLayoutGuide.topAnchor),
            canvas.bottomAnchor.constraint(equalTo:self.view.safeAreaLayoutGuide.bottomAnchor),
            body.widthAnchor.constraint(equalTo:canvas.frameLayoutGuide.widthAnchor),
            body.leadingAnchor.constraint(equalTo:canvas.contentLayoutGuide.leadingAnchor),
            body.trailingAnchor.constraint(equalTo:canvas.contentLayoutGuide.trailingAnchor),
            body.topAnchor.constraint(equalTo:canvas.contentLayoutGuide.topAnchor),
            body.bottomAnchor.constraint(equalTo:canvas.contentLayoutGuide.bottomAnchor),
            body.heightAnchor.constraint(greaterThanOrEqualTo:canvas.frameLayoutGuide.heightAnchor),
            card.centerXAnchor.constraint(equalTo:body.centerXAnchor),card.centerYAnchor.constraint(equalTo:body.centerYAnchor),
            card.topAnchor.constraint(greaterThanOrEqualTo:body.topAnchor,constant:12),
            card.widthAnchor.constraint(lessThanOrEqualToConstant:390),width,height
        ])
    }
}

public enum AuraContacts {
    public static let changed = Notification.Name("AuraGramFavoritesChanged")
    private static func key(_ account:Int64) -> String { "auragram.favorites.\(account)" }
    public static func favorites(_ account:Int64) -> [String:String] {
        UserDefaults.standard.dictionary(forKey:key(account)) as? [String:String] ?? [:]
    }
    public static func toggle(_ account:Int64, id:Int64, name:String) {
        var list = favorites(account)
        list[String(id)] = list[String(id)] == nil ? name : nil
        UserDefaults.standard.set(list,forKey:key(account))
        NotificationCenter.default.post(name:changed,object:nil)
    }
    public static func setLocked(_ account: Int64, _ id: Int64, _ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: lockKey(account, id))
        UserDefaults.standard.set(UUID().uuidString, forKey: "auragram.lockRevision")
        NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil)
    }
    public static func lockKey(_ account:Int64,_ id:Int64) -> String { "auragram.lock.\(account).\(id)" }
    public static func locked(_ account:Int64,_ id:Int64) -> Bool { UserDefaults.standard.bool(forKey:lockKey(account,id)) }
}

/// Shared by the settings cards, both chat list hosts and the simulator fixture.
public struct AuraRowStyle {
    public let backgroundTop: UIColor
    public let backgroundBottom: UIColor
    public let card: UIColor
    public let separator: UIColor
    public let primaryText: UIColor
    public let secondaryText: UIColor

    public init(_ style: AuraGramAppearanceStyle) {
        switch style {
        case .liquidGlass:
            self.backgroundTop = UIColor(red: 0.055, green: 0.082, blue: 0.133, alpha: 1)
            self.backgroundBottom = UIColor(red: 0.028, green: 0.043, blue: 0.075, alpha: 1)
            self.card = UIColor(red: 0.075, green: 0.106, blue: 0.161, alpha: 0.88)
            self.separator = UIColor(white: 1.0, alpha: 0.08)
            self.primaryText = UIColor(red: 0.949, green: 0.961, blue: 0.984, alpha: 1)
            self.secondaryText = UIColor(red: 0.635, green: 0.690, blue: 0.784, alpha: 1)
        case .material3:
            self.backgroundTop = UIColor(red: 0.172, green: 0.246, blue: 0.382, alpha: 1)
            self.backgroundBottom = UIColor(red: 0.028, green: 0.046, blue: 0.080, alpha: 1)
            self.card = UIColor(red: 0.064, green: 0.099, blue: 0.153, alpha: 1)
            self.separator = UIColor(white: 1.0, alpha: 0.09)
            self.primaryText = UIColor(red: 0.953, green: 0.957, blue: 0.973, alpha: 1)
            self.secondaryText = UIColor(red: 0.662, green: 0.738, blue: 0.724, alpha: 1)
        case .nothing:
            self.backgroundTop = UIColor.black
            self.backgroundBottom = UIColor.black
            self.card = UIColor(red: 0.043, green: 0.043, blue: 0.051, alpha: 1)
            self.separator = UIColor(white: 1.0, alpha: 0.12)
            self.primaryText = UIColor.white
            self.secondaryText = UIColor(white: 0.70, alpha: 1)
        }
    }

    private static let minecraftAvailable: Bool = {
        if UIFont(name: "Minecraft", size: 14) != nil { return true }
        guard let url = Bundle.main.url(forResource: "cld_minecraft", withExtension: "ttf") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) || UIFont(name: "Minecraft", size: 14) != nil
    }()

    public static func font(_ size: CGFloat, weight: UIFont.Weight = .regular, monospaced: Bool = false) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        let design: UIFontDescriptor.SystemDesign
        if monospaced {
            design = .monospaced
        } else {
            switch AuraGramAppearance.fontChoice {
            case .monospaced:
                design = .monospaced
            case .rounded:
                design = .rounded
            case .minecraft:
                if minecraftAvailable, let font = UIFont(name: "Minecraft", size: size) { return font }
                design = .monospaced
            case .serif:
                design = .serif
            case .system:
                design = .default
            case .auto:
                design = AuraGramAppearance.style == .nothing ? .monospaced : .rounded
            }
        }
        if let descriptor = base.fontDescriptor.withDesign(design) {
            return UIFont(descriptor: descriptor, size: size)
        }
        return base
    }

    public static func contrastingTextColor(for background: UIColor) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        background.getRed(&r, green: &g, blue: &b, alpha: &a)
        let luminance = 0.299 * r + 0.587 * g + 0.114 * b
        return luminance > 0.64 ? UIColor(red: 0.05, green: 0.07, blue: 0.11, alpha: 1.0) : UIColor.white
    }

    public static let outerInset: CGFloat = 16
    public static let avatarInset: CGFloat = outerInset + 14
    public static let textGap: CGFloat = 12
    public static let groupGap: CGFloat = 6
    public static var radius: CGFloat {
        switch AuraOptions.choice("cardShape") {
        case 1: return 12
        case 2: return 30
        default: return 22
        }
    }

    public static var glowColor: UIColor {
        switch AuraOptions.choice("glowColor") {
        case 1: return UIColor(red: 0.26, green: 0.88, blue: 0.74, alpha: 1)
        case 2: return UIColor(red: 0.72, green: 0.51, blue: 1, alpha: 1)
        default: return AuraGramAppearance.effectiveAccent
        }
    }

    public func rowFill(pinned: Bool) -> UIColor {
        let opacity: CGFloat
        switch AuraOptions.choice("cardTone") {
        case 1: opacity = 0.78
        case 2: opacity = 0.58
        default: opacity = card.cgColor.alpha
        }
        let alpha = UIAccessibility.isReduceTransparencyEnabled ? 1 : opacity
        guard pinned else { return card.withAlphaComponent(alpha) }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard card.getRed(&r, green: &g, blue: &b, alpha: &a) else { return card }
        return UIColor(red: r * 0.925 + 0.075, green: g * 0.925 + 0.075, blue: b * 0.925 + 0.075, alpha: alpha)
    }

    public static func diameter(_ base: CGFloat) -> CGFloat { min(54, max(40, floor(base * 44 / 17))) }

    public static func corners(first: Bool, last: Bool) -> CACornerMask {
        var mask: CACornerMask = []
        if first { mask.formUnion([.layerMinXMinYCorner, .layerMaxXMinYCorner]) }
        if last { mask.formUnion([.layerMinXMaxYCorner, .layerMaxXMaxYCorner]) }
        return mask
    }

    public static func frame(in bounds: CGRect, first: Bool, last: Bool) -> CGRect {
        let top = first ? groupGap : 0
        let bottom = last ? groupGap : 0
        return CGRect(x: bounds.minX + outerInset, y: bounds.minY + top,
                      width: max(0, bounds.width - 2 * outerInset), height: max(0, bounds.height - top - bottom))
    }
}

/// A single stationary background behind the list, independent of row reuse and scrolling.
public final class AuraListBackdrop {
    private let layer = CAGradientLayer()
    private var applied: AuraGramAppearanceStyle?

    public init() {}

    public func update(in host: CALayer, size: CGSize, visible: Bool) {
        guard visible else {
            if self.layer.superlayer != nil { self.layer.removeFromSuperlayer() }
            return
        }
        let style = AuraGramAppearance.style
        guard self.applied != style || self.layer.superlayer !== host || self.layer.bounds.size != size else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if self.layer.superlayer !== host { host.insertSublayer(self.layer, at: 0) }
        let palette = AuraRowStyle(style)
        self.layer.colors = [palette.backgroundTop.cgColor, palette.backgroundBottom.cgColor]
        self.layer.frame = CGRect(origin: .zero, size: size)
        self.applied = style
        CATransaction.commit()
    }
}


public struct AuraDialogAction {
    public enum Style { case cancel, `default`, destructive, secondary }
    fileprivate let title: String
    fileprivate let style: Style
    fileprivate let handler: ((AuraDialogAction) -> Void)?
    public init(title: String, style: Style, handler: ((AuraDialogAction) -> Void)? = nil) {
        self.title = title
        self.style = style
        self.handler = handler
    }
}

/// A single card for mod prompts, including keyboard input and long action lists.
public final class AuraDialog: UIViewController {
    private let heading: String
    private let detail: String?
    private var content: UIView?
    private var actions: [AuraDialogAction] = []
    private let card = UIView()
    private let scroll = UIScrollView()
    private let shade = UIControl()
    private var closing = false
    public private(set) var textFields: [UITextField]?

    public init(title: String, message: String? = nil) {
        heading = title
        detail = message
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    public convenience init(title: String, message: String? = nil, bodyView: UIView? = nil,
                            actions: [(title: String, isPrimary: Bool, isDestructive: Bool, handler: (() -> Void)?)]) {
        self.init(title: title, message: message)
        content = bodyView
        for action in actions {
            let style: AuraDialogAction.Style = action.isDestructive ? .destructive : action.isPrimary ? .default : .secondary
            addAction(AuraDialogAction(title: action.title, style: style) { _ in action.handler?() })
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    public func addAction(_ action: AuraDialogAction) { actions.append(action) }

    public func addTextField(_ configure: (UITextField) -> Void) {
        let field = UITextField()
        configure(field)
        if textFields == nil { textFields = [] }
        textFields?.append(field)
    }

    public static func show(_ dialog: AuraDialog, from source: UIViewController?) {
        guard var host = source?.viewIfLoaded?.window?.rootViewController ?? source else { return }
        while let next = host.presentedViewController, !next.isBeingDismissed { host = next }
        host.present(dialog, animated: false)
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        view.accessibilityViewIsModal = true
        let colors = AuraRowStyle(AuraGramAppearance.style)
        let accent = AuraGramAppearance.effectiveAccent
        shade.backgroundColor = UIColor.black.withAlphaComponent(0.59)
        shade.addAction(UIAction { [weak self] _ in self?.finish(nil) }, for: .touchUpInside)
        let glass = AuraGramAppearance.style == .liquidGlass && !UIAccessibility.isReduceTransparencyEnabled
        card.backgroundColor = colors.card.withAlphaComponent(glass ? 0.32 : 1)
        if glass { AuraOptions.glass(card, radius: 30) }
        card.layer.cornerRadius = 30
        card.layer.cornerCurve = .continuous
        card.layer.borderColor = colors.separator.cgColor
        card.layer.borderWidth = 1
        card.clipsToBounds = true
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        view.addSubview(shade)
        view.addSubview(card)
        card.addSubview(scroll)
        scroll.addSubview(stack)
        scroll.keyboardDismissMode = .interactive
        scroll.contentInsetAdjustmentBehavior = .never
        for part in [shade, card, scroll, stack] { part.translatesAutoresizingMaskIntoConstraints = false }
        let safe = view.safeAreaLayoutGuide
        let frame = scroll.frameLayoutGuide
        let body = scroll.contentLayoutGuide
        let width = card.widthAnchor.constraint(equalTo: safe.widthAnchor, constant: -36)
        width.priority = .defaultHigh
        let height = scroll.heightAnchor.constraint(equalTo: stack.heightAnchor, constant: 44)
        height.priority = UILayoutPriority(749)
        let center = card.centerYAnchor.constraint(equalTo: safe.centerYAnchor)
        center.priority = .defaultLow
        NSLayoutConstraint.activate([
            shade.leadingAnchor.constraint(equalTo: view.leadingAnchor), shade.topAnchor.constraint(equalTo: view.topAnchor),
            shade.trailingAnchor.constraint(equalTo: view.trailingAnchor), shade.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            card.centerXAnchor.constraint(equalTo: safe.centerXAnchor), center, width, height,
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 398),
            card.topAnchor.constraint(greaterThanOrEqualTo: safe.topAnchor, constant: 10),
            card.bottomAnchor.constraint(lessThanOrEqualTo: safe.bottomAnchor, constant: -10),
            scroll.topAnchor.constraint(equalTo: card.topAnchor), scroll.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            scroll.bottomAnchor.constraint(equalTo: card.bottomAnchor), scroll.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.topAnchor.constraint(equalTo: body.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -20),
            stack.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -20),
            stack.widthAnchor.constraint(equalTo: frame.widthAnchor, constant: -40)
        ])
        if #available(iOS 15.0, *) {
            card.bottomAnchor.constraint(lessThanOrEqualTo: view.keyboardLayoutGuide.topAnchor, constant: -10).isActive = true
        }
        func label(_ text: String, heading: Bool) {
            let line = UILabel()
            line.text = text
            line.font = AuraRowStyle.font(heading ? 23 : 15, weight: heading ? .bold : .medium)
            line.textColor = heading ? colors.primaryText : colors.secondaryText
            line.numberOfLines = 0
            line.setContentCompressionResistancePriority(.required, for: .vertical)
            stack.addArrangedSubview(line)
            if heading { line.accessibilityTraits.insert(.header) }
        }
        label(heading, heading: true)
        if let detail, !detail.isEmpty { label(detail, heading: false) }
        func insert(_ part: UIView) {
            if let field = part as? UITextField {
                field.borderStyle = .none
                field.layer.cornerRadius = 15
                field.backgroundColor = colors.primaryText.withAlphaComponent(0.085)
                field.tintColor = accent
                field.textColor = colors.primaryText
                field.font = AuraRowStyle.font(16, weight: .medium)
                field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 1))
                field.leftViewMode = .always
                field.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
                field.addAction(UIAction { [weak field] _ in field?.resignFirstResponder() }, for: .editingDidEndOnExit)
            }
            stack.addArrangedSubview(part)
        }
        if let content { insert(content) }
        for field in textFields ?? [] { insert(field) }
        if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(20, after: last) }
        let ordered = actions.filter { $0.style != .cancel } + actions.filter { $0.style == .cancel }
        let single = actions.filter { $0.style == .default }.count == 1
        for action in ordered {
            let button = UIButton(type: .custom)
            let primary = action.style == .default && single
            let danger = action.style == .destructive
            let tint = danger ? UIColor.systemRed : colors.primaryText
            button.backgroundColor = primary ? accent : tint.withAlphaComponent(danger ? 0.16 : 0.075)
            button.setTitle(action.title, for: .normal)
            button.setTitleColor(primary ? AuraRowStyle.contrastingTextColor(for: accent) : tint, for: .normal)
            button.titleLabel?.font = AuraRowStyle.font(16, weight: .bold)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.titleLabel?.minimumScaleFactor = 0.75
            button.layer.cornerRadius = 21
            button.layer.cornerCurve = .continuous
            button.heightAnchor.constraint(equalToConstant: 48).isActive = true
            button.addAction(UIAction { [weak self] _ in self?.finish(action) }, for: .touchUpInside)
            button.addAction(UIAction { [weak button] _ in button?.alpha = 0.65 }, for: .touchDown)
            button.addAction(UIAction { [weak button] _ in button?.alpha = 1 }, for: [.touchCancel, .touchUpOutside, .touchUpInside])
            stack.addArrangedSubview(button)
        }
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard AuraOptions.motion else { return }
        shade.alpha = 0
        card.alpha = 0
        card.transform = CGAffineTransform(translationX: 0, y: 28).scaledBy(x: 0.93, y: 0.93)
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        UIView.animate(withDuration: AuraOptions.motion ? 0.38 : 0, delay: 0, usingSpringWithDamping: 0.82,
                       initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState], animations: {
            self.shade.alpha = 1
            self.card.alpha = 1
            self.card.transform = .identity
        })
    }

    public override func accessibilityPerformEscape() -> Bool { finish(nil); return true }

    private func finish(_ action: AuraDialogAction?) {
        guard !closing else { return }
        closing = true
        view.endEditing(true)
        UIView.animate(withDuration: AuraOptions.motion ? 0.16 : 0, animations: {
            self.shade.alpha = 0
            self.card.alpha = 0
            self.card.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        }, completion: { _ in
            self.dismiss(animated: false) { [self] in
                // Keep text fields alive for the weak references in form handlers.
                withExtendedLifetime(self) { if let action { action.handler?(action) } }
            }
        })
    }
}


/// Full-screen mod pages keep their existing navigation actions and account context.
public final class AuraPanelNavigation: UINavigationController {
    public init(panel: UIViewController) {
        super.init(rootViewController: panel)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }
    required init?(coder: NSCoder) { fatalError() }

    public override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        let colors = AuraRowStyle(AuraGramAppearance.style)
        view.backgroundColor = colors.backgroundBottom
        navigationBar.tintColor = AuraGramAppearance.effectiveAccent
        guard let panel = viewControllers.first else { return }
        panel.loadViewIfNeeded()
        if let page = panel as? UITableViewController {
            page.tableView.backgroundColor = colors.backgroundBottom
            page.tableView.separatorColor = colors.separator
            page.tableView.tintColor = AuraGramAppearance.effectiveAccent
        }
        let bar = UINavigationBarAppearance()
        bar.configureWithOpaqueBackground()
        bar.backgroundColor = colors.backgroundBottom
        bar.shadowColor = .clear
        bar.titleTextAttributes = [.font: AuraRowStyle.font(18, weight: .bold), .foregroundColor: colors.primaryText]
        navigationBar.standardAppearance = bar
        navigationBar.scrollEdgeAppearance = bar
        navigationBar.compactAppearance = bar
        panel.navigationItem.backButtonDisplayMode = .minimal
        panel.navigationItem.standardAppearance = bar
        panel.navigationItem.scrollEdgeAppearance = bar
        panel.navigationItem.compactAppearance = bar
        let previous = panel.navigationItem.rightBarButtonItem
        let close = UIButton(type: .custom)
        close.frame = CGRect(x: 0, y: 0, width: 38, height: 38)
        close.backgroundColor = colors.primaryText.withAlphaComponent(0.10)
        close.tintColor = colors.primaryText
        close.layer.cornerRadius = 19
        close.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)), for: .normal)
        close.accessibilityLabel = "Закрыть"
        if let action = previous?.action, let target = previous?.target {
            close.addTarget(target, action: action, for: .touchUpInside)
        } else {
            close.addAction(UIAction { [weak self] _ in self?.dismiss(animated: AuraOptions.motion) }, for: .touchUpInside)
        }
        panel.navigationItem.rightBarButtonItem = UIBarButtonItem(customView: close)
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard AuraOptions.motion, let page = viewControllers.first?.view else { return }
        let slide = CABasicAnimation(keyPath: "position.y")
        slide.isAdditive = true
        slide.fromValue = 30
        slide.toValue = 0
        slide.timingFunction = CAMediaTimingFunction(name: .easeOut)
        slide.duration = 0.26
        page.layer.add(slide, forKey: "aura.open")
    }
}

extension AuraOptions {
    public static func equipped(_ account: Int64, selected: String?, issued: [String]) -> [String] {
        let saved = UserDefaults.standard.stringArray(forKey: "auragram.equipped.\(account)")
        let allowed = Set(issued)
        var seen = Set<String>()
        return (saved ?? ([selected].compactMap { $0 } + issued)).filter { id in
            allowed.contains(id) && AuraGramCosmetics.badges.contains { $0.id == id } && seen.insert(id).inserted
        }
    }
}
