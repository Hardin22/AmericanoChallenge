//
//  ViewExtensions.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI

extension View {
    
    /// Applies a neomorphic pressed effect
    func neomorphicPressed(_ isPressed: Bool) -> some View {
        self
            .scaleEffect(isPressed ? 0.96 : 1.0)
            .animation(.spring(response: Constants.Animation.springResponse, 
                             dampingFraction: Constants.Animation.springDamping), 
                      value: isPressed)
    }
    
    /// Adds neomorphic shadow effect (raised)
    func neomorphicShadow(isPressed: Bool = false) -> some View {
        self
            .shadow(
                color: isPressed ? .neomorphicDarkShadow.opacity(0.1) : .neomorphicLightShadow,
                radius: isPressed ? Constants.Neomorphic.shadowRadius / 2 : Constants.Neomorphic.shadowRadius,
                x: isPressed ? -2 : -Constants.Neomorphic.shadowOffset,
                y: isPressed ? -2 : -Constants.Neomorphic.shadowOffset
            )
            .shadow(
                color: isPressed ? .neomorphicLightShadow.opacity(0.1) : .neomorphicDarkShadow,
                radius: isPressed ? Constants.Neomorphic.shadowRadius / 2 : Constants.Neomorphic.shadowRadius,
                x: isPressed ? 2 : Constants.Neomorphic.shadowOffset,
                y: isPressed ? 2 : Constants.Neomorphic.shadowOffset
            )
    }
    
    /// Adds neomorphic inset shadow effect (pressed/concave)
    func neomorphicInsetShadow() -> some View {
        self
            .overlay(
                RoundedRectangle(cornerRadius: Constants.Neomorphic.cornerRadius)
                    .stroke(Color.neomorphicDarkShadow, lineWidth: 1)
                    .blur(radius: 2)
                    .offset(x: 2, y: 2)
                    .mask(RoundedRectangle(cornerRadius: Constants.Neomorphic.cornerRadius))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Constants.Neomorphic.cornerRadius)
                    .stroke(Color.neomorphicLightShadow, lineWidth: 1)
                    .blur(radius: 2)
                    .offset(x: -2, y: -2)
                    .mask(RoundedRectangle(cornerRadius: Constants.Neomorphic.cornerRadius))
            )
    }
    
    /// Convenience modifier to hide keyboard
    func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
