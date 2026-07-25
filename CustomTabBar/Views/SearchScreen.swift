//
//  SearchScreen.swift
//  CustomTabBar
//
//  Created by Лада on 20.07.2026.
//

import SwiftUI

struct SearchScreen: View {
    var body: some View {
        ZStack {
            Color(red: 0.72, green: 0.55, blue: 0.92)
                .ignoresSafeArea()

            Text("Search")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
        }
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        SearchScreen()
    }
}
