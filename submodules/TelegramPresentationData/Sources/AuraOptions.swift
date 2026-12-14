// SPDX-License-Identifier: GPL-3.0-only
import UIKit
import ImageIO

public enum AuraOptions {
    public static func choice(_ name: String) -> Int {
        return UserDefaults.standard.integer(forKey: "auragram.choice." + name)
    }
    public static func set(_ name: String, _ option: Int) {
        UserDefaults.standard.set(option, forKey: "auragram.choice." + name)
        NotificationCenter.default.post(name: AuraGramAppearance.changed, object: nil)
    }
    public static var motion: Bool { AuraGramAppearance.animationsEnabled && !UIAccessibility.isReduceMotionEnabled }
    public static var stream: Bool { AuraGramAppearance.modBool("streamer") }
    public static let captureChanged = Notification.Name("AuraGram.captureChanged")
    public static var captured = false
    public static var hideNumber: Bool { stream || (captured && AuraGramAppearance.modBool("hidePhone")) }

    public static func glass(_ target: UIView, radius: CGFloat) {
        guard AuraGramAppearance.style == .liquidGlass, !UIAccessibility.isReduceTransparencyEnabled else { return }
        let effect: UIVisualEffect
        if #available(iOS 26.0, *) { effect = UIGlassEffect(style: .regular) }
        else { effect = UIBlurEffect(style: .systemThinMaterialDark) }
        let layer = UIVisualEffectView(effect: effect)
        layer.overrideUserInterfaceStyle = .dark
        layer.isUserInteractionEnabled = false
        layer.frame = target.bounds
        layer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        layer.layer.cornerCurve = .continuous
        layer.layer.cornerRadius = radius
        layer.clipsToBounds = true
        target.insertSubview(layer, at: 0)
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
    public static let radius: CGFloat = 22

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
