//
//  LoginView.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI

/// Welcome screen with Sign in with Apple
struct LoginView: View {
    
    @StateObject private var viewModel = AuthViewModel()
    
    var body: some View {
        ZStack {
            // Background
            Color.neomorphicBackground
                .ignoresSafeArea()
            
            VStack(spacing: Constants.Spacing.extraLarge) {
                Spacer()
                
                // Logo Section
                logoSection
                
                Spacer()
                
                // Sign In Button
                signInSection
                
                Spacer()
                    .frame(height: 60)
            }
            .padding(.horizontal, Constants.Spacing.extraLarge)
            
            // Loading overlay
            if viewModel.isLoading {
                loadingOverlay
            }
        }
    }
    
    // MARK: - Logo Section
    
    private var logoSection: some View {
        VStack(spacing: Constants.Spacing.large) {
            // Logo container with neomorphic effect
            ZStack {
                Circle()
                    .fill(Color.neomorphicBackground)
                    .frame(width: 160, height: 160)
                    .neomorphicShadow()
                
                // Placeholder for logo image
                // Replace with actual logo asset
                Image(systemName: "crown.fill")
                    .font(.system(size: 70))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color.accentPrimary,
                                Color.accentPrimary.opacity(0.7)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            
            // App name
            Text("NeoChess")
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .foregroundColor(.primaryText)
            
            // Subtitle
            Text("Modern Chess Experience")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.secondaryText)
        }
    }
    
    // MARK: - Sign In Section
    
    private var signInSection: some View {
        VStack(spacing: Constants.Spacing.medium) {
            GoogleSignInButton {
                viewModel.signInWithGoogle()
            }
            
            // Privacy note
            Text("By signing in, you agree to our Terms & Privacy Policy")
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Constants.Spacing.small)
        }
    }
    
    // MARK: - Loading Overlay
    
    private var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.2)
                .ignoresSafeArea()
            
            NeomorphicCard(cornerRadius: 25, padding: Constants.Spacing.large) {
                VStack(spacing: Constants.Spacing.medium) {
                    ProgressView()
                        .scaleEffect(1.2)
                        .tint(.accentPrimary)
                    
                    Text("Signing in...")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primaryText)
                }
                .frame(width: 150, height: 150)
            }
        }
    }
}

// MARK: - Preview
#Preview {
    LoginView()
}
