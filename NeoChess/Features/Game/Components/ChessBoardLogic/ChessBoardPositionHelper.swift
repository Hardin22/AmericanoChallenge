//
//  ChessBoardPositionHelper.swift
//  NeoChess
//
//  Created by Francesco Albano on 09/11/25.
//

import Foundation
import ChessboardKit

/// Helper per gestire il setup e reset delle posizioni sulla scacchiera
struct ChessBoardPositionHelper {
    
    // MARK: - Constants
    
    static let startingFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
    
    // MARK: - Public Methods
    
    /// Imposta la posizione iniziale della scacchiera
    static func setupInitialPosition(
        position: ChessboardModel,
        moveHistory: inout [MoveRecord]
    ) {
        // Imposta la posizione sul modello
        position.fen = startingFEN
        
        // Reset cronologia
        moveHistory = []
    }
    
    /// Reset alla posizione iniziale (senza cancellare moveHistory)
    static func resetToInitialPosition(
        position: ChessboardModel
    ) {
        position.fen = startingFEN
    }
}
