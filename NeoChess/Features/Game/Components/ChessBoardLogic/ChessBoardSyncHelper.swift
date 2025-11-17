//
//  ChessBoardSyncHelper.swift
//  NeoChess
//
//  Created by Francesco Albano on 09/11/25.
//

import Foundation
import SwiftUI
import ChessboardKit
import ChessKit

/// Helper per sincronizzare la scacchiera con Firebase
struct ChessBoardSyncHelper {
    
    // MARK: - Remote FEN Sync
    
    /// Sincronizza il FEN ricevuto da Firebase con animazione
    static func syncRemoteFen(
        newFen: String,
        position: ChessboardModel,
        currentPositionIndex: Int,
        lastSyncedFen: inout String,
        remoteMoves: [String],
        highlightCallback: (String, String, String) -> Void,
        checkGameEndCallback: () -> Void
    ) {
        // Evita loop: non sincronizzare se è lo stesso FEN
        guard newFen != lastSyncedFen else {
            return
        }
        
        // Evita di sovrascrivere se stiamo navigando nella storia
        guard currentPositionIndex == -1 else {
            print("⏸️ Sync paused: navigating history")
            return
        }
        
        // Evita di sovrascrivere il FEN locale che è più recente
        let currentFen = position.fen
        guard newFen != currentFen else {
            lastSyncedFen = newFen
            return
        }
        
        print("🔄 Syncing remote FEN from Firebase")
        print("   Old: \(currentFen)")
        print("   New: \(newFen)")
        
        // Aggiorna la posizione CON ANIMAZIONE usando withAnimation
        withAnimation(.smooth(duration: 0.3)) {
            position.fen = newFen
        }
        
        lastSyncedFen = newFen
        
        // Highlight dell'ultima mossa ricevuta da Firebase
        if let lastMove = remoteMoves.last {
            highlightCallback(lastMove, currentFen, newFen)
        }
        
        print("✅ Position synced with animation")
        
        // Verifica la fine del gioco
        checkGameEndCallback()
    }
    
    // MARK: - Move History Sync
    
    /// Aggiunge l'ultima mossa dall'array Firebase alla moveHistory
    static func rebuildMoveHistory(
        from moves: [String],
        moveHistory: inout [MoveRecord],
        lastSyncedMoveCount: inout Int,
        remoteFen: String,
        onHistoryUpdated: (() -> Void)? = nil
    ) {
        // Se l'array è vuoto, svuota la history
        guard !moves.isEmpty else {
            moveHistory.removeAll()
            lastSyncedMoveCount = 0
            return
        }
        
        // Se abbiamo già tutte le mosse, non fare nulla
        guard moves.count > lastSyncedMoveCount else {
            return
        }
        
        print("📝 Adding move #\(moves.count) to history")
        
        // Prendi solo l'ultima mossa aggiunta
        let lastMove = moves.last!
        let moveIndex = moves.count - 1
        let moveNumber = (moveIndex / 2) + 1
        let isWhiteMove = (moveIndex % 2 == 0)
        
        // Usa il FEN corrente dal database (remoteFen) che corrisponde a questa mossa
        let fenForThisMove = remoteFen
        
        if isWhiteMove {
            // Mossa del bianco - crea nuovo record
            let record = MoveRecord(
                moveNumber: moveNumber,
                whiteSAN: lastMove,
                blackSAN: nil,
                fenAfterWhite: fenForThisMove,
                fenAfterBlack: nil
            )
            moveHistory.append(record)
            print("✅ Added white move: \(lastMove) at move #\(moveNumber)")
        } else {
            // Mossa del nero - aggiorna l'ultimo record
            if var lastRecord = moveHistory.last {
                moveHistory.removeLast()
                let updatedRecord = MoveRecord(
                    moveNumber: lastRecord.moveNumber,
                    whiteSAN: lastRecord.whiteSAN,
                    blackSAN: lastMove,
                    fenAfterWhite: lastRecord.fenAfterWhite,
                    fenAfterBlack: fenForThisMove
                )
                moveHistory.append(updatedRecord)
                print("✅ Added black move: \(lastMove) at move #\(moveNumber)")
            }
        }
        
        // Aggiorna il contatore
        lastSyncedMoveCount = moves.count
        
        // Notifica che la history è stata aggiornata (per checkGameEnd)
        onHistoryUpdated?()
    }
}
