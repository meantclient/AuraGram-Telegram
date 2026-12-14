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

/// Metrics shared by the native row renderer and the offline UIKit layout fixture.
public enum AuraRowStyle {
    public static let outerInset: CGFloat = 8
    public static let avatarInset: CGFloat = 21
    public static let timePadding: CGFloat = 7
    public static func radius(_ style:AuraGramAppearanceStyle) -> CGFloat { style == .nothing ? 8 : 13 }
    public static func diameter(_ base:CGFloat) -> CGFloat { min(54,max(42,floor(base * 48 / 17))) }
    public static func fill(_ style:AuraGramAppearanceStyle, pinned:Bool) -> UIColor {
        if style == .nothing { return UIColor(white:pinned ? 0.14 : 0.065,alpha:1) }
        return pinned ? UIColor(red:85/255,green:92/255,blue:108/255,alpha:1) : UIColor(red:44/255,green:48/255,blue:57/255,alpha:1)
    }
}
