//
//  ChessBoardView.swift
//  NeoChess
//
//      private func onMove(move: ChessKit.Move, isLegal: Bool, from: String, to: String, lan: String, promotionPiece: ChessKit.Piece.Kind?) {reated by Francesco Albano on 05/11/25.
//

import SwiftUI
import ChessboardKit
import ChessKit

/// Interactive chess board using ChessboardKit from rohanrhu
struct ChessBoardView: View {
    
    let size: CGFloat
    let isFlipped: Bool
    let isLight: Bool
    let coordinator: GameNavigationCoordinator?
    let gameId: String?
    let currentUserId: String?
    let remoteFen: String // FEN from Firebase to sync
    let remoteMoves: [String] // SAN moves from Firebase
    let onMoveMade: ((String, String, Bool) -> Void)? // (move SAN, new FEN, is white turn)
    
    // ChessboardModel gestisce la posizione con prospettiva corretta
    @State private var position: ChessboardModel
    @State private var moveHistory: [MoveRecord] = []
    @State private var currentPositionIndex: Int = -1 // -1 significa posizione corrente (alla fine della storia)
    @State private var lastSyncedFen = "" // Track last synced FEN to avoid loops
    @State private var lastSyncedMoveCount = 0 // Track how many moves we've synced to UI
    
    init(
        size: CGFloat = 350, 
        isFlipped: Bool = false, 
        coordinator: GameNavigationCoordinator? = nil,
        gameId: String? = nil,
        currentUserId: String? = nil,
        remoteFen: String = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        remoteMoves: [String] = [],
        onMoveMade: ((String, String, Bool) -> Void)? = nil
    ) {
        self.size = size
        self.isFlipped = isFlipped
        self.isLight = true
        self.coordinator = coordinator
        self.gameId = gameId
        self.currentUserId = currentUserId
        self.remoteFen = remoteFen
        self.remoteMoves = remoteMoves
        self.onMoveMade = onMoveMade
        
        // Imposta la prospettiva corretta: .white o .black
        _position = State(initialValue: ChessboardModel(
            fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
            perspective: isFlipped ? .black : .white
        ))
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Barra della cronologia delle mosse (componente separato)
            ChessBoardMoveHistoryView(
                moveHistory: moveHistory,
                currentPositionIndex: currentPositionIndex,
                currentPositionIndexBinding: $currentPositionIndex,
                position: position
            )
            
            Spacer().frame(height: 16)
            
            // Scacchiera con overlay di blocco
            ZStack {
                Chessboard(chessboardModel: position)
                    .onMove(onMove)
                    .frame(width: size, height: size)
                    .cornerRadius(4)
                    .shadow(color: .white.opacity(0.7), radius: 3, x: -2, y: -2)
                    .shadow(color: .black.opacity(0.2), radius: 3, x: 2, y: 2)
                
                // Overlay quando si sta navigando nella storia
                if currentPositionIndex != -1 {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.3))
                        .frame(width: size, height: size)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: currentPositionIndex != -1)
        }
        .onAppear {
            // Carica la posizione iniziale standard usando FEN
            ChessBoardPositionHelper.setupInitialPosition(
                position: position,
                moveHistory: &moveHistory
            )
            
            // Registra i callbacks di navigazione con il coordinator
            coordinator?.navigateBack = { [self] in
                ChessBoardNavigationHelper.navigateBack(
                    position: position,
                    moveHistory: moveHistory,
                    currentPositionIndex: &currentPositionIndex,
                    highlightCallback: { san, prevFen, currFen in
                        ChessBoardHighlightHelper.highlightMoveFromHistory(
                            position: position,
                            san: san,
                            previousFen: prevFen,
                            currentFen: currFen
                        )
                    },
                    clearHintCallback: {
                        position.clearHint()
                    }
                )
            }
            coordinator?.navigateForward = { [self] in
                ChessBoardNavigationHelper.navigateForward(
                    position: position,
                    moveHistory: moveHistory,
                    currentPositionIndex: &currentPositionIndex,
                    highlightCallback: { san, prevFen, currFen in
                        ChessBoardHighlightHelper.highlightMoveFromHistory(
                            position: position,
                            san: san,
                            previousFen: prevFen,
                            currentFen: currFen
                        )
                    },
                    restoreCallback: {
                        ChessBoardNavigationHelper.restoreCurrentPosition(
                            position: position,
                            moveHistory: moveHistory
                        )
                    }
                )
            }
        }
        .onChange(of: remoteFen) { oldFen, newFen in
            ChessBoardSyncHelper.syncRemoteFen(
                newFen: newFen,
                position: position,
                currentPositionIndex: currentPositionIndex,
                lastSyncedFen: &lastSyncedFen,
                remoteMoves: remoteMoves,
                highlightCallback: { san, currFen, newFen in
                    ChessBoardHighlightHelper.highlightLastMoveFromSAN(
                        position: position,
                        san: san,
                        currentFen: currFen,
                        newFen: newFen
                    )
                },
                checkGameEndCallback: {
                    checkGameEnd()
                }
            )
        }
        .onChange(of: remoteMoves) { oldMoves, newMoves in
            ChessBoardSyncHelper.rebuildMoveHistory(
                from: newMoves,
                moveHistory: &moveHistory,
                lastSyncedMoveCount: &lastSyncedMoveCount,
                remoteFen: remoteFen,
                onHistoryUpdated: {
                    // CRITICO: checkGameEnd viene chiamato DOPO che moveHistory è aggiornato
                    // Questo garantisce che la threefold repetition venga rilevata al momento giusto
                    checkGameEnd()
                }
            )
        }
    }
    
    // MARK: - Move Handling
    
    private func onMove(move: ChessKit.Move, isLegal: Bool, from: String, to: String, lan: String, promotionPiece: ChessKit.PieceKind?) {
        print("Move: Fen: \(position.fen) - Lan: \(lan)")
        
        // BLOCCO CRITTICO: Non permettere mosse se non siamo alla posizione corrente
        if currentPositionIndex != -1 {
            print("❌ MOSSA BLOCCATA: L'utente sta navigando nella storia (posizione \(currentPositionIndex))")
            print("   Per giocare, torna alla posizione corrente")
            
            // Ripristina la posizione visiva (nel caso ChessboardKit abbia già mosso il pezzo)
            // Questo previene inconsistenze visive
            let currentFen = position.fen
            position.fen = currentFen
            
            return
        }
        
        // BLOCCO: Impedisci al giocatore di muovere pezzi dell'avversario
        if let userId = currentUserId, let gameId = gameId {
            // Determina il colore del giocatore corrente
            let isCurrentPlayerWhite = !isFlipped // Se la scacchiera non è ruotata, il giocatore è bianco
            
            // Determina di chi è il turno dal FEN corrente
            let fenComponents = position.fen.split(separator: " ")
            let isWhiteTurnFromFen = fenComponents.count > 1 && fenComponents[1] == "w"
            
            // Se il turno non corrisponde al colore del giocatore, blocca la mossa
            if isCurrentPlayerWhite != isWhiteTurnFromFen {
                print("❌ MOSSA BLOCCATA: Non è il tuo turno!")
                print("   Sei \(isCurrentPlayerWhite ? "bianco" : "nero"), ma è il turno del \(isWhiteTurnFromFen ? "bianco" : "nero")")
                
                // Ripristina la posizione visiva
                let currentFen = position.fen
                position.fen = currentFen
                
                return
            }
        }
        
        if !isLegal {
            print("Illegal move: \(lan)")
            return
        }
        
        // Converti da LAN a SAN PRIMA di eseguire la mossa
        let san = NotationHelper.lanToSAN(lan: lan, move: move, game: position.game)
        print("SAN notation: \(san)")
        
        // Ora esegui la mossa sul motore di ChessKit interno al modello
        position.game.make(move: move)
        
        // Ottieni la nuova posizione
        let newPosition = position.game.position
        let newFEN = FenSerialization.default.serialize(position: newPosition)
        
        // NON aggiorniamo più moveHistory qui - verrà aggiornata da Firebase
        // tramite onChange(of: remoteMoves)
        
        // Determina il prossimo turno (dopo questa mossa) dal nuovo FEN
        let newFenComponents = newFEN.split(separator: " ")
        let nextIsWhiteTurn = newFenComponents.count > 1 && newFenComponents[1] == "w"
        
        // Aggiorna il FEN nel modello SENZA animazione (mossa del giocatore stesso)
        position.setFen(newFEN, lan: lan)
        
        // Highlight della mossa appena fatta
        ChessBoardHighlightHelper.highlightMove(
            position: position,
            from: from,
            to: to
        )
        
        // Traccia questo FEN come l'ultimo sincronizzato (per evitare loop)
        lastSyncedFen = newFEN
        
        // Notifica GameView della mossa completata con SAN, FEN e turno
        onMoveMade?(san, newFEN, nextIsWhiteTurn)
        
        // NOTA: checkGameEnd() viene chiamato DOPO che moveHistory è aggiornato
        // (vedi onChange(of: remoteMoves) più sotto)
    }
    
    

    
    
    // MARK: - Game End Detection
    
    private func checkGameEnd() {
        guard let gameId = gameId, let currentUserId = currentUserId else {
            print("⚠️ checkGameEnd: gameId o currentUserId mancante, skip controllo")
            return
        }
        
        GameEndDetectionHelper.checkGameEnd(
            game: position.game,
            fen: position.fen,
            gameId: gameId,
            moveHistory: moveHistory
        )
    }
}

// MARK: - Array Extension for Safe Access
extension Array {
    subscript(safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}

// MARK: - Preview

#Preview("Chess Board") {
    ZStack {
        Color(red: 0.93, green: 0.94, blue: 0.97)
            .ignoresSafeArea()
        VStack(spacing: 20) {
            Text("Posizione Iniziale")
                .font(.title2.bold())
            ChessBoardView()
        }
    }
}
