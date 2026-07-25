//
//  TabBarLiquidLensView.swift
//  CustomTabBar
//
//  Created by Лада on 20.07.2026.
//

import UIKit

struct TabBarLensTransition {
    let isAnimated: Bool

    static let immediate = TabBarLensTransition(isAnimated: false)
    static let animated = TabBarLensTransition(isAnimated: true)

    func setFrame(view: UIView, frame: CGRect, completion: ((Bool) -> Void)? = nil) {
        if isAnimated {
            UIView.animate(
                withDuration: 0.35,
                delay: 0,
                usingSpringWithDamping: 0.8,
                initialSpringVelocity: 0,
                options: [.allowUserInteraction]
            ) {
                view.frame = frame
            } completion: { completed in
                completion?(completed)
            }
        } else {
            view.frame = frame
            completion?(true)
        }
    }

    func setPosition(view: UIView, position: CGPoint, completion: ((Bool) -> Void)? = nil) {
        if isAnimated {
            UIView.animate(
                withDuration: 0.35,
                delay: 0,
                usingSpringWithDamping: 0.8,
                initialSpringVelocity: 0,
                options: [.allowUserInteraction]
            ) {
                view.center = position
            } completion: { completed in
                completion?(completed)
            }
        } else {
            view.center = position
            completion?(true)
        }
    }

    func setCornerRadius(layer: CALayer, cornerRadius: CGFloat) {
        if isAnimated {
            let animation = CABasicAnimation(keyPath: "cornerRadius")
            animation.fromValue = layer.cornerRadius
            animation.toValue = cornerRadius
            animation.duration = 0.35
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(animation, forKey: "cornerRadius")
        }
        layer.cornerRadius = cornerRadius
    }

    func setAlpha(view: UIView, alpha: CGFloat) {
        if isAnimated {
            UIView.animate(withDuration: 0.35) {
                view.alpha = alpha
            }
        } else {
            view.alpha = alpha
        }
    }

    func animateView(_ animations: @escaping () -> Void) {
        if isAnimated {
            UIView.animate(
                withDuration: 0.35,
                delay: 0,
                usingSpringWithDamping: 0.8,
                initialSpringVelocity: 0,
                options: [.allowUserInteraction],
                animations: animations
            )
        } else {
            animations()
        }
    }
}

final class TabBarLensDisplayLinkDriver {
    static let shared = TabBarLensDisplayLinkDriver()

    final class Link {
        private var displayLink: CADisplayLink?

        init(displayLink: CADisplayLink? = nil) {
            self.displayLink = displayLink
        }

        func invalidate() {
            displayLink?.invalidate()
            displayLink = nil
        }
    }

    func add(callback: @escaping () -> Void) -> Link {
        let displayLink = CADisplayLink(target: BlockTarget(callback), selector: #selector(BlockTarget.invoke))
        displayLink.add(to: .main, forMode: .common)
        return Link(displayLink: displayLink)
    }

    private final class BlockTarget {
        let callback: () -> Void

        init(_ callback: @escaping () -> Void) {
            self.callback = callback
        }

        @objc func invoke() {
            callback()
        }
    }
}

private final class RestingBackgroundView: UIVisualEffectView {
    var isDark: Bool?

    static func colorMatrix(isDark: Bool) -> [Float32] {
        if isDark {
            return [
                1.082, -0.113, -0.011, 0.0, 0.135,
                -0.034, 1.003, -0.011, 0.0, 0.135,
                -0.034, -0.113, 1.105, 0.0, 0.135,
                0.0, 0.0, 0.0, 1.0, 0.0
            ]
        }
        return [
            1.185, -0.05, -0.005, 0.0, -0.15,
            -0.015, 1.15, -0.005, 0.0, -0.15,
            -0.015, -0.05, 1.195, 0.0, -0.15,
            0.0, 0.0, 0.0, 1.0, 0.0
        ]
    }

    init() {
        super.init(effect: UIBlurEffect(style: .light))

        for subview in subviews where String(describing: subview).contains("VisualEffectSubview") {
            subview.isHidden = true
        }

        clipsToBounds = true
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(isDark: Bool) {
        guard self.isDark != isDark else { return }
        self.isDark = isDark

        guard let sublayer = layer.sublayers?.first, sublayer.filters != nil else { return }

        sublayer.backgroundColor = nil
        sublayer.isOpaque = false

        guard let classValue = NSClassFromString("CAFilter") as AnyObject as? NSObjectProtocol,
              let filter = classValue.perform(NSSelectorFromString("filterWithName:"), with: "colorMatrix")?
            .takeUnretainedValue() as? NSObject else {
            return
        }

        var matrix = RestingBackgroundView.colorMatrix(isDark: isDark)
        filter.setValue(
            NSValue(bytes: &matrix, objCType: "{CAColorMatrix=ffffffffffffffffffff}"),
            forKey: "inputColorMatrix"
        )
        sublayer.filters = [filter]
        sublayer.setValue(1.0, forKey: "scale")
    }
}

@available(iOS 26, *)
final class TabBarLiquidLensView: UIView {
    /// When `true`, try private `_UILiquidLensView`. If the class is missing or init fails,
    /// SwiftUI uses `TabBarFallbackLens` instead.
    /// Set to `false` to never touch the private class (safer for App Store copies).
    static var prefersNativeLiquidLens = true

    static var isNativeLensClassAvailable: Bool {
        NSClassFromString("_UILiquidLensView") != nil
    }

    static var shouldUseNativeLens: Bool {
        prefersNativeLiquidLens && isNativeLensClassAvailable
    }

    private struct Params: Equatable {
        var size: CGSize
        var cornerRadius: CGFloat?
        var selectionOrigin: CGPoint
        var selectionSize: CGSize
        var inset: CGFloat
        var liftedInset: CGFloat
        var isDark: Bool
        var isLifted: Bool
        var isCollapsed: Bool
    }

    private struct LensParams: Equatable {
        var baseFrame: CGRect
        var inset: CGFloat
        var liftedInset: CGFloat
        var isLifted: Bool
    }

    private let containerView = UIView()
    private var lensView: UIView?
    private let liftedContainerView = UIView()
    let contentView = UIView()
    private let restingBackgroundView = RestingBackgroundView()

    var selectedContentView: UIView { liftedContainerView }
    var usesNativeLens: Bool { lensView != nil }

    private var params: Params?
    private var appliedLensParams: LensParams?
    private var isApplyingLensParams = false
    private var pendingLensParams: LensParams?
    private var liftedDisplayLink: TabBarLensDisplayLinkDriver.Link?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViewHierarchy()
        setupNativeLensIfAvailable()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViewHierarchy() {
        addSubview(containerView)
        containerView.isUserInteractionEnabled = false
    }

    private func setupNativeLensIfAvailable() {
        guard Self.prefersNativeLiquidLens else { return }

        guard let viewClass = NSClassFromString("_UILiquidLensView") as AnyObject as? NSObjectProtocol,
              let objcAlloc = viewClass.perform(NSSelectorFromString("alloc"))?.takeUnretainedValue(),
              let instance = objcAlloc.perform(NSSelectorFromString("initWithRestingBackground:"), with: UIView())?
            .takeUnretainedValue() as? UIView else {
            return
        }

        lensView = instance
        guard let lensView else { return }

        lensView.layer.zPosition = 10

        liftedContainerView.addSubview(restingBackgroundView)
        containerView.addSubview(liftedContainerView)
        containerView.addSubview(lensView)
        containerView.addSubview(contentView)

        lensView.perform(NSSelectorFromString("setLiftedContainerView:"), with: self)
        lensView.perform(NSSelectorFromString("setLiftedContentView:"), with: liftedContainerView)
        lensView.perform(NSSelectorFromString("setOverridePunchoutView:"), with: contentView)

        performSelector(on: lensView, selector: "setLiftedContentMode:", intValue: 0)
        performSelector(on: lensView, selector: "setStyle:", intValue: 1)
        performSelector(on: lensView, selector: "setWarpsContentBelow:", boolValue: true)

        lensView.setValue(GlassTabBarMetrics.lensRestingUIColor, forKey: "restingBackgroundColor")
    }

    private func performSelector(on object: NSObject, selector: String, intValue: Int32) {
        let sel = NSSelectorFromString(selector)
        guard object.responds(to: sel), let method = object.method(for: sel) else { return }
        typealias ObjCMethod = @convention(c) (AnyObject, Selector, Int32) -> Void
        unsafeBitCast(method, to: ObjCMethod.self)(object, sel, intValue)
    }

    private func performSelector(on object: NSObject, selector: String, boolValue: Bool) {
        let sel = NSSelectorFromString(selector)
        guard object.responds(to: sel), let method = object.method(for: sel) else { return }
        typealias ObjCMethod = @convention(c) (AnyObject, Selector, Bool) -> Void
        unsafeBitCast(method, to: ObjCMethod.self)(object, sel, boolValue)
    }

    func update(
        size: CGSize,
        cornerRadius: CGFloat? = nil,
        selectionOrigin: CGPoint,
        selectionSize: CGSize,
        inset: CGFloat = -4,
        liftedInset: CGFloat = 4,
        isDark: Bool = false,
        isLifted: Bool,
        isCollapsed: Bool = false,
        transition: TabBarLensTransition = .immediate
    ) {
        let params = Params(
            size: size,
            cornerRadius: cornerRadius,
            selectionOrigin: selectionOrigin,
            selectionSize: selectionSize,
            inset: inset,
            liftedInset: liftedInset,
            isDark: isDark,
            isLifted: isLifted,
            isCollapsed: isCollapsed
        )
        guard self.params != params else { return }
        update(params: params, transition: transition)
    }

    private func update(params: Params, transition: TabBarLensTransition) {
        let isFirstTime = self.params == nil
        let transition = isFirstTime ? .immediate : transition
        self.params = params

        transition.setFrame(view: containerView, frame: CGRect(origin: .zero, size: params.size))

        if contentView.bounds.size != params.size {
            contentView.clipsToBounds = true
            transition.setFrame(view: contentView, frame: CGRect(origin: .zero, size: params.size)) { [weak self] completed in
                guard let self, completed else { return }
                self.contentView.clipsToBounds = false
            }
            transition.setCornerRadius(
                layer: contentView.layer,
                cornerRadius: params.cornerRadius ?? (params.size.height * 0.5)
            )

            liftedContainerView.clipsToBounds = true
            transition.setFrame(view: liftedContainerView, frame: CGRect(origin: .zero, size: params.size)) { [weak self] completed in
                guard let self, completed else { return }
                self.liftedContainerView.clipsToBounds = false
            }
            transition.setCornerRadius(
                layer: liftedContainerView.layer,
                cornerRadius: params.cornerRadius ?? (params.size.height * 0.5)
            )
        }

        let baseLensFrame = CGRect(origin: params.selectionOrigin, size: params.selectionSize)
        updateLens(
            params: LensParams(
                baseFrame: baseLensFrame,
                inset: params.inset,
                liftedInset: params.liftedInset,
                isLifted: params.isLifted
            ),
            transition: transition
        )

        transition.setFrame(view: restingBackgroundView, frame: CGRect(origin: .zero, size: params.size))
        restingBackgroundView.layer.cornerRadius = params.cornerRadius ?? (params.size.height * 0.5)
        restingBackgroundView.layer.cornerCurve = .continuous
        restingBackgroundView.clipsToBounds = true
        restingBackgroundView.update(isDark: params.isDark)
        transition.setAlpha(view: restingBackgroundView, alpha: (params.isLifted || params.isCollapsed) ? 0 : 1)

        if params.isLifted {
            if liftedDisplayLink == nil {
                liftedDisplayLink = TabBarLensDisplayLinkDriver.shared.add { [weak self] in
                    self?.updateLiftedLensPosition()
                }
            }
        } else if let liftedDisplayLink {
            self.liftedDisplayLink = nil
            liftedDisplayLink.invalidate()
        }
    }

    private func updateLens(params: LensParams, transition: TabBarLensTransition) {
        guard let lensView else { return }

        if isApplyingLensParams {
            pendingLensParams = params
            return
        }
        isApplyingLensParams = true
        let previousParams = appliedLensParams
        appliedLensParams = params

        if previousParams?.isLifted != params.isLifted {
            handleLiftedStateChange(params: params, lensView: lensView, transition: transition)
        } else {
            handleLensPositionUpdate(params: params, lensView: lensView, transition: transition)
        }
    }

    private func handleLiftedStateChange(
        params: LensParams,
        lensView: UIView,
        transition: TabBarLensTransition
    ) {
        let selector = NSSelectorFromString("setLifted:animated:alongsideAnimations:completion:")
        var shouldScheduleUpdate = false
        var didProcessUpdate = false
        pendingLensParams = params

        guard lensView.responds(to: selector), let method = lensView.method(for: selector) else {
            isApplyingLensParams = false
            return
        }

        typealias ObjCMethod = @convention(c) (
            AnyObject, Selector, Bool, Bool,
            @escaping () -> Void, (() -> Void)?
        ) -> Void

        let function = unsafeBitCast(method, to: ObjCMethod.self)
        function(
            lensView, selector,
            params.isLifted,
            transition.isAnimated,
            { [weak self] in
                guard let self else { return }
                let activeInset: CGFloat = params.isLifted ? params.liftedInset : (-params.inset)
                lensView.bounds = CGRect(
                    origin: .zero,
                    size: CGSize(
                        width: params.baseFrame.width + activeInset * 2,
                        height: params.baseFrame.height + activeInset * 2
                    )
                )
                didProcessUpdate = true
                if shouldScheduleUpdate {
                    DispatchQueue.main.async { [weak self] in
                        guard let self, let pendingLensParams = self.pendingLensParams else { return }
                        self.isApplyingLensParams = false
                        self.pendingLensParams = nil
                        self.updateLens(params: pendingLensParams, transition: transition)
                    }
                }
            },
            { [weak self] in
                guard let self else { return }
                if !self.isApplyingLensParams {
                    _ = self
                }
            }
        )

        if didProcessUpdate {
            transition.animateView {
                lensView.center = CGPoint(x: params.baseFrame.midX, y: params.baseFrame.midY)
            }
            pendingLensParams = nil
            isApplyingLensParams = false
        } else {
            shouldScheduleUpdate = true
        }
    }

    private func handleLensPositionUpdate(
        params: LensParams,
        lensView: UIView,
        transition: TabBarLensTransition
    ) {
        let activeInset: CGFloat = params.isLifted ? params.liftedInset : (-params.inset)
        let lensBounds = CGRect(
            origin: .zero,
            size: CGSize(
                width: params.baseFrame.width + activeInset * 2,
                height: params.baseFrame.height + activeInset * 2
            )
        )
        let lensCenter = CGPoint(x: params.baseFrame.midX, y: params.baseFrame.midY)

        transition.animateView {
            lensView.bounds = lensBounds
        }

        if transition.isAnimated {
            lensView.layer.removeAllAnimations()
            lensView.bounds = lensBounds
        }

        transition.setPosition(view: lensView, position: lensCenter) { [weak self] _ in
            guard let self else { return }
            if !self.isApplyingLensParams {
                _ = self
            }
        }

        isApplyingLensParams = false
    }

    private func updateLiftedLensPosition() {
        guard !isApplyingLensParams,
              let lensView,
              let params = appliedLensParams else {
            return
        }
        lensView.center = CGPoint(x: params.baseFrame.midX, y: params.baseFrame.midY)
    }
}
