//
//  NotationHelper.swift
//  NeoChess
//
//  Created by Francesco Albano on 07/11/25.
//

import Foundation
import ChessKit

/// Helper per convertire mosse LAN in SAN
struct NotationHelper {
    
    /// Converte una mossa da LAN (Long Algebraic Notation) a SAN (Standard Algebraic Notation)
    /// Es: "e2e4" -> "e4", "g1f3" -> "Nf3", "e1g1" -> "O-O"
    static func lanToSAN(lan: String, move: Move, game: Game) -> String {
        // Estrai le coordinate
        guard lan.count >= 4 else { return lan }
        
        let fromSquare = String(lan.prefix(2))
        let toSquare = String(lan.dropFirst(2).prefix(2))
        
        // Controlla promozione (es: e7e8q)
        let promotion = lan.count > 4 ? String(lan.suffix(1)) : nil
        
        // Ottieni il pezzo sulla casella di partenza
        guard let piece = game.position.board[fromSquare] else { return lan }
        
        // Controlla se è una cattura
        let isCapture = game.position.board[toSquare] != nil
        
        var san = ""
        
        // Gestisci arrocco
        if piece.kind == .king {
            if fromSquare == "e1" && toSquare == "g1" { 
                san = "O-O"
                return addCheckIndicator(san, afterMove: move, in: game)
            }
            if fromSquare == "e1" && toSquare == "c1" { 
                san = "O-O-O"
                return addCheckIndicator(san, afterMove: move, in: game)
            }
            if fromSquare == "e8" && toSquare == "g8" { 
                san = "O-O"
                return addCheckIndicator(san, afterMove: move, in: game)
            }
            if fromSquare == "e8" && toSquare == "c8" { 
                san = "O-O-O"
                return addCheckIndicator(san, afterMove: move, in: game)
            }
        }
        
        // Per i pezzi (non pedoni), aggiungi la lettera del pezzo
        if piece.kind != .pawn {
            san += pieceToLetter(piece.kind)
            
            // Aggiungi disambiguazione se necessario
            san += getDisambiguation(piece: piece, from: fromSquare, to: toSquare, game: game)
        } else if isCapture {
            // Per i pedoni in cattura, aggiungi la colonna di partenza
            san += String(fromSquare.first!)
        }
        
        // Aggiungi 'x' se è una cattura
        if isCapture {
            san += "x"
        }
        
        // Aggiungi la casella di destinazione
        san += toSquare
        
        // Aggiungi promozione
        if let promo = promotion {
            san += "=" + promo.uppercased()
        }
        
        // Aggiungi + per scacco e # per scaccomatto
        return addCheckIndicator(san, afterMove: move, in: game)
    }
    
    /// Aggiunge + per scacco o # per scaccomatto
    private static func addCheckIndicator(_ san: String, afterMove move: Move, in game: Game) -> String {
        // Crea una copia della posizione corrente
        var testGame = Game(position: game.position)
        
        // Esegui la mossa sulla copia
        testGame.make(move: move)
        
        // Controlla se il re avversario è sotto scacco
        if testGame.isCheck {
            // Controlla se è scaccomatto
            if testGame.isMate {
                return san + "#"
            } else {
                return san + "+"
            }
        }
        
        return san
    }
    
    private static func pieceToLetter(_ kind: PieceKind) -> String {
        switch kind {
        case .king: return "K"
        case .queen: return "Q"
        case .rook: return "R"
        case .bishop: return "B"
        case .knight: return "N"
        case .pawn: return ""
        }
    }
    
    private static func getDisambiguation(piece: Piece, from: String, to: String, game: Game) -> String {
        // Trova altri pezzi dello stesso tipo che possono muovere nella stessa casella
        let sameKindMoves = game.legalMoves.filter { move in
            guard let movePiece = game.position.board[move.from.description] else { return false }
            return movePiece.kind == piece.kind &&
                   movePiece.color == piece.color &&
                   move.to.description == to &&
                   move.from.description != from
        }
        
        if sameKindMoves.isEmpty {
            return ""
        }
        
        let fromFile = String(from.first!)
        let fromRank = String(from.last!)
        
        // Controlla se basta il file
        let sameFile = sameKindMoves.contains { move in
            String(move.from.description.first!) == fromFile
        }
        
        if !sameFile {
            return fromFile
        }
        
        // Controlla se basta il rank
        let sameRank = sameKindMoves.contains { move in
            String(move.from.description.last!) == fromRank
        }
        
        if !sameRank {
            return fromRank
        }
        
        // Serve sia file che rank
        return from
    }
}

/// Struttura per memorizzare una mossa con il suo FEN e notazione
struct MoveRecord: Identifiable, Equatable {
    let id = UUID()
    let moveNumber: Int
    let whiteSAN: String?
    let blackSAN: String?
    let fenAfterWhite: String?
    let fenAfterBlack: String?
    
    static func == (lhs: MoveRecord, rhs: MoveRecord) -> Bool {
        lhs.id == rhs.id
    }
}

