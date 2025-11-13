//
//  GameActionService.swift
//  NeoChess
//
//  Created by Francesco Albano on 08/11/25.
//

import Foundation
import FirebaseFirestore

/// Service per gestire le azioni di gioco (patta, abbandono, etc.)
final class GameActionService {
    
    private let db = FirebaseManager.shared.firestore
    private let firestoreService = FirestoreService()
    
    // MARK: - Error Types
    
    enum GameActionError: LocalizedError {
        case gameNotFound
        case playerNotInGame
        case gameAlreadyFinished
        case notPlayerTurn
        case drawOfferAlreadyPending
        case noDrawOfferPending
        case invalidAction
        
        var errorDescription: String? {
            switch self {
            case .gameNotFound:
                return "Partita non trovata"
            case .playerNotInGame:
                return "Non sei parte di questa partita"
            case .gameAlreadyFinished:
                return "La partita è già terminata"
            case .notPlayerTurn:
                return "Non è il tuo turno"
            case .drawOfferAlreadyPending:
                return "C'è già un'offerta di patta in corso"
            case .noDrawOfferPending:
                return "Nessuna offerta di patta da accettare"
            case .invalidAction:
                return "Azione non valida"
            }
        }
    }
    
    // MARK: - Draw Offer
    
    /// Offre una patta all'avversario
    func offerDraw(gameId: String, playerId: String) async throws {
        print("🤝 Offering draw in game: \(gameId) by player: \(playerId)")
        
        let gameRef = db.collection(Constants.FirebaseCollections.games).document(gameId)
        
        _ = try await db.runTransaction { transaction, errorPointer in
            let gameDoc: DocumentSnapshot
            do {
                gameDoc = try transaction.getDocument(gameRef)
            } catch let error as NSError {
                errorPointer?.pointee = error
                return nil
            }
            
            guard gameDoc.exists else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.gameNotFound.localizedDescription]
                )
                return nil
            }
            
            guard let game = try? gameDoc.data(as: GameSession.self) else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "Impossibile decodificare la partita"]
                )
                return nil
            }
            
            // Validazioni
            guard game.isPlayer(playerId) else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.playerNotInGame.localizedDescription]
                )
                return nil
            }
            
            guard game.status == .active else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.gameAlreadyFinished.localizedDescription]
                )
                return nil
            }
            
            // Verifica che non ci sia già un'offerta pending
            if let existingOffer = game.drawOffer, existingOffer.status == .pending {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.drawOfferAlreadyPending.localizedDescription]
                )
                return nil
            }
            
            // Crea nuova offerta
            let drawOffer = DrawOffer(
                offeredBy: playerId,
                timestamp: Date(),
                status: .pending
            )
            
            // Converti in dictionary per Firestore
            let drawOfferData: [String: Any] = [
                "offeredBy": drawOffer.offeredBy,
                "timestamp": Timestamp(date: drawOffer.timestamp),
                "status": drawOffer.status.rawValue
            ]
            
            transaction.updateData([
                "drawOffer": drawOfferData,
                "lastActionAt": FieldValue.serverTimestamp()
            ], forDocument: gameRef)
            
            print("✅ Draw offer created successfully")
            return nil
        }
    }
    
    /// Accetta l'offerta di patta
    func acceptDrawOffer(gameId: String, playerId: String) async throws {
        print("✅ Accepting draw offer in game: \(gameId) by player: \(playerId)")
        
        let gameRef = db.collection(Constants.FirebaseCollections.games).document(gameId)
        
        _ = try await db.runTransaction { transaction, errorPointer in
            let gameDoc: DocumentSnapshot
            do {
                gameDoc = try transaction.getDocument(gameRef)
            } catch let error as NSError {
                errorPointer?.pointee = error
                return nil
            }
            
            guard gameDoc.exists else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.gameNotFound.localizedDescription]
                )
                return nil
            }
            
            guard let game = try? gameDoc.data(as: GameSession.self) else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "Impossibile decodificare la partita"]
                )
                return nil
            }
            
            // Validazioni
            guard game.isPlayer(playerId) else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.playerNotInGame.localizedDescription]
                )
                return nil
            }
            
            guard game.status == .active else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.gameAlreadyFinished.localizedDescription]
                )
                return nil
            }
            
            guard let drawOffer = game.drawOffer,
                  drawOffer.status == .pending,
                  drawOffer.offeredBy != playerId else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.noDrawOfferPending.localizedDescription]
                )
                return nil
            }
            
            // Verifica che l'offerta sia ancora valida
            guard drawOffer.isValid else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "L'offerta di patta è scaduta"]
                )
                return nil
            }
            
            // Aggiorna offerta e risultato
            let updatedOffer = DrawOffer(
                offeredBy: drawOffer.offeredBy,
                timestamp: drawOffer.timestamp,
                status: .accepted
            )
            
            let result = GameResult(
                type: .draw,
                reason: .agreement,
                winner: nil,
                timestamp: Date()
            )
            
            let drawOfferData: [String: Any] = [
                "offeredBy": updatedOffer.offeredBy,
                "timestamp": Timestamp(date: updatedOffer.timestamp),
                "status": updatedOffer.status.rawValue
            ]
            
            let resultData: [String: Any] = [
                "type": result.type.rawValue,
                "reason": result.reason.rawValue,
                "winner": NSNull(),
                "timestamp": Timestamp(date: result.timestamp)
            ]
            
            transaction.updateData([
                "drawOffer": drawOfferData,
                "result": resultData,
                "status": GameSession.GameStatus.finished.rawValue,
                "lastActionAt": FieldValue.serverTimestamp()
            ], forDocument: gameRef)
            
            print("✅ Draw accepted - Game finished")
            return nil
        }
    }
    
    /// Rifiuta l'offerta di patta
    func declineDrawOffer(gameId: String, playerId: String) async throws {
        print("❌ Declining draw offer in game: \(gameId) by player: \(playerId)")
        
        let gameRef = db.collection(Constants.FirebaseCollections.games).document(gameId)
        
        _ = try await db.runTransaction { transaction, errorPointer in
            let gameDoc: DocumentSnapshot
            do {
                gameDoc = try transaction.getDocument(gameRef)
            } catch let error as NSError {
                errorPointer?.pointee = error
                return nil
            }
            
            guard gameDoc.exists else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.gameNotFound.localizedDescription]
                )
                return nil
            }
            
            guard let game = try? gameDoc.data(as: GameSession.self) else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "Impossibile decodificare la partita"]
                )
                return nil
            }
            
            // Validazioni
            guard game.isPlayer(playerId) else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.playerNotInGame.localizedDescription]
                )
                return nil
            }
            
            guard let drawOffer = game.drawOffer,
                  drawOffer.status == .pending,
                  drawOffer.offeredBy != playerId else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.noDrawOfferPending.localizedDescription]
                )
                return nil
            }
            
            // Aggiorna offerta a declined
            let updatedOffer = DrawOffer(
                offeredBy: drawOffer.offeredBy,
                timestamp: drawOffer.timestamp,
                status: .declined
            )
            
            let drawOfferData: [String: Any] = [
                "offeredBy": updatedOffer.offeredBy,
                "timestamp": Timestamp(date: updatedOffer.timestamp),
                "status": updatedOffer.status.rawValue
            ]
            
            transaction.updateData([
                "drawOffer": drawOfferData,
                "lastActionAt": FieldValue.serverTimestamp()
            ], forDocument: gameRef)
            
            print("✅ Draw declined")
            return nil
        }
    }
    
    // MARK: - Resignation
    
    /// Abbandona la partita
    func resignGame(gameId: String, playerId: String) async throws {
        print("🏳️ Player \(playerId) resigning from game: \(gameId)")
        
        let gameRef = db.collection(Constants.FirebaseCollections.games).document(gameId)
        
        _ = try await db.runTransaction { transaction, errorPointer in
            let gameDoc: DocumentSnapshot
            do {
                gameDoc = try transaction.getDocument(gameRef)
            } catch let error as NSError {
                errorPointer?.pointee = error
                return nil
            }
            
            guard gameDoc.exists else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.gameNotFound.localizedDescription]
                )
                return nil
            }
            
            guard let game = try? gameDoc.data(as: GameSession.self) else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "Impossibile decodificare la partita"]
                )
                return nil
            }
            
            // Validazioni
            guard game.isPlayer(playerId) else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.playerNotInGame.localizedDescription]
                )
                return nil
            }
            
            guard game.status == .active else {
                errorPointer?.pointee = NSError(
                    domain: "GameActionService",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: GameActionError.gameAlreadyFinished.localizedDescription]
                )
                return nil
            }
            
            // Determina il vincitore (l'avversario) come colore
            let resigningPlayerColor = game.playerColor(playerId)
            let winnerColor: String
            
            if resigningPlayerColor == .white {
                winnerColor = "black"
            } else {
                winnerColor = "white"
            }
            
            // Crea risultato
            let result = GameResult(
                type: .win,
                reason: .resignation,
                winner: winnerColor,
                timestamp: Date()
            )
            
            let resultData: [String: Any] = [
                "type": result.type.rawValue,
                "reason": result.reason.rawValue,
                "winner": winnerColor,
                "timestamp": Timestamp(date: result.timestamp)
            ]
            
            transaction.updateData([
                "result": resultData,
                "winner": winnerColor,
                "status": GameSession.GameStatus.finished.rawValue,
                "lastActionAt": FieldValue.serverTimestamp()
            ], forDocument: gameRef)
            
            print("✅ Resignation processed - Winner: \(winnerColor)")
            return nil
        }
    }
    
    // MARK: - Game Result
    
    /// Aggiorna il risultato della partita (per checkmate, timeout, etc.)
    func updateGameResult(
        gameId: String,
        result: GameResult
    ) async throws {
        print("🏁 Updating game result: \(gameId) - \(result.type.rawValue)")
        
        let gameRef = db.collection(Constants.FirebaseCollections.games).document(gameId)
        
        let resultData: [String: Any] = [
            "type": result.type.rawValue,
            "reason": result.reason.rawValue,
            "winner": result.winner ?? NSNull(),
            "timestamp": Timestamp(date: result.timestamp)
        ]
        
        try await gameRef.updateData([
            "result": resultData,
            "winner": result.winner ?? NSNull(),
            "status": GameSession.GameStatus.finished.rawValue,
            "lastActionAt": FieldValue.serverTimestamp()
        ])
        
        print("✅ Game result updated successfully")
    }
}
