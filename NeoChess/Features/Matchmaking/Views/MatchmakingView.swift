//
//  MatchmakingView.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI
import FirebaseAuth
import Neumorphic

/// View shown while searching for an opponent
struct MatchmakingView: View {
    
    @StateObject private var matchmakingService = MatchmakingService()
    @EnvironmentObject private var authService: AuthenticationService
    @Environment(\.dismiss) private var dismiss
    
    let timeControl: TimeControl
    
    @State private var navigateToGame = false
    @State private var gameId: String?
    
    var body: some View {
        ZStack {
            Color.Neumorphic.main
                .ignoresSafeArea()
            
            VStack(spacing: Constants.Spacing.extraLarge) {
                Spacer()
                
                // Searching animation
                searchingAnimation
                
                // Status text
                statusText
                
                Spacer()
                
                // Cancel button
                cancelButton
            }
            .padding(Constants.Spacing.large)
        }
        .navigationBarHidden(true)
        .task {
            await startMatchmaking()
        }
        .onChange(of: matchmakingService.matchmakingState) { _, newState in
            if case .found(let foundGameId) = newState {
                gameId = foundGameId
                navigateToGame = true
            }
        }
        .navigationDestination(isPresented: $navigateToGame) {
            if let gameId = gameId {
                GameView(gameId: gameId)
                    .navigationBarBackButtonHidden(true)
            }
        }
    }
    
    // MARK: - Searching Animation
    
    private var searchingAnimation: some View {
        ZStack {
            // Outer pulse circle
            Circle()
                .stroke(Color.secondary.opacity(0.2), lineWidth: 2)
                .frame(width: 200, height: 200)
                .scaleEffect(pulseAnimation ? 1.2 : 1.0)
                .opacity(pulseAnimation ? 0 : 1)
            
            // Middle pulse circle
            Circle()
                .stroke(Color.secondary.opacity(0.3), lineWidth: 2)
                .frame(width: 180, height: 180)
                .scaleEffect(pulseAnimation ? 1.15 : 1.0)
                .opacity(pulseAnimation ? 0 : 1)
            
            // Large neumorphic circle with inner shadow
            Circle()
                .fill(Color.Neumorphic.main)
                .frame(width: 160, height: 160)
                .softInnerShadow(Circle(), darkShadow: Color.black.opacity(0.2), lightShadow: Color.white.opacity(0.5), spread: 0.05, radius: 5)
            
            // Profile photo in the center with drop shadow
            if let photoURL = authService.currentUser?.photoURL {
                AsyncImage(url: photoURL) { image in
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(width: 100, height: 100)
                        .clipShape(Circle())
                } placeholder: {
                    Image(systemName: "person.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.gray)
                        .frame(width: 100, height: 100)
                }
                .shadow(color: Color.black.opacity(0.5), radius: 8, x: 5, y: 5)
            } else {
                ZStack {
                    Image(systemName: "person.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.gray)
                }
                .frame(width: 100, height: 100)
                .background(Circle().fill(Color.gray.opacity(0.2)))
                .shadow(color: Color.black.opacity(0.5), radius: 8, x: 5, y: 5)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: false)) {
                pulseAnimation = true
            }
        }
    }
    
    @State private var pulseAnimation = false
    
    // MARK: - Status Text
    
    private var statusText: some View {
        VStack(spacing: Constants.Spacing.small) {
            HStack(spacing: 4) {
                Text("Searching for opponent")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primaryText)
                
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { index in
                        Text(".")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.primaryText)
                            .opacity(dotOpacity)
                            .animation(
                                .easeInOut(duration: 0.6)
                                .repeatForever()
                                .delay(Double(index) * 0.2),
                                value: dotOpacity
                            )
                    }
                }
            }
            
            Text("Time Control: \(timeControl.displayText)")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.secondaryText)
            
            if case .error(let message) = matchmakingService.matchmakingState {
                Text("Error: \(message)")
                    .font(.system(size: 14))
                    .foregroundColor(.red)
                    .padding(.top, Constants.Spacing.small)
            }
        }
        .onAppear {
            dotOpacity = 0.3
        }
    }
    
    @State private var dotOpacity: Double = 1.0
    
    // MARK: - Cancel Button
    
    private var cancelButton: some View {
        Button(action: {
            Task {
                await matchmakingService.cancelMatchmaking()
                dismiss()
            }
        }) {
            Text("Cancel")
                .font(.system(size: 18, weight: .semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 55)
        }
        .softButtonStyle(RoundedRectangle(cornerRadius: 16), pressedEffect: .hard)
    }
    
    // MARK: - Actions
    
    private func startMatchmaking() async {
        guard let user = authService.currentUser else { return }
        
        await matchmakingService.startMatchmaking(
            userId: user.uid,
            displayName: user.displayName ?? "Chess Player",
            photoURL: user.photoURL?.absoluteString,
            timeControl: timeControl
        )
    }
}

// MARK: - Preview
#Preview {
    NavigationStack {
        MatchmakingView(timeControl: TimeControl(minutes: 5, increment: 3))
            .environmentObject(AuthenticationService())
    }
}
