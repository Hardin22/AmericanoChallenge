//
//  MoveHistoryBar.swift
//  NeoChess
//
//  Created by Francesco Albano on 07/11/25.
//

import SwiftUI
import Neumorphic

/// Barra elegante che mostra la cronologia delle mosse in notazione algebrica
struct MoveHistoryBar: View {
    let moves: [MoveRecord]
    let currentPositionIndex: Int
    let onMoveSelected: (String) -> Void
    
    var body: some View {
        ScrollViewReader { proxy in
            ZStack {
                // Blur gradients ai lati per indicare scrollabilità
                HStack {
                    // Blur a sinistra
                    LinearGradient(
                        colors: [
                            Color.Neumorphic.main,
                            Color.Neumorphic.main.opacity(0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 40)
                    .allowsHitTesting(false)
                    
                    Spacer()
                    
                    // Blur a destra
                    LinearGradient(
                        colors: [
                            Color.Neumorphic.main.opacity(0),
                            Color.Neumorphic.main
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 40)
                    .allowsHitTesting(false)
                }
                
                // ScrollView con le mosse
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        // Spazio iniziale per permettere lo scroll centrato
                        Spacer().frame(width: UIScreen.main.bounds.width / 2 - 60)
                        
                        ForEach(Array(moves.enumerated()), id: \.element.id) { index, moveRecord in
                            MoveNumberView(
                                moveRecord: moveRecord,
                                recordIndex: index,
                                totalMoves: moves.count,
                                currentPositionIndex: currentPositionIndex,
                                onMoveSelected: onMoveSelected
                            )
                            .id(moveRecord.id)
                        }
                        
                        // Spazio finale per permettere lo scroll centrato
                        Spacer().frame(width: UIScreen.main.bounds.width / 2 - 60)
                    }
                    .padding(.vertical, 12)
                }
            }
            .frame(height: 60)
            .onChange(of: currentPositionIndex) { newIndex in
                scrollToActiveMove(proxy: proxy, index: newIndex)
            }
            .onChange(of: moves.count) { _ in
                // Quando viene aggiunta una nuova mossa, scrolla se siamo alla posizione corrente
                if currentPositionIndex == -1 {
                    scrollToActiveMove(proxy: proxy, index: -1)
                }
            }
            .onAppear {
                // Scroll iniziale alla mossa attiva
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    scrollToActiveMove(proxy: proxy, index: currentPositionIndex)
                }
            }
        }
    }
    
    private func scrollToActiveMove(proxy: ScrollViewProxy, index: Int) {
        guard !moves.isEmpty else { return }
        
        let targetRecord: MoveRecord?
        
        if index == -1 {
            // Posizione corrente - mostra l'ultima mossa
            targetRecord = moves.last
        } else if index == -2 {
            // Posizione iniziale - mostra la prima mossa
            targetRecord = moves.first
        } else if index >= 0 {
            // Posizione specifica
            let recordIndex = index / 2
            if recordIndex < moves.count {
                targetRecord = moves[recordIndex]
            } else {
                targetRecord = nil
            }
        } else {
            targetRecord = nil
        }
        
        if let record = targetRecord {
            withAnimation(.easeInOut(duration: 0.3)) {
                proxy.scrollTo(record.id, anchor: .center)
            }
        }
    }
}

/// Vista per un singolo numero di mossa con le mosse del bianco e del nero
private struct MoveNumberView: View {
    let moveRecord: MoveRecord
    let recordIndex: Int
    let totalMoves: Int
    let currentPositionIndex: Int
    let onMoveSelected: (String) -> Void
    
    var body: some View {
        HStack(spacing: 6) {
            // Numero della mossa
            Text("\(moveRecord.moveNumber).")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.gray.opacity(0.7))
            
            // Mossa del bianco
            if let whiteSAN = moveRecord.whiteSAN, let fenAfterWhite = moveRecord.fenAfterWhite {
                let whiteIndex = recordIndex * 2
                let isActive = (currentPositionIndex == whiteIndex) || 
                              (currentPositionIndex == -1 && isLastMove() && moveRecord.blackSAN == nil)
                
                MoveButton(
                    san: whiteSAN,
                    fen: fenAfterWhite,
                    isActive: isActive,
                    onMoveSelected: onMoveSelected
                )
            }
            
            // Mossa del nero
            if let blackSAN = moveRecord.blackSAN, let fenAfterBlack = moveRecord.fenAfterBlack {
                let blackIndex = recordIndex * 2 + 1
                let isActive = (currentPositionIndex == blackIndex) || 
                              (currentPositionIndex == -1 && isLastMove() && moveRecord.blackSAN != nil)
                
                MoveButton(
                    san: blackSAN,
                    fen: fenAfterBlack,
                    isActive: isActive,
                    onMoveSelected: onMoveSelected
                )
            }
        }
    }
    
    private func isLastMove() -> Bool {
        // Verifica se questo record è l'ultimo nella lista
        return recordIndex == totalMoves - 1
    }
}

/// Pulsante per una singola mossa
private struct MoveButton: View {
    let san: String
    let fen: String
    let isActive: Bool
    let onMoveSelected: (String) -> Void
    
    var body: some View {
        Text(san)
            .font(.system(size: 13, weight: isActive ? .bold : .medium, design: .monospaced))
            .foregroundColor(isActive ? .primary : .secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .onTapGesture {
                onMoveSelected(fen)
            }
    }
}

// MARK: - Preview

#Preview {
    VStack {
        Spacer()
        
        MoveHistoryBar(
            moves: [
                MoveRecord(moveNumber: 1, whiteSAN: "e4", blackSAN: "e5", fenAfterWhite: "fen1", fenAfterBlack: "fen2"),
                MoveRecord(moveNumber: 2, whiteSAN: "Nf3", blackSAN: "Nc6", fenAfterWhite: "fen3", fenAfterBlack: "fen4"),
                MoveRecord(moveNumber: 3, whiteSAN: "Bb5", blackSAN: "a6", fenAfterWhite: "fen5", fenAfterBlack: "fen6"),
                MoveRecord(moveNumber: 4, whiteSAN: "Bxc6+", blackSAN: nil, fenAfterWhite: "fen7", fenAfterBlack: nil),
                MoveRecord(moveNumber: 1, whiteSAN: "e4", blackSAN: "e5", fenAfterWhite: "fen1", fenAfterBlack: "fen2"),
                MoveRecord(moveNumber: 2, whiteSAN: "Nf3", blackSAN: "Nc6", fenAfterWhite: "fen3", fenAfterBlack: "fen4"),
                MoveRecord(moveNumber: 3, whiteSAN: "Bb5", blackSAN: "a6", fenAfterWhite: "fen5", fenAfterBlack: "fen6"),
                MoveRecord(moveNumber: 4, whiteSAN: "Bxc6+", blackSAN: nil, fenAfterWhite: "fen7", fenAfterBlack: nil),
            ],
            currentPositionIndex: -1,
            onMoveSelected: { fen in
                print("Selected FEN: \(fen)")
            }
        )
        
        Spacer()
    }
    .background(Color(red: 0.93, green: 0.94, blue: 0.97))
}
