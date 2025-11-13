//
//  RootView.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI

/// Root view that manages navigation based on authentication state
struct RootView: View {
    
    @EnvironmentObject private var authService: AuthenticationService
    
    var body: some View {
        Group {
            switch authService.authenticationState {
            case .authenticated:
                HomeView()
                    .transition(.opacity.combined(with: .scale))
                
            case .authenticating:
                // Show loading state during authentication
                loadingView
                    .transition(.opacity)
                
            case .unauthenticated:
                LoginView()
                    .transition(.opacity.combined(with: .scale))
            }
        }
        .animation(.easeInOut(duration: 0.3), value: authService.authenticationState)
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        ZStack {
            Color.neomorphicBackground
                .ignoresSafeArea()
            
            VStack(spacing: Constants.Spacing.large) {
                // Logo
                ZStack {
                    Circle()
                        .fill(Color.neomorphicBackground)
                        .frame(width: 120, height: 120)
                        .neomorphicShadow()
                    
                    Image(systemName: "crown.fill")
                        .font(.system(size: 50))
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
                
                ProgressView()
                    .scaleEffect(1.2)
                    .tint(.accentPrimary)
            }
        }
    }
}

// MARK: - Preview
#Preview("Authenticated") {
    RootView()
        .environmentObject({
            let service = AuthenticationService()
            return service
        }())
}

#Preview("Unauthenticated") {
    RootView()
        .environmentObject(AuthenticationService())
}
