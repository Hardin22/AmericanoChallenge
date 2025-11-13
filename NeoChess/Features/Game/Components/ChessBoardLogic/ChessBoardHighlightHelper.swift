//
//  ChessBoardHighlightHelper.swift
//  NeoChess
//
//  Created by Francesco Albano on 09/11/25.
//

import Foundation
import ChessboardKit
import ChessKit

/// Helper per gestire l'evidenziazione delle mosse sulla scacchiera
struct ChessBoardHighlightHelper {
    
    // MARK: - Public Methods
    
    /// Evidenzia una mossa usando i quadrati from e to
    static func highlightMove(
        position: ChessboardModel,
        from: String,
        to: String
    ) {
        position.clearHint()
        position.hint([from, to])
    }
    
    /// Evidenzia l'ultima mossa ricevuta da Firebase usando SAN e FEN
    static func highlightLastMoveFromSAN(
        position: ChessboardModel,
        san: String,
        currentFen: String,
        newFen: String
    ) {
        // Crea un game temporaneo dalla posizione precedente
        guard let previousPosition = try? FenSerialization.default.deserialize(fen: currentFen) else {
            return
        }
        
        let tempGame = ChessKit.Game(position: previousPosition)
        
        // Trova la mossa che corrisponde al SAN
        let legalMoves = tempGame.legalMoves
        for move in legalMoves {
            // Converti move in LAN format manualmente: from + to (es: e2e4)
            let lan = "\(move.from.description)\(move.to.description)"
            let moveSAN = NotationHelper.lanToSAN(lan: lan, move: move, game: tempGame)
            if moveSAN == san {
                // Trovata la mossa, evidenziala
                let fromSquare = move.from.description
                let toSquare = move.to.description
                highlightMove(position: position, from: fromSquare, to: toSquare)
                return
            }
        }
    }
    
    /// Evidenzia una mossa dalla history (per navigazione)
    static func highlightMoveFromHistory(
        position: ChessboardModel,
        san: String,
        previousFen: String,
        currentFen: String
    ) {
        highlightLastMoveFromSAN(
            position: position,
            san: san,
            currentFen: previousFen,
            newFen: currentFen
        )
    }
}
