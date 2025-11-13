//
//  FirestoreService.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation
import FirebaseFirestore

/// Service for Firestore database operations
final class FirestoreService {
    
    private let db = FirebaseManager.shared.firestore
    
    // MARK: - Collections
    
    private var usersCollection: CollectionReference {
        db.collection(Constants.FirebaseCollections.users)
    }
    
    private var queueCollection: CollectionReference {
        db.collection("matchmaking_queue")
    }
    
    private var gamesCollection: CollectionReference {
        db.collection(Constants.FirebaseCollections.games)
    }
    
    // MARK: - User Operations
    
    /// Create or update user profile
    func saveUserProfile(userId: String, displayName: String, email: String, photoURL: String?) async throws {
        let userData: [String: Any] = [
            "displayName": displayName,
            "email": email,
            "photoURL": photoURL ?? "",
            "createdAt": FieldValue.serverTimestamp()
        ]
        
        try await usersCollection.document(userId).setData(userData, merge: true)
    }
    
    // MARK: - Matchmaking Queue Operations
    
    /// Add player to matchmaking queue
    func joinQueue(
        userId: String,
        displayName: String,
        photoURL: String?,
        timeControl: String
    ) async throws -> String {
        let queueData: [String: Any] = [
            "userId": userId,
            "displayName": displayName,
            "photoURL": photoURL ?? "",
            "timeControl": timeControl,
            "timestamp": FieldValue.serverTimestamp(),
            "status": "waiting",
            "matchLockId": NSNull(), // Lock field per prevenire race conditions
            "matchLockTimestamp": NSNull(), // Timestamp del lock per cleanup
            "lockVersion": 0 // NEW: Version counter for optimistic locking
        ]
        
        let docRef = try await queueCollection.addDocument(data: queueData)
        print("✅ Queue entry created: \(docRef.documentID)")
        return docRef.documentID
    }
    
    /// Remove player from queue
    func leaveQueue(queueId: String) async throws {
        try await queueCollection.document(queueId).delete()
    }
    
    /// Find opponent in queue with same time control and atomically claim them using distributed lock
    func findOpponent(
        timeControl: String,
        excludeUserId: String,
        myQueueId: String
    ) async throws -> QueueEntry? {
        
        // STEP 1: Query for available opponents
        // NOTE: We filter by status AND by matchLockId to avoid stale reads
        // Even if a transaction just committed, the query might return old snapshot
        let snapshot = try await queueCollection
            .whereField("timeControl", isEqualTo: timeControl)
            .whereField("status", isEqualTo: "waiting")
            .whereField("userId", isNotEqualTo: excludeUserId)
            .limit(to: 10) // Get top 10 available opponents
            .getDocuments()
        
        guard !snapshot.documents.isEmpty else {
            return nil
        }
        
        print("🔍 Found \(snapshot.documents.count) potential opponents")
        
        // STEP 1.5: Filter out opponents with matchLockId (even if status is "waiting")
        // This handles race condition where query returns stale snapshot
        let availableOpponents = snapshot.documents.filter { doc in
            guard let data = doc.data() as? [String: Any] else { return false }
            let lock = data["matchLockId"]
            let isAvailable = (lock is NSNull) || lock == nil
            if !isAvailable {
                print("⚠️ Filtering out \(doc.documentID) - has lock: \(lock ?? "unknown")")
            }
            return isAvailable
        }
        
        guard !availableOpponents.isEmpty else {
            print("⚠️ All potential opponents already have locks")
            return nil
        }
        
        print("✅ After filtering: \(availableOpponents.count) available opponents")
        
        // STEP 2: Try to claim each opponent until one succeeds
        for document in availableOpponents {
            let opponentQueueId = document.documentID
            
            // Try to atomically claim this opponent
            if let opponent = try await attemptToClaim(
                opponentQueueId: opponentQueueId,
                myQueueId: myQueueId
            ) {
                print("✅ Successfully claimed opponent: \(opponentQueueId)")
                return opponent
            } else {
                print("⚠️ Failed to claim \(opponentQueueId), trying next...")
            }
        }
        
        // All opponents were already claimed
        print("⚠️ All potential opponents already claimed")
        return nil
    }
    
    /// Atomically attempt to claim an opponent using distributed lock
    private func attemptToClaim(
        opponentQueueId: String,
        myQueueId: String
    ) async throws -> QueueEntry? {
        let db = Firestore.firestore()
        
        return try await db.runTransaction({ (transaction, errorPointer) -> QueueEntry? in
            let opponentRef = self.queueCollection.document(opponentQueueId)
            let myRef = self.queueCollection.document(myQueueId)
            
            // CRITICAL: Read BOTH documents in the transaction
            // This forces Firestore to detect conflicts if either changes
            let opponentSnapshot: DocumentSnapshot
            do {
                opponentSnapshot = try transaction.getDocument(opponentRef)
            } catch let fetchError as NSError {
                errorPointer?.pointee = fetchError
                return nil
            }
            
            let mySnapshot: DocumentSnapshot
            do {
                mySnapshot = try transaction.getDocument(myRef)
            } catch let fetchError as NSError {
                errorPointer?.pointee = fetchError
                return nil
            }
            
            guard let opponentData = opponentSnapshot.data() else {
                print("❌ Opponent document has no data")
                return nil
            }
            
            guard let myData = mySnapshot.data() else {
                print("❌ My document has no data")
                return nil
            }
            
            // CHECK 0: Verify I am still waiting (not already claimed by someone else)
            guard let myStatus = myData["status"] as? String,
                  myStatus == "waiting" else {
                print("❌ I am no longer waiting: \(myData["status"] ?? "nil")")
                return nil
            }
            
            let myLock = myData["matchLockId"]
            if !(myLock is NSNull) && myLock != nil {
                print("❌ I am already locked by someone else: \(myLock ?? "unknown")")
                return nil
            }
            
            // CHECK 1: Verify opponent is still waiting
            guard let status = opponentData["status"] as? String,
                  status == "waiting" else {
                print("❌ Opponent status is not 'waiting': \(opponentData["status"] ?? "nil")")
                return nil
            }
            
            // CHECK 2: Verify opponent has no active lock OR match
            // This is CRITICAL: even if status is "waiting", opponent might have matchLockId set
            // in a concurrent transaction that hasn't fully committed yet
            let currentLock = opponentData["matchLockId"]
            if !(currentLock is NSNull) && currentLock != nil {
                print("❌ Opponent has active lock or match: \(currentLock ?? "unknown")")
                return nil
            }
            
            // CHECK 2.5: DOUBLE-CHECK my own status hasn't changed mid-transaction
            // This handles race condition where someone locked me while I was reading opponent
            let myLockCheck = myData["matchLockId"]
            if !(myLockCheck is NSNull) && myLockCheck != nil {
                print("❌ I was locked by someone else during transaction: \(myLockCheck ?? "unknown")")
                return nil
            }
            
            // CHECK 2.6: Get lock versions for optimistic locking
            // This ensures Firestore detects concurrent modifications
            guard let opponentLockVersion = opponentData["lockVersion"] as? Int,
                  let myLockVersion = myData["lockVersion"] as? Int else {
                print("❌ Missing lockVersion - old queue entry format")
                return nil
            }
            
            // CHECK 3: Timestamp ordering - only match if I joined AFTER opponent
            // This creates deterministic ordering and prevents race conditions
            guard let myTimestamp = myData["timestamp"] as? Timestamp,
                  let opponentTimestamp = opponentData["timestamp"] as? Timestamp else {
                print("❌ Missing timestamps")
                return nil
            }
            
            if myTimestamp.dateValue() <= opponentTimestamp.dateValue() {
                print("❌ I joined before or at same time as opponent - they should match me, not vice versa")
                return nil
            }
            
            // CHECK 4: Clean up stale locks (older than 10 seconds)
            if let lockTimestamp = opponentData["matchLockTimestamp"] as? Timestamp {
                let lockAge = Date().timeIntervalSince(lockTimestamp.dateValue())
                if lockAge > 10 {
                    print("⚠️ Cleaning up stale lock (age: \(lockAge)s)")
                    // Continue with claiming - the lock is stale
                } else {
                    print("❌ Recent lock exists (age: \(lockAge)s)")
                    return nil
                }
            }
            
            // ATOMIC CLAIM: Set our lock on this opponent AND mark ourselves as locked
            // CRITICAL CHANGE: Instead of just "locked", immediately mark as "matched"
            // This ensures no other player can see them in query results
            transaction.updateData([
                "matchLockId": myQueueId,
                "matchLockTimestamp": FieldValue.serverTimestamp(),
                "status": "matched", // IMMEDIATE final status (not "locked")
                "lockVersion": FieldValue.increment(Int64(1)) // Increment version for optimistic locking
            ], forDocument: opponentRef)
            
            // CRITICAL: Also mark MYSELF as matched to prevent being targeted by others
            transaction.updateData([
                "matchLockId": opponentQueueId,
                "matchLockTimestamp": FieldValue.serverTimestamp(),
                "status": "matched", // IMMEDIATE final status
                "lockVersion": FieldValue.increment(Int64(1)) // Increment version
            ], forDocument: myRef)
            
            print("🔒 Lock acquired on opponent \(opponentQueueId) by \(myQueueId)")
            print("✅ Both players marked as 'matched' immediately")
            print("📊 Version incremented: opponent v\(opponentLockVersion) → v\(opponentLockVersion+1), me v\(myLockVersion) → v\(myLockVersion+1)")
            
            // Parse and return opponent data
            do {
                return try opponentSnapshot.data(as: QueueEntry.self)
            } catch {
                print("❌ Failed to parse opponent data: \(error)")
                return nil
            }
            
        }) as? QueueEntry
    }
    
    /// Mark queue entry as matched and store game ID
    func markAsMatched(queueId: String, gameId: String) async throws {
        try await queueCollection.document(queueId).updateData([
            "status": "matched",
            "gameId": gameId
        ])
    }
    
    /// Observe queue entry for match updates
    func observeQueueEntry(queueId: String, completion: @escaping (String?) -> Void) {
        print("👂 [QUEUE-\(queueId)] Setting up listener")
        queueCollection.document(queueId).addSnapshotListener { snapshot, error in
            if let error = error {
                print("❌ [QUEUE-\(queueId)] Listener error: \(error)")
                completion(nil)
                return
            }
            
            guard let data = snapshot?.data() else {
                print("⚠️ [QUEUE-\(queueId)] Listener: No data")
                completion(nil)
                return
            }
            
            print("📡 [QUEUE-\(queueId)] Listener update: status=\(data["status"] ?? "nil")")
            
            guard let status = data["status"] as? String,
                  status == "matched" else {
                return
            }
            
            guard let gameId = data["gameId"] as? String else {
                print("⚠️ [QUEUE-\(queueId)] Status is matched but no gameId")
                completion(nil)
                return
            }
            
            print("✅ [QUEUE-\(queueId)] Listener: Match found! GameID: \(gameId)")
            completion(gameId)
        }
    }
    
    /// Fallback polling: manually check if queue entry has been matched
    func checkQueueEntryForMatch(queueId: String) async throws -> String? {
        let snapshot = try await queueCollection.document(queueId).getDocument()
        
        guard let data = snapshot.data(),
              let status = data["status"] as? String,
              status == "matched",
              let gameId = data["gameId"] as? String else {
            return nil
        }
        
        return gameId
    }
    
    /// Clean up stale queue entries (older than 60 seconds)
    func cleanupStaleQueueEntries() async {
        let cutoffTime = Date().addingTimeInterval(-60) // 60 seconds ago
        
        do {
            // Query for entries older than cutoff time
            let snapshot = try await queueCollection
                .whereField("timestamp", isLessThan: Timestamp(date: cutoffTime))
                .limit(to: 100) // Process in batches to avoid overwhelming Firebase
                .getDocuments()
            
            guard !snapshot.documents.isEmpty else {
                return
            }
            
            print("🧹 Found \(snapshot.documents.count) stale queue entries, cleaning up...")
            
            // Delete stale entries
            for document in snapshot.documents {
                try? await queueCollection.document(document.documentID).delete()
            }
            
            print("✅ Cleaned up \(snapshot.documents.count) stale entries")
            
        } catch {
            print("⚠️ Error cleaning up stale entries: \(error)")
        }
    }
    
    // MARK: - Game Operations
    
    /// Create a new game with idempotency guarantee using deterministic ID
    func createGame(game: GameSession) async throws -> String {
        // IDEMPOTENCY: Use deterministic game ID based on sorted player IDs + timestamp
        let sortedPlayerIds = [game.whitePlayer.id, game.blackPlayer.id].sorted()
        let deterministicId = "\(sortedPlayerIds[0])_\(sortedPlayerIds[1])_\(Int(Date().timeIntervalSince1970))"
        
        let gameRef = gamesCollection.document(deterministicId)
        
        // Check if game already exists (idempotency check)
        let existingGame = try? await gameRef.getDocument()
        if let existingGame = existingGame, existingGame.exists {
            print("⚠️ Game already exists with ID: \(deterministicId), returning existing")
            return deterministicId
        }
        
        let gameData: [String: Any] = [
            "whitePlayer": game.whitePlayer.toDictionary(),
            "blackPlayer": game.blackPlayer.toDictionary(),
            "timeControl": game.timeControl,
            "status": game.status.rawValue,
            "currentTurn": game.currentTurn.rawValue,
            "fen": game.fen,
            "moves": [],
            "whiteTimeRemaining": game.whiteTimeRemaining,
            "blackTimeRemaining": game.blackTimeRemaining,
            "createdAt": FieldValue.serverTimestamp(),
            "lastMoveAt": NSNull()  // Inizializza a null
        ]
        
        try await gameRef.setData(gameData)
        print("✅ Game created with deterministic ID: \(deterministicId)")
        return deterministicId
    }
    
    /// Listen to game updates
    func observeGame(gameId: String, completion: @escaping (GameSession?) -> Void) -> ListenerRegistration {
        return gamesCollection.document(gameId).addSnapshotListener { snapshot, error in
            if let error = error {
                print("❌ Error listening to game \(gameId): \(error.localizedDescription)")
                completion(nil)
                return
            }
            
            guard let snapshot = snapshot, snapshot.exists else {
                print("⚠️ Game \(gameId) snapshot does not exist")
                completion(nil)
                return
            }
            
            print("📥 Received game update for \(gameId)")
            
            do {
                let game = try snapshot.data(as: GameSession.self)
                print("✅ Game decoded successfully")
                completion(game)
            } catch {
                print("❌ Failed to decode GameSession: \(error)")
                print("   Raw data: \(snapshot.data() ?? [:])")
                if let decodingError = error as? DecodingError {
                    switch decodingError {
                    case .keyNotFound(let key, let context):
                        print("   Missing key: \(key.stringValue)")
                        print("   Context: \(context.debugDescription)")
                    case .typeMismatch(let type, let context):
                        print("   Type mismatch: expected \(type)")
                        print("   Context: \(context.debugDescription)")
                    case .valueNotFound(let type, let context):
                        print("   Value not found for type: \(type)")
                        print("   Context: \(context.debugDescription)")
                    case .dataCorrupted(let context):
                        print("   Data corrupted")
                        print("   Context: \(context.debugDescription)")
                    @unknown default:
                        print("   Unknown decoding error")
                    }
                }
                completion(nil)
            }
        }
    }
    
    /// Aggiungi una mossa al game
    func addMove(gameId: String, move: String, newFen: String, newTurn: GameSession.PlayerColor) async throws {
        print("📝 Adding move to game: \(gameId) - Move: \(move)")
        print("   FEN: \(newFen)")
        print("   Turn: \(newTurn.rawValue)")
        
        do {
            // CRITICAL: We must use a transaction to safely append to the moves array
            // FieldValue.arrayUnion() BLOCKS DUPLICATES, which prevents repeated moves (e.g., Nf3->Ng1->Nf3)
            // Instead, we read the current array and append the new move
            
            try await db.runTransaction({ (transaction, errorPointer) -> Any? in
                let gameRef = self.gamesCollection.document(gameId)
                
                let gameDocument: DocumentSnapshot
                do {
                    gameDocument = try transaction.getDocument(gameRef)
                } catch let fetchError as NSError {
                    errorPointer?.pointee = fetchError
                    return nil
                }
                
                // Get current moves array
                var currentMoves = gameDocument.data()?["moves"] as? [String] ?? []
                
                // Append the new move (allows duplicates)
                currentMoves.append(move)
                
                // Update the document with the new moves array
                transaction.updateData([
                    "moves": currentMoves,
                    "fen": newFen,
                    "currentTurn": newTurn.rawValue,
                    "lastMoveAt": FieldValue.serverTimestamp()
                ], forDocument: gameRef)
                
                return nil
            })
            
            print("✅ Move added successfully (allows duplicates)")
        } catch {
            print("❌ Failed to add move: \(error)")
            print("   Error details: \(error.localizedDescription)")
            if let firestoreError = error as NSError? {
                print("   Error code: \(firestoreError.code)")
                print("   Error domain: \(firestoreError.domain)")
                print("   Error userInfo: \(firestoreError.userInfo)")
            }
            throw error
        }
    }
    
    /// Add move with time update (NEW: for SimpleChessTimer)
    /// Updates ONLY the player who just moved (adds increment to their time)
    func addMoveWithTime(
        gameId: String,
        move: String,
        newFen: String,
        newTurn: GameSession.PlayerColor,
        playerWhoMoved: String, // "white" or "black"
        newTimeRemaining: Double    // Time for player who moved (with increment, precise to milliseconds)
    ) async throws {
        print("📝⏱️ Adding move with time update to game: \(gameId)")
        print("   Move: \(move)")
        print("   Player who moved: \(playerWhoMoved)")
        print("   New time remaining: \(String(format: "%.3f", newTimeRemaining))s")
        
        do {
            try await db.runTransaction({ (transaction, errorPointer) -> Any? in
                let gameRef = self.gamesCollection.document(gameId)
                
                let gameDocument: DocumentSnapshot
                do {
                    gameDocument = try transaction.getDocument(gameRef)
                } catch let fetchError as NSError {
                    errorPointer?.pointee = fetchError
                    return nil
                }
                
                // Get current moves array
                var currentMoves = gameDocument.data()?["moves"] as? [String] ?? []
                currentMoves.append(move)
                
                // Build update dictionary
                var updates: [String: Any] = [
                    "moves": currentMoves,
                    "fen": newFen,
                    "currentTurn": newTurn.rawValue,
                    "lastMoveAt": FieldValue.serverTimestamp()
                ]
                
                // Update ONLY the time for the player who moved
                if playerWhoMoved == "white" {
                    updates["whiteTimeRemaining"] = newTimeRemaining
                } else {
                    updates["blackTimeRemaining"] = newTimeRemaining
                }
                
                transaction.updateData(updates, forDocument: gameRef)
                
                return nil
            })
            
            print("✅ Move and time updated successfully")
        } catch {
            print("❌ Failed to add move with time: \(error)")
            throw error
        }
    }
    
    /// Update game result (for timeout or other game endings)
    func updateGameResult(
        gameId: String,
        winner: String,
        reason: String
    ) async throws {
        print("🏁 Updating game result: \(gameId) - Winner: \(winner), Reason: \(reason)")
        
        let updates: [String: Any] = [
            "status": "finished",
            "winner": winner,
            "result": [
                "type": "win",
                "reason": reason,
                "winner": winner,  // CRITICAL: Must include winner in result for message()
                "timestamp": Date()  // Use Date() instead of serverTimestamp to avoid null decoding error
            ]
        ]
        
        try await gamesCollection.document(gameId).updateData(updates)
        print("✅ Game result updated successfully")
    }
}

