//
//  GamePopupView.swift
//  NeoChess
//
//  Created by Francesco Albano on 08/11/25.
//

import SwiftUI
import Neumorphic

/// Configurazione per il popup di gioco
struct GamePopupConfig {
    let title: String
    let message: String
    let icon: String              // SF Symbol name
    let iconColor: Color
    let primaryButtonText: String
    let secondaryButtonText: String?
    let onPrimaryAction: () -> Void
    let onSecondaryAction: (() -> Void)?
    
    enum PopupType {
        case drawOffer          // Offerta di patta ricevuta
        case gameResult         // Risultato finale
        case confirmation       // Conferma azione
    }
    
    // MARK: - Factory Methods
    
    /// Popup per offerta di patta ricevuta
    static func drawOfferReceived(
        onAccept: @escaping () -> Void,
        onDecline: @escaping () -> Void
    ) -> GamePopupConfig {
        GamePopupConfig(
            title: "Draw Offer",
            message: "Your opponent has offered a draw",
            icon: "hand.raised.fill",
            iconColor: .blue,
            primaryButtonText: "Accept",
            secondaryButtonText: "Decline",
            onPrimaryAction: onAccept,
            onSecondaryAction: onDecline
        )
    }
    
    /// Popup per vittoria
    static func victory(
        message: String,
        onDismiss: @escaping () -> Void
    ) -> GamePopupConfig {
        GamePopupConfig(
            title: "You Won!",
            message: message,
            icon: "crown.fill",
            iconColor: Color(red: 0.95, green: 0.77, blue: 0.06), // Gold neutro
            primaryButtonText: "OK",
            secondaryButtonText: nil,
            onPrimaryAction: onDismiss,
            onSecondaryAction: nil
        )
    }
    
    /// Popup per sconfitta
    static func defeat(
        message: String,
        onDismiss: @escaping () -> Void
    ) -> GamePopupConfig {
        GamePopupConfig(
            title: "You Lost",
            message: message,
            icon: "xmark.circle.fill",
            iconColor: Color(red: 0.5, green: 0.5, blue: 0.5), // Grigio neutro
            primaryButtonText: "OK",
            secondaryButtonText: nil,
            onPrimaryAction: onDismiss,
            onSecondaryAction: nil
        )
    }
    
    /// Popup per patta
    static func draw(
        message: String,
        onDismiss: @escaping () -> Void
    ) -> GamePopupConfig {
        GamePopupConfig(
            title: "Draw",
            message: message,
            icon: "equal.circle.fill",
            iconColor: Color(red: 0.6, green: 0.6, blue: 0.6), // Grigio neutro
            primaryButtonText: "OK",
            secondaryButtonText: nil,
            onPrimaryAction: onDismiss,
            onSecondaryAction: nil
        )
    }
    
    /// Popup di conferma abbandono
    static func resignConfirmation(
        onConfirm: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) -> GamePopupConfig {
        GamePopupConfig(
            title: "Resign Game",
            message: "Are you sure you want to resign? You will lose the game.",
            icon: "flag.fill",
            iconColor: Color(red: 0.5, green: 0.5, blue: 0.5), // Grigio neutro
            primaryButtonText: "Resign",
            secondaryButtonText: "Cancel",
            onPrimaryAction: onConfirm,
            onSecondaryAction: onCancel
        )
    }
}

/// Popup generico per eventi di gioco
struct GamePopupView: View {
    
    let config: GamePopupConfig
    @Binding var isPresented: Bool
    
    @State private var scale: CGFloat = 0.8
    @State private var opacity: Double = 0
    
    init(
        config: GamePopupConfig,
        isPresented: Binding<Bool>
    ) {
        self.config = config
        self._isPresented = isPresented
    }
    
    var body: some View {
        ZStack {
            // Overlay semi-trasparente neomorfico
            Color.Neumorphic.main.opacity(0.95)
                .ignoresSafeArea()
                .onTapGesture {
                    // Prevent dismiss on tap
                }
            
            // Popup card neomorfico
            VStack(spacing: 28) {
                // Icon con cerchio neomorfico
                ZStack {
                    Circle()
                        .fill(Color.Neumorphic.main)
                        .frame(width: 100, height: 100)
                        .softOuterShadow()
                    
                    Image(systemName: config.icon)
                        .font(.system(size: 44, weight: .medium))
                        .foregroundColor(config.iconColor)
                }
                .padding(.top, 8)
                
                VStack(spacing: 12) {
                    // Title
                    Text(config.title)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(.primary)
                    
                    // Message
                    Text(config.message)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                
                // Buttons
                VStack(spacing: 14) {
                    // Primary button (neomorfico)
                    Button(action: {
                        config.onPrimaryAction()
                        if config.secondaryButtonText == nil {
                            // Auto-dismiss per popup con solo OK button
                            isPresented = false
                        }
                    }) {
                        Text(config.primaryButtonText)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                    }
                    .softButtonStyle(RoundedRectangle(cornerRadius: 14), pressedEffect: .hard)
                    
                    // Secondary button (if present)
                    if let secondaryText = config.secondaryButtonText,
                       let secondaryAction = config.onSecondaryAction {
                        Button(action: {
                            secondaryAction()
                        }) {
                            Text(secondaryText)
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 34)
                        }
                        .softButtonStyle(RoundedRectangle(cornerRadius: 14), pressedEffect: .hard)
                    }
                }
                .padding(.horizontal, 8)
            }
            .padding(32)
            .frame(width: 340)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.Neumorphic.main)
                    .softOuterShadow(darkShadow: Color.black.opacity(0.3), lightShadow: Color.white.opacity(0.7), offset: 8, radius: 16)
            )
            .scaleEffect(scale)
            .opacity(opacity)
        }
        .onAppear {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                scale = 1.0
                opacity = 1.0
            }
        }
    }
}
