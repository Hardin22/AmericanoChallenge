//
//  GameView.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI
import FirebaseAuth
import Neumorphic

/// The main game view - placeholder for now
struct GameView: View {
    
    let gameId: String
    let mockGame: GameSession? // For preview
    
    private let firestoreService = FirestoreService()
    @EnvironmentObject private var authService: AuthenticationService
    @Environment(\.dismiss) private var dismiss
    
    @State private var gameSession: GameSession?
    @State private var isLoading = true
    
    // Timer per aggiornare l'UI ogni secondo (solo visuale, non tocca Firebase)
    @State private var timerTick = 0
    
    // Navigation coordinator
    @StateObject private var navigationCoordinator = GameNavigationCoordinator()
    
    // Game ViewModel - manages game state and Firebase interactions
    @StateObject private var gameViewModel: GameViewModel
    
    init(gameId: String) {
        self.gameId = gameId
        self.mockGame = nil
        
        // Initialize GameViewModel with real gameId and currentUserId
        let currentUserId = Auth.auth().currentUser?.uid ?? ""
        _gameViewModel = StateObject(wrappedValue: GameViewModel(
            gameId: gameId,
            currentUserId: currentUserId
        ))
    }
    
    init(mockGame: GameSession) {
        self.gameId = mockGame.id ?? "mock-game-id"
        self.mockGame = mockGame
        
        // Initialize GameViewModel with mock gameId
        let currentUserId = Auth.auth().currentUser?.uid ?? ""
        _gameViewModel = StateObject(wrappedValue: GameViewModel(
            gameId: mockGame.id ?? "mock-game-id",
            currentUserId: currentUserId
        ))
    }
    
    var body: some View {
        ZStack {
            Color.Neumorphic.main
                .ignoresSafeArea()
            
            if let mock = mockGame {
                // Preview mode with mock data
                gameContentView(game: mock)
            } else if isLoading {
                loadingView
            } else if let game = gameSession {
                gameContentView(game: game)
            } else {
                errorView
            }
        }
        .navigationBarHidden(true)
        .task {
            if mockGame == nil {
                await loadGame()
                // Load game state in ViewModel
                gameViewModel.loadGame()
            }
        }
        .onAppear {
            // Start server time synchronization (crucial for accurate timer)
            let timerService = GameTimerService()
            timerService.startServerTimeSync()
            
            // Start UI timer for smooth countdown display
            startUITimer()
        }
        .onDisappear {
            // Cleanup ViewModel listeners (use Task for main actor context)
            Task { @MainActor in
                gameViewModel.cleanup()
            }
        }
        // Popup overlays
        .overlay {
            if gameViewModel.showDrawOfferPopup {
                GamePopupView(
                    config: .drawOfferReceived(
                        onAccept: {
                            gameViewModel.acceptDrawOffer()
                        },
                        onDecline: {
                            gameViewModel.declineDrawOffer()
                        }
                    ),
                    isPresented: $gameViewModel.showDrawOfferPopup
                )
            }
        }
        .overlay {
            if gameViewModel.showGameResultPopup, let result = gameViewModel.gameSession?.result {
                GamePopupView(
                    config: gameResultConfig(result: result),
                    isPresented: $gameViewModel.showGameResultPopup
                )
            }
        }
        .overlay {
            if gameViewModel.showResignConfirmation {
                GamePopupView(
                    config: .resignConfirmation(
                        onConfirm: {
                            gameViewModel.confirmResign()
                        },
                        onCancel: {
                            gameViewModel.cancelResign()
                        }
                    ),
                    isPresented: $gameViewModel.showResignConfirmation
                )
            }
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: Constants.Spacing.medium) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Caricamento partita...")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.secondaryText)
        }
    }
    
    // MARK: - Game Content View
    
    private func gameContentView(game: GameSession) -> some View {
        VStack(spacing: Constants.Spacing.small) {
            // Opponent section (photo + name + timer)
            HStack(spacing: Constants.Spacing.small) {
                // Opponent photo (small neumorphic circle)
                opponentPhotoView(game: game)
                
                // Opponent name
                Text(opponentName(game: game))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                Spacer()
                
                // Opponent timer (neumorphic, aligned right)
                timerView(time: opponentTime(game: game), isActive: false)
            }
            .padding(.horizontal, Constants.Spacing.medium)
            .padding(.top, Constants.Spacing.medium)
            
            Spacer()
            
            // Chess board - rotated for black player
            ChessBoardView(
                size: 350,
                isFlipped: isBlackPlayer(game: game),
                coordinator: navigationCoordinator,
                gameId: game.id,
                currentUserId: authService.currentUser?.uid,
                remoteFen: gameViewModel.currentFen,
                remoteMoves: gameViewModel.currentMoves,
                onMoveMade: { san, newFen, isWhiteTurn in
                    // Salva la mossa tramite il ViewModel
                    Task {
                        do {
                            try await gameViewModel.saveMove(
                                san: san,
                                newFen: newFen,
                                isWhiteTurn: isWhiteTurn
                            )
                        } catch {
                            print("❌ Errore nel salvare mossa: \(error.localizedDescription)")
                        }
                    }
                }
            )
            
            Spacer()
            
            // Player section (photo + name + timer)
            HStack(spacing: Constants.Spacing.small) {
                // Player photo (small neumorphic circle)
                playerPhotoView(game: game)
                
                // Player name
                Text(playerName(game: game))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                Spacer()
                
                // Player timer (neumorphic, aligned right)
                timerView(time: playerTime(game: game), isActive: true)
            }
            .padding(.horizontal, Constants.Spacing.medium)
            
            // Game controls (round buttons with labels below)
            GameControlsView(
                onResign: { 
                    gameViewModel.requestResignation()
                },
                onOfferDraw: { 
                    gameViewModel.offerDraw()
                },
                onNavigateBack: { navigationCoordinator.handleNavigateBack() },
                onNavigateForward: { navigationCoordinator.handleNavigateForward() },
                drawOfferPending: gameViewModel.drawOfferPending,
                drawOfferDenied: gameViewModel.drawOfferDenied
            )
            .padding(.horizontal, Constants.Spacing.medium)
            .padding(.bottom, Constants.Spacing.medium)
        }
    }
    
    // MARK: - Error View
    
    private var errorView: some View {
        VStack(spacing: Constants.Spacing.medium) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 60))
                .foregroundColor(.red)
            
            Text("Errore nel caricamento della partita")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primaryText)
            
            NeomorphicButton("Indietro") {
                returnToHome()
            }
        }
    }
    
    // MARK: - Helper Functions
    
    /// Return to home view
    private func returnToHome() {
        // Dismiss twice: GameView → MatchmakingView → HomeView
        dismiss()
        
        // Small delay then dismiss again to go back to home
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            dismiss()
        }
    }
    
    private func gameResultConfig(result: GameResult) -> GamePopupConfig {
        guard let userId = authService.currentUser?.uid,
              let game = gameSession else {
            // Fallback se non abbiamo user ID
            return .draw(message: "Partita terminata", onDismiss: { returnToHome() })
        }
        
        // Determine if current user won
        let isWhite = game.whitePlayer.id == userId
        let playerColor = isWhite ? "white" : "black"
        
        // Get message specific to this player using their COLOR, not their ID
        let message = result.message(for: playerColor)
        
        let didWin: Bool
        
        switch result.type {
        case .win:
            // Check if winner matches current user's color
            if let winner = result.winner {
                didWin = (winner == playerColor)
            } else {
                didWin = false
            }
        case .loss:
            didWin = false
        case .draw:
            // Draw is neither win nor loss
            return .draw(message: message, onDismiss: { returnToHome() })
        }
        
        if didWin {
            return .victory(message: message, onDismiss: { returnToHome() })
        } else {
            return .defeat(message: message, onDismiss: { returnToHome() })
        }
    }
    
    private func loadGame() async {
        await firestoreService.observeGame(gameId: gameId) { game in
            gameSession = game
            isLoading = false
        }
    }
    
    private func formatTime(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
    
    private func playerName(game: GameSession) -> String {
        guard let userId = authService.currentUser?.uid else { return game.whitePlayer.displayName }
        if game.whitePlayer.id == userId {
            return game.whitePlayer.displayName
        } else {
            return game.blackPlayer.displayName
        }
    }
    
    private func opponentName(game: GameSession) -> String {
        guard let userId = authService.currentUser?.uid else { return game.blackPlayer.displayName }
        if game.whitePlayer.id == userId {
            return game.blackPlayer.displayName
        } else {
            return game.whitePlayer.displayName
        }
    }
    
    // MARK: - Timer Display (Client-Side Calculation)
    
    /// Calculate player's remaining time using client-side formula
    /// Called every 100ms for smooth countdown
    private func playerTime(game: GameSession) -> Int {
        // Force UI refresh on timer tick
        _ = timerTick
        
        guard let userId = authService.currentUser?.uid else {
            return game.whiteTimeRemaining
        }
        
        let isWhite = game.whitePlayer.id == userId
        let baseTime = isWhite ? game.whiteTimeRemaining : game.blackTimeRemaining
        
        // If game not active, show stored time
        guard game.status == .active else {
            return baseTime
        }
        
        // Determine if it's my turn
        let isMyTurn = (isWhite && game.currentTurn == .white) || 
                       (!isWhite && game.currentTurn == .black)
        
        // Use timer service to calculate with server offset
        let timerService = GameTimerService()
        let lastMoveTime = game.lastMoveAt ?? game.createdAt
        
        return timerService.calculateTimeRemaining(
            timeRemaining: baseTime,
            lastMoveAt: lastMoveTime,
            currentTurn: isMyTurn
        )
    }
    
    /// Calculate opponent's remaining time using client-side formula
    private func opponentTime(game: GameSession) -> Int {
        // Force UI refresh on timer tick
        _ = timerTick
        
        guard let userId = authService.currentUser?.uid else {
            return game.blackTimeRemaining
        }
        
        let isWhite = game.whitePlayer.id == userId
        let baseTime = isWhite ? game.blackTimeRemaining : game.whiteTimeRemaining
        
        // If game not active, show stored time
        guard game.status == .active else {
            return baseTime
        }
        
        // Determine if it's opponent's turn
        let isOpponentTurn = (isWhite && game.currentTurn == .black) || 
                             (!isWhite && game.currentTurn == .white)
        
        // Use timer service to calculate with server offset
        let timerService = GameTimerService()
        let lastMoveTime = game.lastMoveAt ?? game.createdAt
        
        return timerService.calculateTimeRemaining(
            timeRemaining: baseTime,
            lastMoveAt: lastMoveTime,
            currentTurn: isOpponentTurn
        )
    }
    
    // MARK: - UI Timer (100ms for smooth display)
    
    private func startUITimer() {
        // Use 100ms interval for smooth countdown (like Stack Overflow example)
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            // Increment tick to force UI refresh
            timerTick += 1
            
            // Check for timeout when timer reaches zero
            if let game = mockGame ?? gameSession, game.status == .active {
                Task { @MainActor in
                    await checkTimeoutIfNeeded(game: game)
                }
            }
        }
    }
    
    /// Check if client-side timer has reached zero, then validate on server
    private func checkTimeoutIfNeeded(game: GameSession) async {
        guard let gameId = game.id, let userId = authService.currentUser?.uid else { return }
        
        let isWhite = game.whitePlayer.id == userId
        let isMyTurn = (isWhite && game.currentTurn == .white) || 
                       (!isWhite && game.currentTurn == .black)
        
        // Only check timeout if it's the current player's turn
        guard isMyTurn else { return }
        
        // Get the current player's time
        let currentTime = playerTime(game: game)
        
        // Client detected timeout - validate on server
        if currentTime <= 0 {
            print("⏱️ [CLIENT] Timeout detected locally, validating on server...")
            
            let timerService = GameTimerService()
            do {
                try await timerService.validateTimeout(gameId: gameId)
            } catch {
                print("❌ [TIMER] Error validating timeout: \(error.localizedDescription)")
            }
        }
    }

    
    private func playerPhoto(game: GameSession) -> String? {
        guard let userId = authService.currentUser?.uid else { return game.whitePlayer.photoURL }
        return game.whitePlayer.id == userId ? game.whitePlayer.photoURL : game.blackPlayer.photoURL
    }
    
    private func opponentPhoto(game: GameSession) -> String? {
        guard let userId = authService.currentUser?.uid else { return game.blackPlayer.photoURL }
        return game.whitePlayer.id == userId ? game.blackPlayer.photoURL : game.whitePlayer.photoURL
    }
    
    private func isBlackPlayer(game: GameSession) -> Bool {
        guard let userId = authService.currentUser?.uid else { return false }
        return game.blackPlayer.id == userId
    }
    
    // MARK: - Neumorphic Components
    
    private func playerPhotoView(game: GameSession) -> some View {
        ZStack {
            // Neumorphic circle
            Circle()
                .fill(Color.Neumorphic.main)
                .frame(width: 60, height: 60)
                .softInnerShadow(Circle(), darkShadow: Color.black.opacity(0.2), lightShadow: Color.white.opacity(0.5), spread: 0.05, radius: 3)
            
            // Profile photo
            if let photoURL = playerPhoto(game: game), let url = URL(string: photoURL) {
                AsyncImage(url: url) { image in
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                } placeholder: {
                    Image(systemName: "person.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.gray)
                }
                .shadow(color: Color.black.opacity(0.5), radius: 4, x: 2, y: 2)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.gray)
            }
        }
    }
    
    private func opponentPhotoView(game: GameSession) -> some View {
        ZStack {
            // Neumorphic circle
            Circle()
                .fill(Color.Neumorphic.main)
                .frame(width: 60, height: 60)
                .softInnerShadow(Circle(), darkShadow: Color.black.opacity(0.2), lightShadow: Color.white.opacity(0.5), spread: 0.05, radius: 3)
            
            // Profile photo
            if let photoURL = opponentPhoto(game: game), let url = URL(string: photoURL) {
                AsyncImage(url: url) { image in
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                } placeholder: {
                    Image(systemName: "person.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.gray)
                }
                .shadow(color: Color.black.opacity(0.5), radius: 4, x: 2, y: 2)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.gray)
            }
        }
    }
    
    private func timerView(time: Int, isActive: Bool) -> some View {
        let isLowTime = time < 30
        
        return Text(formatTime(time))
            .font(.system(size: 18, weight: .bold, design: .monospaced))
            .foregroundColor(isLowTime ? .red : .primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.Neumorphic.main)
                    .softInnerShadow(RoundedRectangle(cornerRadius: 10), darkShadow: Color.black.opacity(0.3), lightShadow: Color.white.opacity(0.7), spread: 0.15, radius: 6)
            )
    }
}
