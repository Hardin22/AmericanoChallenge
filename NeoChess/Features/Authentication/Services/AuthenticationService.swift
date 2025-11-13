//
//  AuthenticationService.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation
import Combine
import FirebaseAuth
import GoogleSignIn
import UIKit

/// Service handling all authentication operations with Google Sign-In
final class AuthenticationService: ObservableObject {
    
    @Published var currentUser: FirebaseAuth.User?
    @Published var authenticationState: AuthenticationState = .unauthenticated
    
    private let auth = FirebaseManager.shared.auth
    private var authStateListener: AuthStateDidChangeListenerHandle?
    
    enum AuthenticationState {
        case unauthenticated
        case authenticating
        case authenticated
    }
    
    init() {
        checkAuthenticationState()
        observeAuthenticationChanges()
    }
    
    deinit {
        if let listener = authStateListener {
            auth.removeStateDidChangeListener(listener)
        }
    }
    
    // MARK: - Authentication State
    
    /// Check if user is already authenticated
    private func checkAuthenticationState() {
        if let user = auth.currentUser,
           UserDefaultsManager.shared.isUserAuthenticated {
            self.currentUser = user
            self.authenticationState = .authenticated
        } else {
            self.authenticationState = .unauthenticated
        }
    }
    
    /// Observe Firebase auth state changes
    private func observeAuthenticationChanges() {
        authStateListener = auth.addStateDidChangeListener { [weak self] _, user in
            guard let self = self else { return }
            
            if let user = user {
                self.currentUser = user
                self.authenticationState = .authenticated
                UserDefaultsManager.shared.isUserAuthenticated = true
                UserDefaultsManager.shared.userID = user.uid
                UserDefaultsManager.shared.userEmail = user.email
            } else {
                self.currentUser = nil
                self.authenticationState = .unauthenticated
                UserDefaultsManager.shared.clearAllData()
            }
        }
    }
    
    // MARK: - Sign In with Google
    
    /// Start Google Sign-In flow
    @MainActor
    func signInWithGoogle() {
        authenticationState = .authenticating
        
        // Read CLIENT_ID from GoogleService-Info.plist
        guard let clientID = readClientID() else {
            print("❌ Error: CLIENT_ID not found in GoogleService-Info.plist")
            print("⚠️ Make sure you downloaded the file AFTER enabling Google Sign-In in Firebase Console")
            authenticationState = .unauthenticated
            return
        }
        
        print("✅ Found CLIENT_ID: \(clientID)")
        
        // Configure Google Sign-In
        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config
        
        // Get the root view controller
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            print("Error: No root view controller")
            authenticationState = .unauthenticated
            return
        }
        
        // Start sign-in flow
        GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController) { [weak self] result, error in
            guard let self = self else { return }
            
            if let error = error {
                print("Google Sign-In error: \(error.localizedDescription)")
                Task { @MainActor in
                    self.authenticationState = .unauthenticated
                }
                return
            }
            
            guard let user = result?.user,
                  let idToken = user.idToken?.tokenString else {
                Task { @MainActor in
                    self.authenticationState = .unauthenticated
                }
                return
            }
            
            let accessToken = user.accessToken.tokenString
            
            // Create Firebase credential
            let credential = GoogleAuthProvider.credential(
                withIDToken: idToken,
                accessToken: accessToken
            )
            
            // Sign in to Firebase
            Task {
                do {
                    _ = try await self.auth.signIn(with: credential)
                    await MainActor.run {
                        self.authenticationState = .authenticated
                    }
                } catch {
                    print("Firebase sign-in error: \(error.localizedDescription)")
                    await MainActor.run {
                        self.authenticationState = .unauthenticated
                    }
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    /// Read CLIENT_ID from GoogleService-Info.plist
    private func readClientID() -> String? {
        guard let filePath = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let plist = NSDictionary(contentsOfFile: filePath) else {
            return nil
        }
        return plist["CLIENT_ID"] as? String
    }
    
    // MARK: - Sign Out
    
    /// Sign out from Google and Firebase
    func signOut() async throws {
        do {
            // Sign out from Google
            GIDSignIn.sharedInstance.signOut()
            
            // Sign out from Firebase
            try auth.signOut()
            
            await MainActor.run {
                self.currentUser = nil
                self.authenticationState = .unauthenticated
                UserDefaultsManager.shared.clearAllData()
            }
        } catch {
            throw error
        }
    }
}
