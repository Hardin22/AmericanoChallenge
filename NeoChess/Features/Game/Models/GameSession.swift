//
//  GameSession.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation
import FirebaseFirestore

/// Represents an active chess game
struct GameSession: Identifiable, Codable {
    @DocumentID var id: String?
    let whitePlayer: Player
    let blackPlayer: Player
    let timeControl: String
    var status: GameStatus
    var currentTurn: PlayerColor
    var fen: String // Chess position in FEN notation
    var moves: [String] // Array di mosse in notazione SAN (es: ["e4", "e5", "Nf3"])
    var whiteTimeRemaining: Double // seconds with decimal precision
    var blackTimeRemaining: Double // seconds with decimal precision
    let createdAt: Date
    var lastMoveAt: Date?
    
    // NUOVO: Draw offer e game result
    var drawOffer: DrawOffer?
    var result: GameResult?
    var winner: String?
    
    enum GameStatus: String, Codable {
        case active
        case finished
        case abandoned
    }
    
    enum PlayerColor: String, Codable {
        case white
        case black
    }
    
    enum CodingKeys: String, CodingKey {
        case id
        case whitePlayer
        case blackPlayer
        case timeControl
        case status
        case currentTurn
        case fen
        case moves
        case whiteTimeRemaining
        case blackTimeRemaining
        case createdAt
        case lastMoveAt
        case drawOffer
        case result
        case winner
    }
    
    /// Initial FEN position
    static let initialFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
    
    /// Create a new game
    static func newGame(
        whitePlayer: Player,
        blackPlayer: Player,
        timeControl: TimeControl
    ) -> GameSession {
        GameSession(
            whitePlayer: whitePlayer,
            blackPlayer: blackPlayer,
            timeControl: timeControl.displayText,
            status: .active,
            currentTurn: .white,
            fen: initialFEN,
            moves: [],
            whiteTimeRemaining: Double(timeControl.minutes * 60),
            blackTimeRemaining: Double(timeControl.minutes * 60),
            createdAt: Date(),
            lastMoveAt: nil,
            drawOffer: nil,
            result: nil,
            winner: nil
        )
    }
    
    /// Verifica se un player è parte della partita
    func isPlayer(_ playerId: String) -> Bool {
        return whitePlayer.id == playerId || blackPlayer.id == playerId
    }
    
    /// Ottiene il colore del player
    func playerColor(_ playerId: String) -> PlayerColor? {
        if whitePlayer.id == playerId { return .white }
        if blackPlayer.id == playerId { return .black }
        return nil
    }
    
    /// Verifica se è il turno del player
    func isPlayerTurn(_ playerId: String) -> Bool {
        guard let color = playerColor(playerId) else { return false }
        return currentTurn == color
    }
    
    /// Ottiene l'ID dell'avversario
    func opponentId(for playerId: String) -> String? {
        if whitePlayer.id == playerId { return blackPlayer.id }
        if blackPlayer.id == playerId { return whitePlayer.id }
        return nil
    }
}
