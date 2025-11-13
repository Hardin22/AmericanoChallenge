//
//  NeomorphicBackground.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI

/// A modifier that applies a neomorphic background to any view
struct NeomorphicBackground: ViewModifier {
    
    var cornerRadius: CGFloat = Constants.Neomorphic.cornerRadius
    var isPressed: Bool = false
    
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.neomorphicBackground)
                    .neomorphicShadow(isPressed: isPressed)
            )
    }
}

extension View {
    func neomorphicBackground(cornerRadius: CGFloat = Constants.Neomorphic.cornerRadius, isPressed: Bool = false) -> some View {
        self.modifier(NeomorphicBackground(cornerRadius: cornerRadius, isPressed: isPressed))
    }
}

// MARK: - Neomorphic Card
struct NeomorphicCard<Content: View>: View {
    
    let content: () -> Content
    var cornerRadius: CGFloat = Constants.Neomorphic.cornerRadius
    var padding: CGFloat = Constants.Spacing.medium
    
    init(cornerRadius: CGFloat = Constants.Neomorphic.cornerRadius,
         padding: CGFloat = Constants.Spacing.medium,
         @ViewBuilder content: @escaping () -> Content) {
        self.cornerRadius = cornerRadius
        self.padding = padding
        self.content = content
    }
    
    var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.neomorphicBackground)
            )
            .neomorphicShadow()
    }
}

// MARK: - Preview
#Preview {
    ZStack {
        Color.neomorphicBackground
            .ignoresSafeArea()
        
        VStack(spacing: Constants.Spacing.large) {
            // Simple neomorphic background
            Text("Simple Background")
                .font(.headline)
                .foregroundColor(.primaryText)
                .padding()
                .neomorphicBackground()
            
            // Neomorphic card
            NeomorphicCard {
                VStack(alignment: .leading, spacing: Constants.Spacing.small) {
                    Text("Card Title")
                        .font(.headline)
                        .foregroundColor(.primaryText)
                    
                    Text("This is a neomorphic card with custom content")
                        .font(.subheadline)
                        .foregroundColor(.secondaryText)
                }
            }
        }
        .padding()
    }
}
