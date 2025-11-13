//
//  TimeControlCard.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI

/// Neomorphic card for selecting a time control
struct TimeControlCard: View {
    
    let timeControl: TimeControl
    let isSelected: Bool
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            Text(timeControl.displayText)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .foregroundColor(isSelected ? .white : .primaryText)
                .frame(maxWidth: .infinity)
                .frame(height: 80)
                .background(
                    RoundedRectangle(cornerRadius: Constants.Neomorphic.cornerRadius)
                        .fill(isSelected ? Constants.Neomorphic.accentColor : Constants.Neomorphic.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Constants.Neomorphic.cornerRadius)
                        .stroke(isSelected ? Constants.Neomorphic.accentColor.opacity(0.3) : Color.clear, lineWidth: 2)
                )
                .if(!isSelected) { view in
                    view.neomorphicShadow(isPressed: isPressed)
                }
                .if(isSelected) { view in
                    view.shadow(color: Constants.Neomorphic.accentColor.opacity(0.4), radius: 10, x: 0, y: 5)
                }
        }
        .buttonStyle(TimeControlButtonStyle(isPressed: $isPressed, isSelected: isSelected))
    }
}

// MARK: - Button Style
private struct TimeControlButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool
    let isSelected: Bool
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { oldValue, newValue in
                if !isSelected {
                    isPressed = newValue
                }
            }
    }
}

// MARK: - View Extension for Conditional Modifiers
extension View {
    @ViewBuilder
    func `if`<Transform: View>(_ condition: Bool, transform: (Self) -> Transform) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

// MARK: - Preview
#Preview {
    ZStack {
        Color.neomorphicBackground
            .ignoresSafeArea()
        
        VStack(spacing: Constants.Spacing.medium) {
            TimeControlCard(
                timeControl: TimeControl(minutes: 5, increment: 3),
                isSelected: false
            ) {
                print("Selected 5+3")
            }
            
            TimeControlCard(
                timeControl: TimeControl(minutes: 10, increment: 0),
                isSelected: true
            ) {
                print("Selected 10+0")
            }
        }
        .padding()
    }
}
