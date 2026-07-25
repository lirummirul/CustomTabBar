# CustomTabBar

A SwiftUI example: a **native tab bar** next to a **custom** one that closely matches the system look (Liquid Glass / iOS 26).

The native tab bar has a limitation: it is designed to span the full screen width. Any “side button” in the public API either becomes another tab (`Tab` / `Tab(role: .search)`) or sits **above** the bar (`tabViewBottomAccessory`) — not beside a shortened tab strip in the same row.

In the custom version, the Search button sits **next to** the main bar and stays a separate element: tabs on their own, the button on its own.

> This is an educational demo, not a production library. Feel free to explore the code and adapt it for your own projects.

<p align="center">
  <img src="NativeTabBar.gif" width="45%" alt="Native Tab Bar" />
  &nbsp;&nbsp;
  <img src="CustomTabBar.gif" width="45%" alt="Custom Tab Bar" />
</p>

---

## Three main files

`MainTabBarView`, `InteractiveGlassTabBar`, `TabBarLiquidLensView`.

The liquid lens / tab interaction logic is partially based on the open-source [Telegram-iOS](https://github.com/telegrammessenger/Telegram-iOS) code.

---

## `MainTabBarView`

This is the app’s main structure: all tabs and the custom tab bar are assembled here. At the bottom, via `safeAreaInset`, there is a two-part panel — the tab strip and a separate Search button on the right. The button is not part of the tab list: it opens search through `navigationDestination`. A regular `TabView` sits alongside for comparison; the toggle on Home simply shows one branch or the other.

`GlassInteractiveTabBarStrip` is the glass tab strip itself. It draws a capsule with `glassEffect`, lays out two identical rows of icons (unselected and selected colors), and cuts/reveals them through the lens mask so the color travels with the selection. On top sit the lens and a UIKit layer for gestures; on press and drag, the bar and the selected item scale up slightly.

Lens motion lives here in `GlassTabBarLensMotion`: `idle` — at rest, `pressed` — finger on the bar, `traveling` — selection moves to another tab without a drag, `landing` — a short settle back to rest. This drives whether the lens is lifted and how it animates.

---

## `InteractiveGlassTabBar`

This file does not contain the full bar layout — only the geometry, gestures, and helpers the strip uses while the selection moves.

`TabSelectionMetrics` knows the strip width, tab count, and insets, and can tell which index is under the finger. `TabSelectionDragState` stores where the gesture started and where the finger is now. `GlassTabBarLensLayout` computes the lens position and size (`x`, `width`, `centerX`) from the selected tab or drag and keeps it from leaving the edges. Size constants and spring animations live in `GlassTabBarMetrics` and `GlassTabBarSelectionAnimation`.

A plain SwiftUI `DragGesture` is not enough: control is needed from the first touch. That is why there is a custom `TabSelectionRecognizer`, a hit-test view, and the `TabSelectionGestureOverlay` bridge. The began / changed / ended / cancelled phases are handled by `applyTabSelectionGesture`: it updates the drag state and selects a tab on release.

If the system liquid lens is not used, `TabBarFallbackLens` is drawn at the same coordinates — a simple capsule. `TabBarLiquidLensRepresentable` is the UIKit bridge: it passes size, lift, and animation into `TabBarLiquidLensView`.

---

## `TabBarLiquidLensView`

This is the UIKit “selection drop” layer — what makes the custom bar closest to the system look on iOS 26. At runtime it creates the private `_UILiquidLensView`: a resting background when idle, lift on press/drag, and position updates with the finger or the selected tab.

Alongside it: `TabBarLensTransition` animates frame and alpha, `RestingBackgroundView` handles the resting background, and a display link runs while the lens is lifted so the center stays in sync with the layout. The `prefersNativeLiquidLens` flag enables the system lens; if it is off or the class is missing, the strip falls back to `TabBarFallbackLens`.

> `_UILiquidLensView` is a private API. Shipping an app with this code may lead to App Review rejection under [Guideline 2.5.1](https://developer.apple.com/app-store/review/guidelines/#software-requirements) (Private APIs). Use this approach with caution.

