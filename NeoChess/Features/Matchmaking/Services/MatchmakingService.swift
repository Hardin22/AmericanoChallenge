//
//  MatchmakingService.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation
import Combine

/// Service handling matchmaking logic
@MainActor
final class MatchmakingService: ObservableObject {
    
    @Published var matchmakingState: MatchmakingState = .idle
    @Published var foundGame: GameSession?
    
    private let firestoreService = FirestoreService()
    private var queueId: String?
    private var searchTask: Task<Void, Never>?
    private var listenerFallbackTask: Task<Void, Never>?
    private var cleanupTask: Task<Void, Never>?
    private var queueListener: (() -> Void)?
    
    // Exponential backoff configuration
    private var retryAttempt: Int = 0
    private let baseRetryDelay: UInt64 = 100_000_000 // 100ms in nanoseconds
    private let maxRetryDelay: UInt64 = 1_500_000_000 // 1.5s in nanoseconds
    
    // MARK: - Initialization
    
    init() {
        // Start periodic cleanup of stale queue entries
        startPeriodicCleanup()
    }
    
    enum MatchmakingState: Equatable {
        case idle
        case searching
        case found(gameId: String)
        case error(String)
    }
    
    // MARK: - Start Matchmaking
    
    func startMatchmaking(
        userId: String,
        displayName: String,
        photoURL: String?,
        timeControl: TimeControl
    ) async {
        matchmakingState = .searching
        retryAttempt = 0 // Reset retry counter
        
        do {
            // Join queue
            let queueId = try await firestoreService.joinQueue(
                userId: userId,
                displayName: displayName,
                photoURL: photoURL,
                timeControl: timeControl.displayText
            )
            self.queueId = queueId
            
            print("✅ [MATCHMAKING-\(queueId)] Joined queue")
            
            // Start observing our queue entry for matches (Player 1 gets notified here)
            firestoreService.observeQueueEntry(queueId: queueId) { [weak self] (gameId: String?) in
                guard let self = self, let gameId = gameId else {
                    print("⚠️ [MATCHMAKING] Listener fired but no gameId")
                    return
                }
                Task { @MainActor in
                    print("🎯 [MATCHMAKING-\(queueId)] Player 1: Matched via listener! Game ID: \(gameId)")
                    self.searchTask?.cancel()
                    self.listenerFallbackTask?.cancel()
                    
                    // Clean up queue entry
                    if let queueId = self.queueId {
                        try? await self.firestoreService.leaveQueue(queueId: queueId)
                        self.queueId = nil
                    }
                    
                    self.matchmakingState = .found(gameId: gameId)
                }
            }
            
            // Start fallback polling in case listener fails
            startListenerFallbackPolling(queueId: queueId)
            
            // Start searching for opponent in background (Player 2 creates game here)
            searchForOpponent(
                userId: userId,
                displayName: displayName,
                photoURL: photoURL,
                timeControl: timeControl
            )
            
        } catch {
            print("❌ [MATCHMAKING] Error joining queue: \(error)")
            matchmakingState = .error(error.localizedDescription)
        }
    }
    
    // MARK: - Listener Fallback Polling
    
    /// Fallback polling in case Firestore listener fails to deliver update
    private func startListenerFallbackPolling(queueId: String) {
        listenerFallbackTask = Task {
            // Wait 3 seconds before starting fallback (give listener time to work)
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            
            print("🔄 [MATCHMAKING-\(queueId)] Starting fallback polling")
            
            while !Task.isCancelled && matchmakingState == .searching {
                do {
                    // Manually check if our queue entry has been matched
                    if let gameId = try await firestoreService.checkQueueEntryForMatch(queueId: queueId) {
                        print("✅ [MATCHMAKING-\(queueId)] Fallback polling found match: \(gameId)")
                        
                        await MainActor.run {
                            self.searchTask?.cancel()
                            self.matchmakingState = .found(gameId: gameId)
                        }
                        
                        // Clean up
                        try? await firestoreService.leaveQueue(queueId: queueId)
                        return
                    }
                    
                    // Poll every 500ms
                    try await Task.sleep(nanoseconds: 500_000_000)
                } catch {
                    if !Task.isCancelled {
                        print("⚠️ [MATCHMAKING-\(queueId)] Fallback polling error: \(error)")
                    }
                }
            }
        }
    }
    
    // MARK: - Search for Opponent
    
    private func searchForOpponent(
        userId: String,
        displayName: String,
        photoURL: String?,
        timeControl: TimeControl
    ) {
        searchTask = Task {
            print("🔍 [MATCHMAKING] Starting opponent search loop...")
            
            while !Task.isCancelled && matchmakingState == .searching {
                do {
                    // Calculate exponential backoff delay with safe capping
                    // Cap retryAttempt at 10 to prevent overflow (2^10 = 1024)
                    let cappedRetry = min(retryAttempt, 10)
                    let multiplier = UInt64(1 << cappedRetry) // Bit shift is safer than pow()
                    let delay = min(baseRetryDelay * multiplier, maxRetryDelay)
                    let delaySeconds = Double(delay) / 1_000_000_000.0
                    
                    print("🔄 [MATCHMAKING] Search attempt #\(retryAttempt + 1) (delay: \(String(format: "%.2f", delaySeconds))s)")
                    
                    // Look for opponent - pass our queue ID to prevent race condition
                    guard let myQueueId = queueId else {
                        print("⚠️ [MATCHMAKING] No queue ID available")
                        return
                    }
                    
                    if let opponent = try await firestoreService.findOpponent(
                        timeControl: timeControl.displayText,
                        excludeUserId: userId,
                        myQueueId: myQueueId
                    ) {
                        print("🎯 [MATCHMAKING-\(myQueueId)] Player 2: Found and claimed opponent: \(opponent.displayName)")
                        
                        // Create game
                        await createGame(
                            currentUser: Player(
                                id: userId,
                                displayName: displayName,
                                photoURL: photoURL
                            ),
                            opponent: Player(
                                id: opponent.userId,
                                displayName: opponent.displayName,
                                photoURL: opponent.photoURL
                            ),
                            opponentQueueId: opponent.id ?? "",
                            timeControl: timeControl
                        )
                        
                        return
                    }
                    
                    // Increment retry attempt for exponential backoff
                    retryAttempt += 1
                    
                    // Wait with exponential backoff before next check
                    try await Task.sleep(nanoseconds: delay)
                    
                } catch {
                    if !Task.isCancelled {
                        print("❌ [MATCHMAKING] Error searching: \(error)")
                        retryAttempt += 1
                    }
                }
            }
            print("🛑 [MATCHMAKING] Search loop ended")
        }
    }
    
    // MARK: - Create Game
    
    private func createGame(
        currentUser: Player,
        opponent: Player,
        opponentQueueId: String,
        timeControl: TimeControl
    ) async {
        guard let myQueueId = queueId else {
            print("❌ [MATCHMAKING] Cannot create game: no queue ID")
            return
        }
        
        do {
            print("🎮 [MATCHMAKING-\(myQueueId)] Creating game...")
            
            // Randomly assign colors
            let isWhite = Bool.random()
            let whitePlayer = isWhite ? currentUser : opponent
            let blackPlayer = isWhite ? opponent : currentUser
            
            // Create game session
            let game = GameSession.newGame(
                whitePlayer: whitePlayer,
                blackPlayer: blackPlayer,
                timeControl: timeControl
            )
            
            // Save to Firestore with deterministic ID (idempotency)
            let gameId = try await firestoreService.createGame(game: game)
            
            print("✅ [MATCHMAKING-\(myQueueId)] Game created: \(gameId)")
            
            // Update opponent's queue entry with gameId so their listener fires
            try await firestoreService.markAsMatched(queueId: opponentQueueId, gameId: gameId)
            print("✅ [MATCHMAKING-\(myQueueId)] Opponent queue entry marked as matched")
            
            // IMMEDIATE cleanup: Remove both from queue NOW to prevent race conditions
            // The listener will fire before deletion because markAsMatched already updated the doc
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    try? await self.firestoreService.leaveQueue(queueId: myQueueId)
                }
                group.addTask {
                    try? await self.firestoreService.leaveQueue(queueId: opponentQueueId)
                }
            }
            
            self.queueId = nil
            
            print("🧹 [MATCHMAKING-\(myQueueId)] Queue entries cleaned up")
            
            // Navigate to game
            matchmakingState = .found(gameId: gameId)
            
        } catch {
            print("❌ [MATCHMAKING-\(myQueueId)] Error creating game: \(error)")
            matchmakingState = .error(error.localizedDescription)
        }
    }
    
    // MARK: - Cancel Matchmaking
    
    func cancelMatchmaking() async {
        print("🛑 [MATCHMAKING] Cancelling matchmaking")
        
        searchTask?.cancel()
        searchTask = nil
        
        listenerFallbackTask?.cancel()
        listenerFallbackTask = nil
        
        if let queueId = queueId {
            try? await firestoreService.leaveQueue(queueId: queueId)
            self.queueId = nil
        }
        
        retryAttempt = 0
        matchmakingState = .idle
    }
    
    // MARK: - Periodic Cleanup
    
    /// Start periodic cleanup of stale queue entries every 30 seconds
    private func startPeriodicCleanup() {
        cleanupTask = Task {
            while !Task.isCancelled {
                // Wait 30 seconds between cleanups
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                
                if !Task.isCancelled {
                    await firestoreService.cleanupStaleQueueEntries()
                }
            }
        }
    }
    
    deinit {
        searchTask?.cancel()
        listenerFallbackTask?.cancel()
        cleanupTask?.cancel()
    }
}
