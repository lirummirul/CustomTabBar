//
//  AppTab.swift
//  CustomTabBar
//
//  Created by Лада on 20.07.2026.
//

import SwiftUI

enum AppTab: Int, CaseIterable, Hashable {
    case home
    case cart
    case chats
    case profile

    var title: String {
        switch self {
        case .home: return "Home"
        case .cart: return "Cart"
        case .chats: return "Chats"
        case .profile: return "Profile"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house"
        case .cart: return "cart"
        case .chats: return "bubble.left"
        case .profile: return "person"
        }
    }

    var backgroundColor: Color {
        switch self {
        case .home: return Color(red: 0.93, green: 0.45, blue: 0.42)
        case .cart: return Color(red: 0.98, green: 0.75, blue: 0.35)
        case .chats: return Color(red: 0.42, green: 0.78, blue: 0.55)
        case .profile: return Color(red: 0.45, green: 0.62, blue: 0.95)
        }
    }
}
