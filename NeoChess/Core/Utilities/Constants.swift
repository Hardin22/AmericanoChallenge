//
//  Constants.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation
import SwiftUI
import Combine

enum Constants {
    
    // MARK: - App Configuration
    enum App {
        static let name = "NeoChess"
        static let version = "1.0.0"
    }
    
    // MARK: - UserDefaults Keys
    enum UserDefaultsKeys {
        static let isUserAuthenticated = "isUserAuthenticated"
        static let userID = "userID"
        static let userEmail = "userEmail"
    }
    
    // MARK: - Firebase Collections
    enum FirebaseCollections {
        static let users = "users"
        static let games = "games"
        static let moves = "moves"
    }
    
    // MARK: - Neomorphic Design System
    enum Neomorphic {
        // Background color - soft light blue-gray (more interesting than plain white)
        static let backgroundColor = Color(red: 0.93, green: 0.94, blue: 0.97)
        
        // Shadow colors
        static let lightShadow = Color.white.opacity(0.95)
        static let darkShadow = Color(red: 0.7, green: 0.72, blue: 0.82).opacity(0.3)
        
        // Shadow parameters
        static let shadowRadius: CGFloat = 8
        static let shadowOffset: CGFloat = 6
        
        // Corner radius
        static let cornerRadius: CGFloat = 20
        
        // Colors
        static let primaryText = Color(red: 0.2, green: 0.2, blue: 0.28)
        static let secondaryText = Color(red: 0.5, green: 0.52, blue: 0.6)
        static let accentColor = Color(red: 0.26, green: 0.52, blue: 0.96)
        
        // Card background (slightly lighter than main background)
        static let cardBackground = Color(red: 0.95, green: 0.96, blue: 0.98)
    }
    
    // MARK: - Animation
    enum Animation {
        static let defaultDuration: Double = 0.3
        static let springResponse: Double = 0.5
        static let springDamping: Double = 0.7
    }
    
    // MARK: - Spacing
    enum Spacing {
        static let tiny: CGFloat = 4
        static let extraSmall: CGFloat = 6
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let extraLarge: CGFloat = 32
    }
    
    // MARK: - UI
    enum UI {
        static let cornerRadius: CGFloat = 20
    }
}
