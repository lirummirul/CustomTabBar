//
//  InteractiveGlassTabBar.swift
//  CustomTabBar
//
//  Created by Лада on 20.07.2026.
//

import SwiftUI
import UIKit

struct TabSelectionDragState: Equatable {
    let startX: CGFloat
    var currentX: CGFloat
    let itemWidth: CGFloat
    var itemIndex: Int
}

enum TabSelectionGesturePhase {
    case began(location: CGPoint)
    case changed(location: CGPoint, translation: CGPoint)
    case ended(location: CGPoint)
    case cancelled
}

struct TabSelectionMetrics: Equatable {
    let width: CGFloat
    let itemCount: Int
    let horizontalOverlap: CGFloat
    let edgeInset: CGFloat
    var edgeOutset: CGFloat = 0
    var contentSideInset: CGFloat = 0

    func index(at location: CGPoint) -> Int {
        guard itemCount > 0, width > 0 else { return 0 }
        let segmentWidth = width / CGFloat(itemCount)
        let adjustedX = location.x - contentSideInset
        let rawIndex = Int(floor(adjustedX / segmentWidth))
        return min(max(0, rawIndex), itemCount - 1)
    }

    func indicatorWidth(for segmentWidth: CGFloat) -> CGFloat {
        max(0, segmentWidth + horizontalOverlap - edgeInset * 2)
    }

    func startX(for index: Int, indicatorWidth: CGFloat, segmentWidth: CGFloat) -> CGFloat {
        CGFloat(index) * segmentWidth + ((segmentWidth - indicatorWidth) / 2)
    }

    func edgeAdjustedFrame(for index: Int, segmentWidth: CGFloat) -> (x: CGFloat, width: CGFloat) {
        let baseWidth = indicatorWidth(for: segmentWidth)
        let baseX = startX(for: index, indicatorWidth: baseWidth, segmentWidth: segmentWidth)

        if index == 0 {
            return (baseX - edgeOutset, baseWidth + edgeOutset)
        }

        if index == itemCount - 1 {
            return (baseX, baseWidth + edgeOutset)
        }

        return (baseX, baseWidth)
    }

    func makeDragState(for location: CGPoint) -> TabSelectionDragState {
        let segmentWidth = width / CGFloat(max(itemCount, 1))
        let initialIndex = index(at: location)
        let itemX = contentSideInset + CGFloat(initialIndex) * segmentWidth

        return TabSelectionDragState(
            startX: itemX,
            currentX: itemX,
            itemWidth: segmentWidth,
            itemIndex: initialIndex
        )
    }
}

func applyTabSelectionGesture(
    _ phase: TabSelectionGesturePhase,
    metrics: TabSelectionMetrics,
    dragState: inout TabSelectionDragState?,
    select: (Int) -> Void
) {
    guard metrics.itemCount > 0, metrics.width > 0 else {
        dragState = nil
        return
    }

    switch phase {
    case let .began(location):
        dragState = metrics.makeDragState(for: location)

    case let .changed(location, translation):
        if dragState == nil {
            dragState = metrics.makeDragState(for: location)
        }
        guard var state = dragState else { return }
        state.currentX = state.startX + translation.x
        state.itemIndex = metrics.index(at: location)
        dragState = state

    case let .ended(location):
        let selectedIndex = dragState?.itemIndex ?? metrics.index(at: location)
        dragState = nil
        withAnimation(GlassTabBarSelectionAnimation.spring) {
            select(selectedIndex)
        }

    case .cancelled:
        dragState = nil
    }
}

enum GlassTabBarSelectionAnimation {
    static let spring = Animation.spring(
        response: 0.35,
        dampingFraction: 0.86,
        blendDuration: 0.12
    )

    static let lensTravel = Animation.spring(
        response: 0.2,
        dampingFraction: 0.8,
        blendDuration: 0.1
    )

    static let lensLanding = Animation.spring(
        response: 0.1,
        dampingFraction: 0.56,
        blendDuration: 0.12
    )
}

enum GlassTabBarMetrics {
    static let rowHeight: CGFloat = 57
    static let insetAroundRow: CGFloat = 5
    static let innerSelectionInset: CGFloat = 4
    static let lensHorizontalOverlap: CGFloat = 9
    static let lensEdgePadding: CGFloat = 4
    static let lensInset: CGFloat = 0
    static let lensLiftedOutset: CGFloat = 8
    static let lensTapOutset: CGFloat = 2
    static let selectionAnimation = GlassTabBarSelectionAnimation.spring
    static let pressedTabBarScale: CGFloat = 1.05
    static let pressedItemScale: CGFloat = 1.15
    static let pressedTabBarYOffset: CGFloat = -2
    static var barShellHeight: CGFloat { rowHeight + insetAroundRow }

    static func lensLiftOutset(
        dragState: TabSelectionDragState?,
        motion: GlassTabBarLensMotion
    ) -> CGFloat {
        if dragState != nil {
            return lensLiftedOutset
        }

        switch motion {
        case .idle:
            return 0
        case .pressed, .traveling, .landing:
            return lensTapOutset
        }
    }

    static var lensRestingUIColor: UIColor {
        UIColor(red: 223 / 255, green: 225 / 255, blue: 232 / 255, alpha: 0.08)
    }
}

struct GlassTabBarLensLayout: Equatable {
    let x: CGFloat
    let y: CGFloat
    let width: CGFloat
    let height: CGFloat
    let centerX: CGFloat
    let selectionOrigin: CGPoint
    let selectionSize: CGSize

    static func resolve(
        barWidth: CGFloat,
        barHeight: CGFloat,
        selectedIndex: Int,
        itemCount: Int,
        contentSideInset: CGFloat = 0,
        horizontalOverlap: CGFloat = GlassTabBarMetrics.lensHorizontalOverlap,
        dragState: TabSelectionDragState?
    ) -> GlassTabBarLensLayout {
        let edge = GlassTabBarMetrics.lensEdgePadding
        let count = CGFloat(max(itemCount, 1))
        let contentWidth = max(0, barWidth - contentSideInset * 2)
        let segmentWidth = contentWidth / count
        let safeIndex = min(max(selectedIndex, 0), max(itemCount - 1, 0))
        let activeIndex = dragState?.itemIndex ?? safeIndex

        let lensHeight = max(0, barHeight - edge * 2)
        let maxLensWidth = max(0, barWidth - edge * 2)
        let preferredWidth = min(segmentWidth + horizontalOverlap, maxLensWidth)

        let rawCenterX: CGFloat
        if let dragState {
            rawCenterX = dragState.currentX + dragState.itemWidth / 2
        } else {
            rawCenterX = contentSideInset + CGFloat(activeIndex) * segmentWidth + segmentWidth / 2
        }

        let halfWidth = preferredWidth / 2
        let minCenter = edge + halfWidth
        let maxCenter = barWidth - edge - halfWidth
        let centerX = min(max(rawCenterX, minCenter), max(minCenter, maxCenter))

        let lensWidth = preferredWidth
        let lensX = centerX - halfWidth
        let lensY = edge

        let selectionSize = CGSize(width: lensWidth, height: lensHeight)
        let selectionOrigin = CGPoint.zero

        return GlassTabBarLensLayout(
            x: lensX,
            y: lensY,
            width: lensWidth,
            height: lensHeight,
            centerX: centerX,
            selectionOrigin: selectionOrigin,
            selectionSize: selectionSize
        )
    }
}

/// Public selection indicator used when native `_UILiquidLensView` is off or unavailable.
struct TabBarFallbackLens: View {
    let width: CGFloat
    let height: CGFloat
    let isLifted: Bool

    private var fillOpacity: CGFloat {
        isLifted ? 0.18 : 0.22
    }

    private var strokeOpacity: CGFloat {
        isLifted ? 0.38 : 0.26
    }

    var body: some View {
        Capsule(style: .continuous)
            .fill(Color(red: 160 / 255, green: 162 / 255, blue: 170 / 255).opacity(fillOpacity))
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(strokeOpacity), lineWidth: 0.5)
            }
            .frame(width: width, height: height)
            .scaleEffect(isLifted ? 1.06 : 1)
            .shadow(
                color: .black.opacity(isLifted ? 0.12 : 0),
                radius: isLifted ? 8 : 0,
                x: 0,
                y: isLifted ? 3 : 0
            )
    }
}

@available(iOS 26, *)
struct TabBarLiquidLensRepresentable: UIViewRepresentable {
    let lensWidth: CGFloat
    let lensHeight: CGFloat
    let selectionOrigin: CGPoint
    let selectionSize: CGSize
    let isLifted: Bool
    let liftedInset: CGFloat
    let animate: Bool

    func makeUIView(context: Context) -> TabBarLiquidLensView {
        let view = TabBarLiquidLensView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: TabBarLiquidLensView, context: Context) {
        uiView.update(
            size: CGSize(width: lensWidth, height: lensHeight),
            cornerRadius: lensHeight / 2,
            selectionOrigin: selectionOrigin,
            selectionSize: selectionSize,
            inset: -GlassTabBarMetrics.lensInset,
            liftedInset: liftedInset,
            isLifted: isLifted,
            transition: animate ? .animated : .immediate
        )
    }
}

enum GlassTabBarLensMotion: Equatable {
    case idle
    case pressed
    case traveling
    case landing

    var isLifted: Bool {
        switch self {
        case .idle:
            return false
        case .pressed, .traveling, .landing:
            return true
        }
    }
}

final class TabSelectionRecognizer: UIGestureRecognizer {
    private var initialLocation: CGPoint?
    private var currentLocation: CGPoint?

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)

        delaysTouchesBegan = false
        delaysTouchesEnded = false
        cancelsTouchesInView = true
    }

    override func reset() {
        super.reset()

        initialLocation = nil
        currentLocation = nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first, let view else {
            state = .failed
            return
        }

        super.touchesBegan(touches, with: event)

        let location = touch.location(in: view)
        initialLocation = location
        currentLocation = location
        state = .began
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first, let view else { return }

        super.touchesMoved(touches, with: event)

        currentLocation = touch.location(in: view)
        if state == .possible {
            state = .began
        }
        state = .changed
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first, let view else { return }

        super.touchesEnded(touches, with: event)

        currentLocation = touch.location(in: view)
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        state = .cancelled
    }

    func translation(in view: UIView?) -> CGPoint {
        guard let initialLocation, let currentLocation else {
            return .zero
        }

        return CGPoint(
            x: currentLocation.x - initialLocation.x,
            y: currentLocation.y - initialLocation.y
        )
    }
}

final class TabSelectionHitTestView: UIView, UIGestureRecognizerDelegate {
    var metrics = TabSelectionMetrics(width: 0, itemCount: 0, horizontalOverlap: 0, edgeInset: 0)
    var onSelection: ((Int) -> Void)?

    private var dragState: TabSelectionDragState?
    private var onDragStateChanged: ((TabSelectionDragState?) -> Void)?

    private lazy var tabSelectionRecognizer = TabSelectionRecognizer(
        target: self,
        action: #selector(tabSelectionRecognizerChanged(_:))
    )

    override init(frame: CGRect) {
        super.init(frame: frame)

        backgroundColor = .clear
        isExclusiveTouch = true
        tabSelectionRecognizer.delegate = self
        addGestureRecognizer(tabSelectionRecognizer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        metrics: TabSelectionMetrics,
        onDragStateChanged: @escaping (TabSelectionDragState?) -> Void,
        onSelection: @escaping (Int) -> Void
    ) {
        self.metrics = metrics
        self.onDragStateChanged = onDragStateChanged
        self.onSelection = onSelection
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        !(otherGestureRecognizer is UIPanGestureRecognizer)
    }

    @objc private func tabSelectionRecognizerChanged(_ recognizer: TabSelectionRecognizer) {
        let phase: TabSelectionGesturePhase

        switch recognizer.state {
        case .began:
            phase = .began(location: recognizer.location(in: self))
        case .changed:
            phase = .changed(
                location: recognizer.location(in: self),
                translation: recognizer.translation(in: self)
            )
        case .ended:
            phase = .ended(location: recognizer.location(in: self))
        case .cancelled, .failed:
            phase = .cancelled
        default:
            return
        }

        applyTabSelectionGesture(
            phase,
            metrics: metrics,
            dragState: &dragState
        ) { [weak self] index in
            self?.onSelection?(index)
        }

        onDragStateChanged?(dragState)
    }
}

@MainActor
struct TabSelectionGestureOverlay: UIViewRepresentable {
    let metrics: TabSelectionMetrics
    @Binding var dragState: TabSelectionDragState?
    var onSelection: (Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> TabSelectionHitTestView {
        let view = TabSelectionHitTestView()
        context.coordinator.attach(to: view)
        return view
    }

    func updateUIView(_ uiView: TabSelectionHitTestView, context: Context) {
        context.coordinator.update(parent: self)
        context.coordinator.attach(to: uiView)
    }

    @MainActor
    final class Coordinator {
        var dragState: Binding<TabSelectionDragState?>
        var metrics: TabSelectionMetrics
        var onSelection: (Int) -> Void

        init(parent: TabSelectionGestureOverlay) {
            self.dragState = parent.$dragState
            self.metrics = parent.metrics
            self.onSelection = parent.onSelection
        }

        func update(parent: TabSelectionGestureOverlay) {
            dragState = parent.$dragState
            metrics = parent.metrics
            onSelection = parent.onSelection
        }

        func attach(to view: TabSelectionHitTestView) {
            view.configure(
                metrics: metrics,
                onDragStateChanged: { [dragState] state in
                    dragState.wrappedValue = state
                },
                onSelection: onSelection
            )
        }
    }
}
