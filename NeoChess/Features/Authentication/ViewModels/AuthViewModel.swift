//
//  AuthViewModel.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation
import Combine

/// ViewModel for authentication flow
final class AuthViewModel: ObservableObject {
    
    @Published var isAuthenticated = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let authService: AuthenticationService
    private var cancellables = Set<AnyCancellable>()
    
    init(authService: AuthenticationService = AuthenticationService()) {
        self.authService = authService
        observeAuthenticationState()
    }
    
    // MARK: - Authentication State Observation
    
    private func observeAuthenticationState() {
        authService.$authenticationState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self = self else { return }
                
                switch state {
                case .authenticated:
                    self.isAuthenticated = true
                    self.isLoading = false
                    self.errorMessage = nil
                    
                case .authenticating:
                    self.isLoading = true
                    self.errorMessage = nil
                    
                case .unauthenticated:
                    self.isAuthenticated = false
                    self.isLoading = false
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Actions
    
    @MainActor
    func signInWithGoogle() {
        authService.signInWithGoogle()
    }
    
    func signOut() {
        Task {
            await MainActor.run {
                isLoading = true
            }
            do {
                try await authService.signOut()
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                }
            }
            await MainActor.run {
                isLoading = false
            }
        }
    }
}
