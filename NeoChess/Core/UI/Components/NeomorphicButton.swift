//
//  NeomorphicButton.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI

struct NeomorphicButton<Label: View>: View {
    
    let action: () -> Void
    let label: () -> Label
    
    @State private var isPressed = false
    
    init(action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.action = action
        self.label = label
    }
    
    var body: some View {
        Button(action: action) {
            label()
                .padding(.horizontal, Constants.Spacing.large)
                .padding(.vertical, Constants.Spacing.medium)
                .background(
                    RoundedRectangle(cornerRadius: Constants.Neomorphic.cornerRadius)
                        .fill(Color.neomorphicBackground)
                )
                .neomorphicShadow(isPressed: isPressed)
        }
        .buttonStyle(NeomorphicButtonStyle(isPressed: $isPressed))
    }
}

// MARK: - Button Style
private struct NeomorphicButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .neomorphicPressed(configuration.isPressed)
            .onChange(of: configuration.isPressed) { oldValue, newValue in
                isPressed = newValue
            }
    }
}

// MARK: - Convenience Initializers
extension NeomorphicButton where Label == Text {
    init(_ title: String, action: @escaping () -> Void) {
        self.action = action
        self.label = {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.primaryText)
        }
    }
}

// MARK: - Preview
#Preview {
    ZStack {
        Color.neomorphicBackground
            .ignoresSafeArea()
        
        VStack(spacing: Constants.Spacing.large) {
            NeomorphicButton("Click Me") {
                print("Button tapped")
            }
            
            NeomorphicButton {
                print("Custom button tapped")
            } label: {
                HStack {
                    Image(systemName: "star.fill")
                    Text("Custom Label")
                }
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.accentPrimary)
            }
        }
    }
}
