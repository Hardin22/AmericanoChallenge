//
//  ColorExtensions.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI

extension Color {
    
    /// Hex color initializer
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
    
    /// Neomorphic background color
    static var neomorphicBackground: Color {
        Constants.Neomorphic.backgroundColor
    }
    
    /// Neomorphic light shadow
    static var neomorphicLightShadow: Color {
        Constants.Neomorphic.lightShadow
    }
    
    /// Neomorphic dark shadow
    static var neomorphicDarkShadow: Color {
        Constants.Neomorphic.darkShadow
    }
    
    /// Primary text color
    static var primaryText: Color {
        Constants.Neomorphic.primaryText
    }
    
    /// Secondary text color
    static var secondaryText: Color {
        Constants.Neomorphic.secondaryText
    }
    
    /// Accent color
    static var accentPrimary: Color {
        Constants.Neomorphic.accentColor
    }
}
