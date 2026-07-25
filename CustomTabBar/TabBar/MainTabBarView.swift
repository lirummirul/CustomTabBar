//
//  MainTabBarView.swift
//  CustomTabBar
//
//  Created by Лада on 20.07.2026.
//

import SwiftUI

private enum TabBarColors {
    static let selected = Color.accentColor
    static let unselected = Color(red: 40 / 255, green: 40 / 255, blue: 40 / 255)
}

struct MainTabBarView: View {
    @State private var selectedTab: AppTab = .home
    @State private var selectionDragState: TabSelectionDragState?
    @State private var isSearchPresented = false
    @State private var usesCustomTabBar = true

    var body: some View {
        ZStack {
            customTabBarView
                .opacity(usesCustomTabBar ? 1 : 0)
                .allowsHitTesting(usesCustomTabBar)
                .accessibilityHidden(!usesCustomTabBar)

            nativeTabView
                .opacity(usesCustomTabBar ? 0 : 1)
                .allowsHitTesting(!usesCustomTabBar)
                .accessibilityHidden(usesCustomTabBar)
        }
    }

    private var customTabBarView: some View {
        NavigationStack {
            tabContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    clientGlassTabBar
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $isSearchPresented) {
                    SearchScreen()
                }
        }
    }

    private var nativeTabView: some View {
        TabView {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Tab {
                    NavigationStack {
                        TabScreen(tab: tab, usesCustomTabBar: $usesCustomTabBar)
                            .toolbar(.hidden, for: .navigationBar)
                    }
                } label: {
                    Label(tab.title, systemImage: tab.systemImage)
                        .environment(\.symbolVariants, .none)
                }
            }

            Tab(role: .search) {
                NavigationStack {
                    SearchScreen()
                }
            }
        }
    }

    private var tabContent: some View {
        ZStack {
            ForEach(AppTab.allCases, id: \.self) { tab in
                TabScreen(tab: tab, usesCustomTabBar: $usesCustomTabBar)
                    .opacity(selectedTab == tab ? 1 : 0)
                    .allowsHitTesting(selectedTab == tab)
                    .accessibilityHidden(selectedTab != tab)
                    .zIndex(selectedTab == tab ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var clientGlassTabBar: some View {
        HStack(spacing: 8) {
            GlassInteractiveTabBarStrip(
                tabs: Array(AppTab.allCases),
                selectedTab: $selectedTab,
                selectionDragState: $selectionDragState,
                contentSideInset: 8,
                contentHorizontalPadding: 4
            )
            .frame(maxWidth: .infinity)

            searchButton
        }
        .padding(.horizontal, 20)
        .offset(y: 13)
    }

    private var searchButton: some View {
        Button {
            isSearchPresented = true
        } label: {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(.black)
                .frame(width: 62, height: 62)
                .background {
                    Circle()
                        .fill(.clear)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

struct GlassInteractiveTabBarStrip: View {
    let tabs: [AppTab]
    @Binding var selectedTab: AppTab
    @Binding var selectionDragState: TabSelectionDragState?

    var contentSideInset: CGFloat = 0
    var contentHorizontalPadding: CGFloat = 4

    @State private var lensMotion: GlassTabBarLensMotion = .idle
    @State private var lensLandingTask: Task<Void, Never>?
    @State private var isLayoutAnimationEnabled = false

    private var isLensLifted: Bool {
        selectionDragState != nil || lensMotion.isLifted
    }

    var body: some View {
        GeometryReader { geometry in
            let contentWidth = max(0, geometry.size.width - contentSideInset * 2)
            let metrics = TabSelectionMetrics(
                width: contentWidth,
                itemCount: tabs.count,
                horizontalOverlap: 0,
                edgeInset: GlassTabBarMetrics.innerSelectionInset,
                contentSideInset: contentSideInset
            )
            let selectedIndex = tabs.firstIndex(of: selectedTab) ?? 0
            let lensLiftOutset = GlassTabBarMetrics.lensLiftOutset(
                dragState: selectionDragState,
                motion: lensMotion
            )
            let lensLayout = GlassTabBarLensLayout.resolve(
                barWidth: geometry.size.width,
                barHeight: geometry.size.height,
                selectedIndex: selectedIndex,
                itemCount: tabs.count,
                contentSideInset: contentSideInset,
                dragState: selectionDragState
            )
            let shouldAnimateLens = selectionDragState == nil
            let pressScaleAnchor = UnitPoint(
                x: lensLayout.centerX / max(geometry.size.width, 1),
                y: 0.5
            )
            let isPressing = selectionDragState != nil

            ZStack(alignment: .topLeading) {
                HStack(spacing: 0) {
                    ForEach(tabs, id: \.self) { tab in
                        TabBarItemLabel(
                            title: tab.title,
                            systemImage: tab.systemImage,
                            isSelected: false,
                            contentHorizontalPadding: contentHorizontalPadding
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: GlassTabBarMetrics.rowHeight)
                    }
                }
                .padding(.horizontal, contentSideInset)
                .frame(maxHeight: .infinity)
                .allowsHitTesting(false)
                .mask {
                    Rectangle()
                        .fill(Color.white)
                        .overlay(alignment: .topLeading) {
                            Capsule(style: .continuous)
                                .frame(width: lensLayout.width, height: lensLayout.height)
                                .offset(x: lensLayout.x, y: lensLayout.y)
                                .blendMode(.destinationOut)
                        }
                        .compositingGroup()
                }
                .zIndex(0)

                HStack(spacing: 0) {
                    ForEach(tabs, id: \.self) { tab in
                        TabBarItemLabel(
                            title: tab.title,
                            systemImage: tab.systemImage,
                            isSelected: true,
                            contentHorizontalPadding: contentHorizontalPadding
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: GlassTabBarMetrics.rowHeight)
                    }
                }
                .padding(.horizontal, contentSideInset)
                .frame(maxHeight: .infinity)
                .allowsHitTesting(false)
                .scaleEffect(
                    isPressing ? GlassTabBarMetrics.pressedItemScale : 1,
                    anchor: pressScaleAnchor
                )
                .animation(GlassTabBarMetrics.selectionAnimation, value: isPressing)
                .mask(alignment: .topLeading) {
                    Capsule(style: .continuous)
                        .frame(width: lensLayout.width, height: lensLayout.height)
                        .offset(x: lensLayout.x, y: lensLayout.y)
                }
                .zIndex(0)

                lensRepresentable(
                    layout: lensLayout,
                    liftOutset: lensLiftOutset,
                    animate: shouldAnimateLens
                )
                .allowsHitTesting(false)
                .zIndex(1)

                TabSelectionGestureOverlay(
                    metrics: metrics,
                    dragState: $selectionDragState
                ) { index in
                    selectedTab = tabs[index]
                }
            }
            .animation(
                isLayoutAnimationEnabled ? GlassTabBarMetrics.selectionAnimation : nil,
                value: lensLayout.x
            )
            .animation(
                isLayoutAnimationEnabled ? GlassTabBarMetrics.selectionAnimation : nil,
                value: lensLayout.width
            )
            .animation(
                isLayoutAnimationEnabled ? GlassTabBarMetrics.selectionAnimation : nil,
                value: lensLiftOutset
            )
        }
        .frame(height: GlassTabBarMetrics.barShellHeight)
        .background {
            Capsule(style: .continuous)
                .fill(.clear)
                .glassEffect(.regular.interactive(), in: .capsule)
        }
        .contentShape(Capsule())
        .scaleEffect(selectionDragState != nil ? GlassTabBarMetrics.pressedTabBarScale : 1)
        .offset(y: selectionDragState != nil ? GlassTabBarMetrics.pressedTabBarYOffset : 0)
        .shadow(
            color: Color.black.opacity(selectionDragState != nil ? 0.2 : 0),
            radius: selectionDragState != nil ? 18 : 0,
            x: 0,
            y: selectionDragState != nil ? 10 : 0
        )
        .animation(
            isLayoutAnimationEnabled ? GlassTabBarMetrics.selectionAnimation : nil,
            value: selectionDragState != nil
        )
        .onAppear {
            Task { @MainActor in
                await Task.yield()
                isLayoutAnimationEnabled = true
            }
        }
        .onDisappear {
            isLayoutAnimationEnabled = false
            lensLandingTask?.cancel()
        }
        .onChange(of: selectionDragState) { old, new in
            if new != nil {
                lensLandingTask?.cancel()
                withAnimation(GlassTabBarMetrics.selectionAnimation) {
                    lensMotion = .pressed
                }
            } else if old != nil {
                scheduleLensLanding()
            }
        }
        .onChange(of: selectedTab) { old, new in
            guard old != new else { return }
            guard selectionDragState == nil else { return }

            lensLandingTask?.cancel()
            withAnimation(GlassTabBarSelectionAnimation.lensTravel) {
                lensMotion = .traveling
            }
            scheduleLensLanding()
        }
    }

    @ViewBuilder
    private func lensRepresentable(
        layout: GlassTabBarLensLayout,
        liftOutset: CGFloat,
        animate: Bool
    ) -> some View {
        Group {
            if TabBarLiquidLensView.shouldUseNativeLens {
                TabBarLiquidLensRepresentable(
                    lensWidth: layout.width,
                    lensHeight: layout.height,
                    selectionOrigin: layout.selectionOrigin,
                    selectionSize: layout.selectionSize,
                    isLifted: isLensLifted,
                    liftedInset: liftOutset,
                    animate: animate
                )
            } else {
                TabBarFallbackLens(
                    width: layout.width,
                    height: layout.height,
                    isLifted: isLensLifted
                )
            }
        }
        .frame(width: layout.width, height: layout.height)
        .offset(x: layout.x, y: layout.y)
    }

    private func scheduleLensLanding() {
        lensLandingTask?.cancel()
        lensLandingTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled else { return }

            withAnimation(GlassTabBarSelectionAnimation.lensLanding) {
                lensMotion = .landing
            }

            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled else { return }

            withAnimation(GlassTabBarSelectionAnimation.lensLanding) {
                lensMotion = .idle
            }
        }
    }
}

private struct TabBarItemLabel: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let contentHorizontalPadding: CGFloat

    private var tint: Color {
        isSelected ? TabBarColors.selected : TabBarColors.unselected
    }

    var body: some View {
        VStack(spacing: 1) {
            Image(systemName: systemImage)
                .font(.system(size: 23, weight: .regular))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)

            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .allowsTightening(true)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, contentHorizontalPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    MainTabBarView()
}
