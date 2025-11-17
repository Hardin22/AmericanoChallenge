//
//  GameEndDetectionHelper.swift
//  NeoChess
//
//  Created by Francesco Albano on 09/11/25.
//

import Foundation
import ChessboardKit
import ChessKit

/// Helper per rilevare le condizioni di fine partita (checkmate, stalemate, draw)
struct GameEndDetectionHelper {
    
    // MARK: - Public Methods
    
    /// Controlla tutte le condizioni di fine partita e salva il risultato se necessario
    static func checkGameEnd(
        game: ChessKit.Game,
        fen: String,
        gameId: String,
        moveHistory: [MoveRecord]
    ) {
        let actionService = GameActionService()
        
        // 1. CHECKMATE - Vittoria
        if game.isMate {
            print("♟️ CHECKMATE RILEVATO!")
            
            let fenComponents = fen.split(separator: " ")
            let currentTurnIsWhite = fenComponents.count > 1 && fenComponents[1] == "w"
            let winnerColor: String = currentTurnIsWhite ? "black" : "white"
            
            let result = GameResult(
                type: .win,
                reason: .checkmate,
                winner: winnerColor,
                timestamp: Date()
            )
            
            saveGameResult(result, actionService: actionService, gameId: gameId)
            return
        }
        
        // 2. STALEMATE - Patta (nessuna mossa legale ma non in scacco)
        if game.legalMoves.isEmpty && !game.isCheck {
            print("♟️ STALEMATE RILEVATO!")
            
            let result = GameResult(
                type: .draw,
                reason: .stalemate,
                winner: nil,
                timestamp: Date()
            )
            
            saveGameResult(result, actionService: actionService, gameId: gameId)
            return
        }
        
        // 3. MATERIALE INSUFFICIENTE - Patta
        if hasInsufficientMaterial(fen: fen) {
            print("♟️ MATERIALE INSUFFICIENTE RILEVATO!")
            
            let result = GameResult(
                type: .draw,
                reason: .insufficient,
                winner: nil,
                timestamp: Date()
            )
            
            saveGameResult(result, actionService: actionService, gameId: gameId)
            return
        }
        
        // 4. REGOLA DELLE 50 MOSSE - Patta (halfmove clock dal FEN)
        let fenComponents = fen.split(separator: " ")
        if fenComponents.count > 4, let halfmoves = Int(fenComponents[4]), halfmoves >= 100 {
            print("♟️ REGOLA DELLE 50 MOSSE RAGGIUNTA!")
            
            let result = GameResult(
                type: .draw,
                reason: .draw50Moves,
                winner: nil,
                timestamp: Date()
            )
            
            saveGameResult(result, actionService: actionService, gameId: gameId)
            return
        }
        
        // 5. RIPETIZIONE TRIPLA - Patta (controllo basato su history)
        if hasThreefoldRepetition(currentFen: fen, moveHistory: moveHistory) {
            print("♟️ RIPETIZIONE TRIPLA RILEVATA!")
            
            let result = GameResult(
                type: .draw,
                reason: .drawRepetition,
                winner: nil,
                timestamp: Date()
            )
            
            saveGameResult(result, actionService: actionService, gameId: gameId)
            return
        }
        
        print("🎲 Partita in corso, nessuna fine rilevata")
    }
    
    // MARK: - Private Helper Methods
    
    /// Salva il risultato della partita in Firebase
    private static func saveGameResult(_ result: GameResult, actionService: GameActionService, gameId: String) {
        Task {
            do {
                try await actionService.updateGameResult(
                    gameId: gameId,
                    result: result
                )
                print("✅ Risultato \(result.reason) salvato in Firebase")
            } catch {
                print("❌ Errore nel salvare risultato: \(error.localizedDescription)")
            }
        }
    }
    
    /// Controlla se c'è materiale insufficiente per dare scacco matto
    /// Basato sulle regole FIDE ufficiali
    private static func hasInsufficientMaterial(fen: String) -> Bool {
        let pieces = getPiecesFromFen(fen)
        
        // Conta i pezzi per colore
        let whitePieces = pieces.filter { $0.color == "w" }
        let blackPieces = pieces.filter { $0.color == "b" }
        
        let wQueens = whitePieces.filter { $0.type == "q" }.count
        let wRooks = whitePieces.filter { $0.type == "r" }.count
        let wBishops = whitePieces.filter { $0.type == "b" }.count
        let wKnights = whitePieces.filter { $0.type == "n" }.count
        let wPawns = whitePieces.filter { $0.type == "p" }.count
        
        let bQueens = blackPieces.filter { $0.type == "q" }.count
        let bRooks = blackPieces.filter { $0.type == "r" }.count
        let bBishops = blackPieces.filter { $0.type == "b" }.count
        let bKnights = blackPieces.filter { $0.type == "n" }.count
        let bPawns = blackPieces.filter { $0.type == "p" }.count
        
        // Se c'è una regina, torre o pedone, il matto è possibile
        if wQueens > 0 || wRooks > 0 || wPawns > 0 || bQueens > 0 || bRooks > 0 || bPawns > 0 {
            return false
        }
        
        // Caso 1: K vs K
        if wBishops == 0 && wKnights == 0 && bBishops == 0 && bKnights == 0 {
            return true
        }
        
        // Caso 2: K+B vs K o K vs K+B
        if (wBishops == 1 && wKnights == 0 && bBishops == 0 && bKnights == 0) ||
           (wBishops == 0 && wKnights == 0 && bBishops == 1 && bKnights == 0) {
            return true
        }
        
        // Caso 3: K+N vs K o K vs K+N
        if (wKnights == 1 && wBishops == 0 && bBishops == 0 && bKnights == 0) ||
           (wBishops == 0 && wKnights == 0 && bBishops == 0 && bKnights == 1) {
            return true
        }
        
        // Caso 4: K+B vs K+B (stesso colore di casella)
        if wBishops == 1 && wKnights == 0 && bBishops == 1 && bKnights == 0 {
            // Controlla se i vescovi sono su caselle dello stesso colore
            let whiteBishopSquares = pieces.filter { $0.color == "w" && $0.type == "b" }.map { $0.square }
            let blackBishopSquares = pieces.filter { $0.color == "b" && $0.type == "b" }.map { $0.square }
            
            if let wSquare = whiteBishopSquares.first, let bSquare = blackBishopSquares.first {
                let wIsWhiteSquare = isWhiteSquare(wSquare)
                let bIsWhiteSquare = isWhiteSquare(bSquare)
                
                if wIsWhiteSquare == bIsWhiteSquare {
                    return true // Stesso colore, insufficiente
                }
            }
        }
        
        // Tutti gli altri casi: materiale sufficiente
        return false
    }
    
    /// Controlla se c'è ripetizione tripla della posizione
    private static func hasThreefoldRepetition(currentFen: String, moveHistory: [MoveRecord]) -> Bool {
        // Estrae solo la parte della posizione dal FEN (ignora mosse e contatori)
        let currentPosition = currentFen.split(separator: " ").prefix(4).joined(separator: " ")
        
        // Conta quante volte questa posizione appare nella history
        // La posizione corrente NON è ancora nella history, quindi:
        // - Se appare 2 volte in history + 1 volta corrente = 3 ripetizioni totali
        var count = 0
        
        // Controlla tutte le posizioni nella history
        for record in moveHistory {
            // Controlla la posizione dopo la mossa del bianco
            if let fenAfterWhite = record.fenAfterWhite {
                let position = fenAfterWhite.split(separator: " ").prefix(4).joined(separator: " ")
                if position == currentPosition {
                    count += 1
                }
            }
            
            // Controlla la posizione dopo la mossa del nero (se esiste)
            if let fenAfterBlack = record.fenAfterBlack {
                let position = fenAfterBlack.split(separator: " ").prefix(4).joined(separator: " ")
                if position == currentPosition {
                    count += 1
                }
            }
            
            // Early exit: se la posizione appare 2 volte in history + 1 corrente = 3 totali
            if count >= 2 {
                return true
            }
        }
        
        // Ripetizione tripla se appare almeno 2 volte in history (+ 1 corrente = 3)
        return false
    }
    
    /// Estrae i pezzi dal FEN
    private static func getPiecesFromFen(_ fen: String) -> [(type: String, color: String, square: String)] {
        var pieces: [(type: String, color: String, square: String)] = []
        
        let fenParts = fen.split(separator: " ")
        guard !fenParts.isEmpty else { return pieces }
        
        let boardString = String(fenParts[0])
        let ranks = boardString.split(separator: "/")
        
        for (rankIndex, rank) in ranks.enumerated() {
            var fileIndex = 0
            
            for char in rank {
                if char.isNumber, let skip = Int(String(char)) {
                    fileIndex += skip
                } else {
                    let color = char.isUppercase ? "w" : "b"
                    let type = char.lowercased()
                    let file = String(Character(UnicodeScalar(97 + fileIndex)!)) // a-h
                    let rankNumber = 8 - rankIndex
                    let square = "\(file)\(rankNumber)"
                    
                    pieces.append((type: type, color: color, square: square))
                    fileIndex += 1
                }
            }
        }
        
        return pieces
    }
    
    /// Determina se una casella è bianca o nera
    private static func isWhiteSquare(_ square: String) -> Bool {
        guard square.count == 2 else { return false }
        
        let file = square.first!.asciiValue! - 97 // a=0, b=1, ...
        let rank = square.last!.wholeNumberValue! - 1 // 1=0, 2=1, ...
        
        return (file + UInt8(rank)) % 2 == 0
    }
}
