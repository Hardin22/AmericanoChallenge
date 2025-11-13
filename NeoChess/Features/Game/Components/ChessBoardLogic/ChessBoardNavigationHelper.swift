//
//  ChessBoardNavigationHelper.swift
//  NeoChess
//
//  Created by Francesco Albano on 09/11/25.
//

import Foundation
import SwiftUI
import ChessboardKit
import ChessKit

/// Helper per gestire la navigazione nella cronologia delle mosse
struct ChessBoardNavigationHelper {
    
    // MARK: - Jump to Position
    
    /// Salta a una posizione specifica usando il FEN
    static func jumpToPosition(
        fen: String,
        position: ChessboardModel,
        moveHistory: [MoveRecord],
        currentPositionIndex: inout Int,
        highlightCallback: (String, String, String) -> Void
    ) {
        // Salta alla posizione specificata dal FEN CON ANIMAZIONE
        withAnimation(.smooth(duration: 0.3)) {
            position.fen = fen
        }
        
        // Aggiorna l'indice della posizione corrente
        // Trova quale mossa corrisponde a questo FEN
        for (index, record) in moveHistory.enumerated() {
            if record.fenAfterWhite == fen {
                currentPositionIndex = index * 2 // Mossa del bianco
                // Highlight della mossa del bianco
                if let whiteSAN = record.whiteSAN {
                    let prevFen = index > 0 ? moveHistory[index-1].fenAfterBlack ?? "" : "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
                    highlightCallback(whiteSAN, prevFen, fen)
                }
                return
            }
            if record.fenAfterBlack == fen {
                currentPositionIndex = index * 2 + 1 // Mossa del nero
                // Highlight della mossa del nero
                if let blackSAN = record.blackSAN, let whiteFen = record.fenAfterWhite {
                    highlightCallback(blackSAN, whiteFen, fen)
                }
                return
            }
        }
        
        // Se non trovato, siamo alla posizione più recente
        currentPositionIndex = -1
    }
    
    // MARK: - Navigate Back
    
    /// Naviga alla mossa precedente nella cronologia
    static func navigateBack(
        position: ChessboardModel,
        moveHistory: [MoveRecord],
        currentPositionIndex: inout Int,
        highlightCallback: (String, String, String) -> Void,
        clearHintCallback: () -> Void
    ) {
        if moveHistory.isEmpty { return }
        
        // Se siamo alla posizione corrente (-1), vai all'ultima mossa
        if currentPositionIndex == -1 {
            // Trova l'ultima mossa valida e vai a quella precedente
            if let lastRecord = moveHistory.last {
                if lastRecord.fenAfterBlack != nil {
                    // L'ultima è una mossa del nero, vai a quella del bianco
                    currentPositionIndex = (moveHistory.count - 1) * 2
                    if let fen = lastRecord.fenAfterWhite, let whiteSAN = lastRecord.whiteSAN {
                        withAnimation(.smooth(duration: 0.3)) {
                            position.fen = fen
                        }
                        // Highlight
                        let prevFen = moveHistory.count > 1 ? (moveHistory[moveHistory.count - 2].fenAfterBlack ?? "") : "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
                        highlightCallback(whiteSAN, prevFen, fen)
                    }
                } else if moveHistory.count > 1 {
                    // L'ultima è del bianco, vai all'ultima mossa del nero del record precedente
                    let prevRecord = moveHistory[moveHistory.count - 2]
                    if let fen = prevRecord.fenAfterBlack, let blackSAN = prevRecord.blackSAN, let whiteFen = prevRecord.fenAfterWhite {
                        currentPositionIndex = (moveHistory.count - 2) * 2 + 1
                        withAnimation(.smooth(duration: 0.3)) {
                            position.fen = fen
                        }
                        highlightCallback(blackSAN, whiteFen, fen)
                    }
                } else {
                    // Solo una mossa del bianco, vai alla posizione iniziale
                    position.fen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
                    currentPositionIndex = -2
                    clearHintCallback()
                }
            }
            return
        }
        
        // Se siamo alla posizione iniziale, non fare nulla
        if currentPositionIndex == -2 {
            return
        }
        
        // Altrimenti vai alla mossa precedente
        if currentPositionIndex > 0 {
            currentPositionIndex -= 1
            let recordIndex = currentPositionIndex / 2
            let isBlackMove = currentPositionIndex % 2 == 1
            
            if let record = moveHistory[safe: recordIndex] {
                if isBlackMove, let fen = record.fenAfterBlack, let blackSAN = record.blackSAN, let whiteFen = record.fenAfterWhite {
                    withAnimation(.smooth(duration: 0.3)) {
                        position.fen = fen
                    }
                    highlightCallback(blackSAN, whiteFen, fen)
                } else if !isBlackMove, let fen = record.fenAfterWhite, let whiteSAN = record.whiteSAN {
                    withAnimation(.smooth(duration: 0.3)) {
                        position.fen = fen
                    }
                    let prevFen = recordIndex > 0 ? (moveHistory[recordIndex - 1].fenAfterBlack ?? "") : "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
                    highlightCallback(whiteSAN, prevFen, fen)
                }
            }
        } else {
            // Torna alla posizione iniziale
            position.fen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
            currentPositionIndex = -2 // Posizione iniziale
            clearHintCallback()
        }
    }
    
    // MARK: - Navigate Forward
    
    /// Naviga alla mossa successiva nella cronologia
    static func navigateForward(
        position: ChessboardModel,
        moveHistory: [MoveRecord],
        currentPositionIndex: inout Int,
        highlightCallback: (String, String, String) -> Void,
        restoreCallback: () -> Void
    ) {
        if moveHistory.isEmpty { return }
        
        // Calcola l'ultima posizione disponibile
        let lastIndex = if let lastRecord = moveHistory.last {
            lastRecord.fenAfterBlack != nil ? (moveHistory.count - 1) * 2 + 1 : (moveHistory.count - 1) * 2
        } else {
            -1
        }
        
        // Se siamo alla posizione iniziale
        if currentPositionIndex == -2 {
            if let firstRecord = moveHistory.first, let fen = firstRecord.fenAfterWhite, let whiteSAN = firstRecord.whiteSAN {
                currentPositionIndex = 0
                withAnimation(.smooth(duration: 0.3)) {
                    position.fen = fen
                }
                highlightCallback(whiteSAN, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", fen)
            }
            return
        }
        
        // Se siamo già alla fine
        if currentPositionIndex == -1 || currentPositionIndex >= lastIndex {
            return
        }
        
        // Vai alla mossa successiva
        currentPositionIndex += 1
        let recordIndex = currentPositionIndex / 2
        let isBlackMove = currentPositionIndex % 2 == 1
        
        if let record = moveHistory[safe: recordIndex] {
            if isBlackMove, let fen = record.fenAfterBlack, let blackSAN = record.blackSAN, let whiteFen = record.fenAfterWhite {
                withAnimation(.smooth(duration: 0.3)) {
                    position.fen = fen
                }
                highlightCallback(blackSAN, whiteFen, fen)
            } else if !isBlackMove, let fen = record.fenAfterWhite, let whiteSAN = record.whiteSAN {
                withAnimation(.smooth(duration: 0.3)) {
                    position.fen = fen
                }
                let prevFen = recordIndex > 0 ? (moveHistory[recordIndex - 1].fenAfterBlack ?? "") : "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
                highlightCallback(whiteSAN, prevFen, fen)
            }
        }
        
        // Se abbiamo raggiunto la fine, torna a -1
        if currentPositionIndex >= lastIndex {
            currentPositionIndex = -1
            // Aggiorna alla posizione reale più recente
            restoreCallback()
        }
    }
    
    // MARK: - Restore Current Position
    
    /// Ripristina la posizione corrente (l'ultima mossa giocata)
    static func restoreCurrentPosition(
        position: ChessboardModel,
        moveHistory: [MoveRecord]
    ) {
        if let lastRecord = moveHistory.last {
            if let fen = lastRecord.fenAfterBlack {
                position.fen = fen
            } else if let fen = lastRecord.fenAfterWhite {
                position.fen = fen
            }
        }
    }
}
