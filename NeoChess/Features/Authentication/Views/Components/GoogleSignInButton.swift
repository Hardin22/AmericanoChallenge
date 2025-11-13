//
//  GoogleSignInButton.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI

/// Neomorphic styled Google Sign In button
struct GoogleSignInButton: View {
    
    let action: () -> Void
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: Constants.Spacing.medium) {
                // Google icon
                Image(systemName: "g.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                
                Text("Sign in with Google")
                    .font(.system(size: 17, weight: .semibold))
            }
            .foregroundColor(.primaryText)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Constants.Spacing.large)
            .padding(.vertical, Constants.Spacing.medium)
            .background(
                RoundedRectangle(cornerRadius: Constants.Neomorphic.cornerRadius)
                    .fill(Color.neomorphicBackground)
            )
            .neomorphicShadow(isPressed: isPressed)
        }
        .buttonStyle(GoogleSignInButtonStyle(isPressed: $isPressed))
    }
}

// MARK: - Button Style
private struct GoogleSignInButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .neomorphicPressed(configuration.isPressed)
            .onChange(of: configuration.isPressed) { oldValue, newValue in
                isPressed = newValue
            }
    }
}

// MARK: - Preview
#Preview {
    ZStack {
        Color.neomorphicBackground
            .ignoresSafeArea()
        
        GoogleSignInButton {
            print("Google Sign In tapped")
        }
        .padding()
    }
}
