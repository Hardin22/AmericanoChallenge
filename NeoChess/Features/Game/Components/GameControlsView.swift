//
//  GameControlsView.swift
//  NeoChess
//
//  Created by Francesco Albano on 05/11/25.
//

import SwiftUI
import Neumorphic

/// Reusable game controls component (resign, draw, etc.)
struct GameControlsView: View {
    
    let onResign: () -> Void
    let onOfferDraw: () -> Void
    let onNavigateBack: () -> Void
    let onNavigateForward: () -> Void
    let drawOfferPending: Bool // Se c'è una richiesta di patta in attesa
    let drawOfferDenied: Bool // Se la richiesta di patta è stata rifiutata
    
    var body: some View {
        HStack(spacing: Constants.Spacing.large) {
            // Resign button
            controlButton(
                icon: "flag.fill",
                title: "Resign",
                color: .gray,
                action: onResign
            )
            
            // Draw offer button (con stato)
            drawButton()
            
            // Navigate back button
            controlButton(
                icon: "chevron.left",
                title: "Back",
                color: .gray,
                action: onNavigateBack
            )
            
            // Navigate forward button
            controlButton(
                icon: "chevron.right",
                title: "Next",
                color: .gray,
                action: onNavigateForward
            )
        }
    }
    
    // MARK: - Draw Button (con stati)
    
    @ViewBuilder
    private func drawButton() -> some View {
        Button {
            if !drawOfferPending {
                onOfferDraw()
            }
        } label: {
            VStack(spacing: 8) {
                // Round button
                ZStack {
                    Circle()
                        .fill(Color.Neumorphic.main)
                        .frame(width: 60, height: 60)
                        .softOuterShadow()
                    
                    if drawOfferPending {
                        // Animazione 3 puntini
                        HStack(spacing: 3) {
                            ForEach(0..<3) { index in
                                Circle()
                                    .fill(Color.gray)
                                    .frame(width: 5, height: 5)
                                    .opacity(0.3)
                                    .animation(
                                        Animation.easeInOut(duration: 0.6)
                                            .repeatForever()
                                            .delay(Double(index) * 0.2),
                                        value: drawOfferPending
                                    )
                            }
                        }
                    } else {
                        Image(systemName: "equal.circle.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.gray)
                    }
                }
                
                // Label below
                Text(drawOfferDenied ? "Denied" : "Draw")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(drawOfferDenied ? .red : .gray)
            }
        }
        .disabled(drawOfferPending)
    }
    
    // MARK: - Control Button
    
    private func controlButton(
        icon: String,
        title: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                // Round button
                ZStack {
                    Circle()
                        .fill(Color.Neumorphic.main)
                        .frame(width: 60, height: 60)
                        .softOuterShadow()
                    
                    Image(systemName: icon)
                        .font(.system(size: 24))
                        .foregroundColor(color)
                }
                
                // Label below
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(color)
            }
        }
    }
}

// MARK: - Preview

#Preview("Game Controls") {
    ZStack {
        Color.neomorphicBackground.ignoresSafeArea()
        GameControlsView(
            onResign: { print("Resign tapped") },
            onOfferDraw: { print("Draw offered") },
            onNavigateBack: { print("Navigate back") },
            onNavigateForward: { print("Navigate forward") },
            drawOfferPending: false,
            drawOfferDenied: false
        )
        .padding()
    }
}

#Preview("Game Controls - Dark") {
    ZStack {
        Color.black.ignoresSafeArea()
        GameControlsView(
            onResign: { print("Resign tapped") },
            onOfferDraw: { print("Draw offered") },
            onNavigateBack: { print("Navigate back") },
            onNavigateForward: { print("Navigate forward") },
            drawOfferPending: false,
            drawOfferDenied: false
        )
        .padding()
    }
}
