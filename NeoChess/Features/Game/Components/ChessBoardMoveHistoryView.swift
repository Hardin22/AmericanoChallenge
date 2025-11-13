//
//  ChessBoardMoveHistoryView.swift
//  NeoChess
//
//  Created by Francesco Albano on 09/11/25.
//

import SwiftUI
import ChessboardKit
import ChessKit

/// Componente separato per la cronologia delle mosse della scacchiera
/// Gestisce la navigazione e l'highlight delle mosse
struct ChessBoardMoveHistoryView: View {
    
    // Input parameters
    let moveHistory: [MoveRecord]
    let currentPositionIndex: Int
    @Binding var currentPositionIndexBinding: Int
    let position: ChessboardModel
    
    var body: some View {
        MoveHistoryBar(
            moves: moveHistory,
            currentPositionIndex: currentPositionIndex
        ) { fen in
            // Quando l'utente clicca su una mossa, naviga a quella posizione
            ChessBoardNavigationHelper.jumpToPosition(
                fen: fen,
                position: position,
                moveHistory: moveHistory,
                currentPositionIndex: &currentPositionIndexBinding,
                highlightCallback: { san, prevFen, currFen in
                    ChessBoardHighlightHelper.highlightMoveFromHistory(
                        position: position,
                        san: san,
                        previousFen: prevFen,
                        currentFen: currFen
                    )
                }
            )
        }
    }
}

// MARK: - Preview

#Preview("Move History - Multiple Moves") {
    @Previewable @State var currentIndex = -1
    
    let mockPosition = ChessboardModel(
        fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        perspective: .white
    )
    
    let mockMoves: [MoveRecord] = [
        MoveRecord(
            moveNumber: 1,
            whiteSAN: "e4",
            blackSAN: "e5",
            fenAfterWhite: "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1",
            fenAfterBlack: "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2"
        ),
        MoveRecord(
            moveNumber: 2,
            whiteSAN: "Nf3",
            blackSAN: "Nc6",
            fenAfterWhite: "rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq - 1 2",
            fenAfterBlack: "r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3"
        ),
        MoveRecord(
            moveNumber: 3,
            whiteSAN: "Bc4",
            blackSAN: nil,
            fenAfterWhite: "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3",
            fenAfterBlack: nil
        )
    ]
    
    ZStack {
        Color(red: 0.93, green: 0.94, blue: 0.97)
            .ignoresSafeArea()
        
        VStack {
            Spacer()
            
            ChessBoardMoveHistoryView(
                moveHistory: mockMoves,
                currentPositionIndex: currentIndex,
                currentPositionIndexBinding: $currentIndex,
                position: mockPosition
            )
            .padding()
            
            Text("Current Index: \(currentIndex)")
                .font(.caption)
                .padding()
        }
    }
}

#Preview("Move History - Empty") {
    @Previewable @State var currentIndex = -1
    
    let mockPosition = ChessboardModel(
        fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        perspective: .white
    )
    
    ZStack {
        Color(red: 0.93, green: 0.94, blue: 0.97)
            .ignoresSafeArea()
        
        VStack {
            Spacer()
            
            ChessBoardMoveHistoryView(
                moveHistory: [],
                currentPositionIndex: currentIndex,
                currentPositionIndexBinding: $currentIndex,
                position: mockPosition
            )
            .padding()
        }
    }
}
