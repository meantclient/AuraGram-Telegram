import UIKit

// AuraGram loader, adapted from the supplied AuraTok-AI sprite atlas.
final class AuraLoaderView: UIView {
    fileprivate static let atlas: CGImage? = {
        guard let url = Bundle.main.url(forResource: "aura_loader", withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path)?.cgImage,
              image.width == 1728, image.height == 1536 else { return nil }
        return image
    }()
    fileprivate static let cells = (0..<288).map { index in
        NSValue(cgRect: CGRect(x: CGFloat(index % 18)/18, y: CGFloat(index / 18)/16,
                              width: 1.0/18, height: 1.0/16))
    }
    static var available: Bool { atlas != nil }
    private let sprite = CALayer()
    private var loading = false
    override var intrinsicContentSize: CGSize { CGSize(width: 44, height: 44) }
    override func layoutSubviews() {
        super.layoutSubviews()
        let side = min(bounds.width, bounds.height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sprite.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        sprite.position = CGPoint(x: bounds.midX, y: bounds.midY)
        CATransaction.commit()
    }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        if window != nil {
            NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: UIApplication.didBecomeActiveNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(pauseLoop), name: UIApplication.didEnterBackgroundNotification, object: nil)
        }
        refresh()
    }
    @discardableResult func setLoading(_ active: Bool) -> Bool {
        guard let image = Self.atlas else { return false }
        if sprite.superlayer == nil {
            isUserInteractionEnabled = false
            sprite.contents = image
            sprite.contentsRect = Self.cells[240].cgRectValue
            layer.addSublayer(sprite)
            setNeedsLayout()
        }
        loading = active
        isHidden = !active
        refresh()
        return true
    }
    @objc private func pauseLoop() { sprite.removeAnimation(forKey: "aura.loop") }
    @objc private func refresh() {
        let key = "aura.loop"
        guard loading, window != nil, !UIAccessibility.isReduceMotionEnabled else {
            sprite.removeAnimation(forKey: key)
            return
        }
        guard sprite.animation(forKey: key) == nil else { return }
        let anim = CAKeyframeAnimation(keyPath: "contentsRect")
        anim.values = Self.cells
        anim.calculationMode = .discrete
        anim.duration = 4.8
        anim.repeatCount = .infinity
        sprite.add(anim, forKey: key)
    }
}

// Keep the native sizing and start/stop contract. No changes to determinate progress views.
@objc(AuraActivityIndicatorView)
open class AuraActivityIndicatorView: UIActivityIndicatorView {
    public static var hasAtlas: Bool { AuraLoaderView.available }
    private var artwork: AuraLoaderView?
    private var requested = false

    open override var isAnimating: Bool { artwork == nil ? super.isAnimating : requested }

    open override func startAnimating() {
        guard AuraLoaderView.available else { super.startAnimating(); return }
        if artwork == nil {
            let view = AuraLoaderView(frame: bounds)
            view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.isAccessibilityElement = false
            addSubview(view)
            artwork = view
        }
        requested = true
        super.color = .clear
        isHidden = false
        _ = artwork?.setLoading(true)
    }

    open override func stopAnimating() {
        guard let artwork else { super.stopAnimating(); return }
        requested = false
        artwork.setLoading(false)
        if hidesWhenStopped { isHidden = true }
    }

    open override var isHidden: Bool {
        didSet {
            if requested && oldValue != isHidden { _ = artwork?.setLoading(!isHidden) }
        }
    }

    open override func layoutSubviews() {
        super.layoutSubviews()
        guard let artwork else { return }
        if super.color != .clear { super.color = .clear }
        artwork.frame = bounds
        bringSubviewToFront(artwork)
    }
}

/// Layer-backed AsyncDisplayKit nodes cannot host UIActivityIndicatorView.
public final class AuraLoaderLayer: CALayer {
    public func setRunning(_ running: Bool) {
        isHidden = !running
        let key = "aura.loop"
        guard running, !UIAccessibility.isReduceMotionEnabled else {
            removeAnimation(forKey: key)
            return
        }
        guard animation(forKey: key) == nil else { return }
        let loop = CAKeyframeAnimation(keyPath: "contentsRect")
        loop.values = AuraLoaderView.cells
        loop.calculationMode = .discrete
        loop.duration = 4.8
        loop.repeatCount = .infinity
        add(loop, forKey: key)
    }
    public static func make() -> AuraLoaderLayer? {
        guard let image = AuraLoaderView.atlas else { return nil }
        let result = AuraLoaderLayer()
        result.contents = image
        result.contentsRect = AuraLoaderView.cells[240].cgRectValue
        return result
    }
}
