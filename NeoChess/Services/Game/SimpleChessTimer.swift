//
//  SimpleChessTimer.swift
//  NeoChess
//
//  Created by Francesco Albano on 13/11/25.
//
//  ARCHITECTURE:
//  - Timer counts based on database timestamps (lastMoveAt)
//  - No server validation, fully client-side
//  - Calculates time every 100ms for smooth UI
//  - Network delay doesn't matter because both clients use same timestamp
//

import Foundation
import Combine

/// Simple client-side chess timer based on database timestamps
@MainActor
class SimpleChessTimer: ObservableObject {
    
    // MARK: - Published Properties
    
    /// Current white player time in seconds (with decimal precision)
    @Published var whiteTime: Double = 0
    
    /// Current black player time in seconds (with decimal precision)
    @Published var blackTime: Double = 0
    
    /// Whether it's white's turn
    @Published var isWhiteTurn: Bool = true
    
    /// Whether timeout has been detected
    @Published var hasTimeout: Bool = false
    
    /// Winner if timeout occurred
    @Published var timeoutWinner: String? = nil
    
    // MARK: - Private Properties
    
    private var timer: Timer?
    private var gameSession: GameSession?
    private var onTimeout: ((String) -> Void)?
    
    // MARK: - Lifecycle
    
    init() {}
    
    deinit {
        timer?.invalidate()
        timer = nil
    }
    
    // MARK: - Public Methods
    
    /// Start the timer with a game session
    func start(with game: GameSession, onTimeout: @escaping (String) -> Void) {
        self.gameSession = game
        self.onTimeout = onTimeout
        
        print("⏱️ [TIMER] Starting timer for game \(game.id ?? "unknown")")
        print("⏱️ [TIMER] White: \(game.whiteTimeRemaining)s, Black: \(game.blackTimeRemaining)s")
        print("⏱️ [TIMER] Current turn: \(game.currentTurn)")
        
        // Stop any existing timer
        timer?.invalidate()
        
        // Start UI update timer (100ms for smooth countdown)
        // Use RunLoop.main to ensure timer runs on main thread with @MainActor
        let newTimer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor [weak self] in
                self?.updateDisplay()
            }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
        
        // Initial update
        updateDisplay()
    }
    
    /// Stop the timer
    func stop() {
        timer?.invalidate()
        timer = nil
        print("⏱️ [TIMER] Timer stopped")
    }
    
    /// Update the game session when Firestore updates
    func update(with game: GameSession) {
        self.gameSession = game
        
        // If game is finished, stop timer
        if game.status == .finished {
            stop()
        }
    }
    
    /// Get current calculated time for a specific player
    func getCurrentTime(for player: GameSession.PlayerColor) -> Double {
        guard let game = gameSession else { return 0 }
        return calculateTime(for: player, game: game)
    }
    
    // MARK: - Private Methods
    
    /// Update display values (called every 100ms)
    private func updateDisplay() {
        guard let game = gameSession else { return }
        
        // Only update if game is active
        guard game.status == .active else {
            stop()
            return
        }
        
        // Calculate current time for both players
        whiteTime = calculateTime(for: .white, game: game)
        blackTime = calculateTime(for: .black, game: game)
        isWhiteTurn = game.currentTurn == .white
        
        // Check timeout (with small buffer to avoid false positives)
        if whiteTime <= 0 && !hasTimeout {
            print("⏱️ [TIMER] ⏰ WHITE TIMEOUT - Black wins!")
            handleTimeout(winner: "black")
        } else if blackTime <= 0 && !hasTimeout {
            print("⏱️ [TIMER] ⏰ BLACK TIMEOUT - White wins!")
            handleTimeout(winner: "white")
        }
    }
    
    /// Calculate current time for a player based on database values
    private func calculateTime(for player: GameSession.PlayerColor, game: GameSession) -> Double {
        let baseTime = (player == .white) ? game.whiteTimeRemaining : game.blackTimeRemaining
        
        // If it's not this player's turn, show the stored time (they're not thinking)
        guard game.currentTurn == player else {
            return baseTime
        }
        
        // It's this player's turn: calculate elapsed time since last move
        let lastMoveTime = game.lastMoveAt ?? game.createdAt
        let elapsed = Date().timeIntervalSince(lastMoveTime)
        let remaining = baseTime - elapsed
        
        // Never show negative time (minimum 0)
        return max(0, remaining)
    }
    
    /// Handle timeout event
    private func handleTimeout(winner: String) {
        hasTimeout = true
        timeoutWinner = winner
        stop()
        
        // Notify callback
        onTimeout?(winner)
    }
}
