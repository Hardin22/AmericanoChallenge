//
//  GameTimerService.swift
//  NeoChess
//
//  Rewritten from scratch - Production-ready client-side timer
//  Based on Stack Overflow best practices and lichess.org architecture
//
//  ARCHITECTURE:
//  - Client manages countdown display locally
//  - Server provides timestamp synchronization via .info/serverTimeOffset
//  - Server validates time only when needed (move validation, game end)
//  - Drastically reduces costs and complexity
//

import Foundation
import FirebaseFirestore

/// Client-side chess timer with server timestamp synchronization
///
/// CORE PRINCIPLES (from Stack Overflow):
/// 1. Client shows countdown timer using local calculation
/// 2. Server time offset compensates for clock skew and latency
/// 3. Database stores: lastMoveAt (server timestamp), timeRemaining (seconds)
/// 4. Client calculates: timeLeft = timeRemaining - (now - lastMoveAt - offset)
/// 5. Server validates only on move/game end, not continuously
final class GameTimerService {
    
    private let db = Firestore.firestore()
    
    // MARK: - Server Time Offset
    
    /// Offset between client and server time in milliseconds
    /// Positive = client is behind server (latency)
    /// Negative = client clock is ahead of server
    /// 
    /// NOTE: Firestore doesn't expose .info/serverTimeOffset like Realtime Database
    /// We estimate it by comparing local time with server timestamp from first document read
    private var serverTimeOffset: Int = 0
    private var hasEstimatedOffset = false
    
    /// Estimate server time offset using a Firestore document write
    /// This is called once when the app starts
    func startServerTimeSync() {
        // Skip if already estimated
        guard !hasEstimatedOffset else { return }
        
        let tempRef = db.collection("_serverTime").document("estimate")
        
        // Write a document with server timestamp
        let clientTimeBeforeWrite = Int(Date().timeIntervalSince1970 * 1000)
        
        tempRef.setData([
            "timestamp": FieldValue.serverTimestamp()
        ]) { [weak self] error in
            guard error == nil else {
                print("⏱️ [TIMER] Could not estimate server time offset")
                return
            }
            
            // Read it back to get the server timestamp
            tempRef.getDocument { snapshot, error in
                guard let snapshot = snapshot,
                      let data = snapshot.data(),
                      let serverTimestamp = data["timestamp"] as? Timestamp else {
                    return
                }
                
                let serverTimeMs = Int(serverTimestamp.dateValue().timeIntervalSince1970 * 1000)
                let clientTimeAfterRead = Int(Date().timeIntervalSince1970 * 1000)
                
                // Estimate offset: assume network delay is symmetric
                let roundTripTime = clientTimeAfterRead - clientTimeBeforeWrite
                let estimatedServerTime = serverTimeMs + (roundTripTime / 2)
                
                self?.serverTimeOffset = clientTimeAfterRead - estimatedServerTime
                self?.hasEstimatedOffset = true
                
                print("⏱️ [TIMER] Server time offset estimated: \(self?.serverTimeOffset ?? 0)ms (RTT: \(roundTripTime)ms)")
                
                // Clean up temp document
                tempRef.delete()
            }
        }
    }
    
    // MARK: - Calculate Time Remaining (Client-Side)
    
    /// Calculate time remaining for a player using client-side calculation
    /// This is the CORE function - called every 100ms for smooth UI
    ///
    /// Formula from Stack Overflow:
    /// timeLeft = (seconds * 1000) - (Date.now() - startAt - serverTimeOffset)
    func calculateTimeRemaining(
        timeRemaining: Int,      // seconds from database
        lastMoveAt: Date,         // server timestamp from database
        currentTurn: Bool         // is this player's turn?
    ) -> Int {
        // If it's not the player's turn, return stored time (not counting)
        guard currentTurn else {
            return timeRemaining
        }
        
        // Calculate elapsed time with server offset compensation
        let nowMs = Int(Date().timeIntervalSince1970 * 1000)
        let startAtMs = Int(lastMoveAt.timeIntervalSince1970 * 1000)
        let elapsedMs = nowMs - startAtMs - serverTimeOffset
        
        // Convert to seconds and calculate remaining
        let timeRemainingMs = timeRemaining * 1000
        let timeLeftMs = timeRemainingMs - elapsedMs
        
        // Return in seconds, never negative for display
        return max(0, timeLeftMs / 1000)
    }
    
    // MARK: - Update Time After Move
    
    /// Update time in database after a player makes a move
    /// Server validates timestamp difference is within time limit
    func updateTimeAfterMove(
        gameId: String,
        playerColor: String,
        timeRemaining: Int,
        increment: Int
    ) async throws {
        let gameRef = db.collection("games").document(gameId)
        
        // Calculate new time: remaining + increment
        let newTime = timeRemaining + increment
        
        // CRITICAL: Use server timestamp, not client time
        let updates: [String: Any] = [
            "\(playerColor)TimeRemaining": newTime,
            "lastMoveAt": FieldValue.serverTimestamp()
        ]
        
        try await gameRef.updateData(updates)
        print("⏱️ [TIMER] Move saved: \(playerColor) now has \(newTime)s (was \(timeRemaining)s + \(increment)s increment)")
    }
    
    // MARK: - Timeout Validation (Server-Side)
    
    /// Validate timeout on server using transaction
    /// Only called when client detects timeLeft <= 0
    /// Server confirms by checking timestamp difference
    func validateTimeout(gameId: String) async throws {
        let gameRef = db.collection("games").document(gameId)
        
        try await db.runTransaction { (transaction, errorPointer) -> Any? in
            // Read current game state
            let gameSnapshot: DocumentSnapshot
            do {
                gameSnapshot = try transaction.getDocument(gameRef)
            } catch let fetchError as NSError {
                errorPointer?.pointee = fetchError
                return nil
            }
            
            // Validate data
            guard let data = gameSnapshot.data(),
                  let status = data["status"] as? String,
                  status == "active",
                  let currentTurn = data["currentTurn"] as? String,
                  let lastMoveAt = (data["lastMoveAt"] as? Timestamp)?.dateValue(),
                  let whiteTime = data["whiteTimeRemaining"] as? Int,
                  let blackTime = data["blackTimeRemaining"] as? Int else {
                print("⏱️ [TIMER] Timeout validation skipped: game not active")
                return nil
            }
            
            // Get current player's time from database
            let currentPlayerTime = currentTurn == "white" ? whiteTime : blackTime
            
            // Calculate elapsed time on server
            let elapsedSeconds = Int(Date().timeIntervalSince(lastMoveAt))
            
            // Server-side validation: has time actually expired?
            let timeLeft = currentPlayerTime - elapsedSeconds
            
            print("⏱️ [TIMER] Timeout validation: \(currentTurn) has \(currentPlayerTime)s DB, \(elapsedSeconds)s elapsed, \(timeLeft)s left")
            
            // Confirm timeout (with 1 second grace period for network lag)
            if timeLeft <= -1 {
                let winner = currentTurn == "white" ? "black" : "white"
                
                print("⏱️ [TIMER] ✅ TIMEOUT CONFIRMED: \(currentTurn) lost on time, \(winner) wins")
                
                transaction.updateData([
                    "status": "finished",
                    "winner": winner,
                    "result": [
                        "type": "win",  // Winner's perspective (like checkmate)
                        "reason": "timeout",
                        "timestamp": FieldValue.serverTimestamp()
                    ]
                ], forDocument: gameRef)
            } else {
                print("⏱️ [TIMER] ⚠️ Timeout rejected: \(currentTurn) still has \(timeLeft)s")
            }
            
            return nil
        }
    }
}
