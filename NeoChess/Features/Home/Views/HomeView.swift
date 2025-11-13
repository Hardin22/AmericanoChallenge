//
//  HomeView.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI
import FirebaseAuth
import Neumorphic

/// Main home screen after authentication
struct HomeView: View {
    
    
    @EnvironmentObject private var authService: AuthenticationService
    @State private var selectedTimeControl: TimeControl?
    @State private var showMatchmaking = false
    
    private let timeControls = TimeControl.popular
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.Neumorphic.main
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Logo at the top
                    Image("app-logo")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 80)
                        .padding(.top, 60)
                    
                    Spacer()
                    
                    VStack(spacing: Constants.Spacing.large) {
                        // User Profile Section
                        userProfileSection
                        
                        // Time Control Selection
                        timeControlSection
                        
                        // Find Match Button
                        findMatchButton
                    }
                    .padding(.horizontal, Constants.Spacing.large)
                    .padding(.bottom, Constants.Spacing.extraLarge)
                }
            }
            .navigationDestination(isPresented: $showMatchmaking) {
                if let timeControl = selectedTimeControl {
                    MatchmakingView(timeControl: timeControl)
                }
            }
        }
    }
    
    // MARK: - User Profile Section
    
    private var userProfileSection: some View {
        VStack(spacing: Constants.Spacing.medium) {
            // Profile photo with thick neumorphic border
            ZStack {
                // Large outer neumorphic circle (the frame/border)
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
            
            // User name
            if let displayName = authService.currentUser?.displayName {
                Text(displayName)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primary)
            } else {
                Text("Chess Player")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primary)
            }
        }
    }
    
    // MARK: - Time Control Section
    
    private var timeControlSection: some View {
        VStack(spacing: Constants.Spacing.medium) {
            // Section title
            Text("Choose time control")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
            
            // Time control grid (2x2)
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: Constants.Spacing.medium),
                    GridItem(.flexible(), spacing: Constants.Spacing.medium)
                ],
                spacing: Constants.Spacing.medium
            ) {
                ForEach(timeControls) { timeControl in
                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            selectedTimeControl = timeControl
                        }
                    }) {
                        VStack(spacing: 4) {
                            Text(timeControl.displayText)
                                .font(.system(size: 15, weight: .bold))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .foregroundColor(selectedTimeControl?.id == timeControl.id ? .accentColor : .primary)
                    }
                    .softButtonStyle(RoundedRectangle(cornerRadius: 12), pressedEffect: .hard)
                }
            }
        }
    }
    
    // MARK: - Find Match Button
    
    private var findMatchButton: some View {
        Button(action: findMatch) {
            HStack(spacing: Constants.Spacing.medium) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 22, weight: .bold))
                
                Text("FIND MATCH")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .tracking(1.5)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 65)
        }
        .softButtonStyle(
            RoundedRectangle(cornerRadius: 16),
            pressedEffect: .hard
        )
        .disabled(selectedTimeControl == nil)
        .opacity(selectedTimeControl == nil ? 0.5 : 1.0)
    }
    
    // MARK: - Actions
    
    private func findMatch() {
        guard let timeControl = selectedTimeControl else { return }
        print("🎮 Finding match with time control: \(timeControl.displayText)")
        showMatchmaking = true
    }
}

// MARK: - Preview
#Preview {
    HomeView()
        .environmentObject(AuthenticationService())
}
