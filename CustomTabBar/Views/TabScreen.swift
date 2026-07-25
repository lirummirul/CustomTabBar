//
//  TabScreen.swift
//  CustomTabBar
//
//  Created by Лада on 20.07.2026.
//

import SwiftUI

struct TabScreen: View {
    let tab: AppTab
    @Binding var usesCustomTabBar: Bool

    private let contentTopPadding: CGFloat = 180

    var body: some View {
        ZStack {
            tab.backgroundColor
                .ignoresSafeArea()

            VStack(spacing: 24) {
                Text(tab.title)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))

                if tab == .home {
                    Toggle(isOn: customTabBarToggleBinding) {
                        Text(usesCustomTabBar ? "Custom Tab Bar" : "Native Tab Bar")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.black)
                    }
                    .tint(.black)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.horizontal, 32)
                }

                Spacer(minLength: 0)
            }
            .padding(.top, contentTopPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private var customTabBarToggleBinding: Binding<Bool> {
        Binding(
            get: { usesCustomTabBar },
            set: { newValue in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    usesCustomTabBar = newValue
                }
            }
        )
    }
}
