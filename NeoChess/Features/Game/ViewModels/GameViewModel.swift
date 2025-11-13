//
//  GameViewModel.swift
//  NeoChess
//
//  Created by Francesco Albano on 08/11/25.
//

import Foundation
import Combine
import FirebaseFirestore

/// ViewModel per gestire lo stato e la logica della partita
@MainActor
final class GameViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var gameSession: GameSession?
    @Published var isLoading = true
    @Published var error: Error?
    
    // Popup states
    @Published var showDrawOfferPopup = false
    @Published var showGameResultPopup = false
    @Published var showResignConfirmation = false
    @Published var drawOfferPending = false // Richiesta di patta in attesa
    @Published var drawOfferDenied = false // Richiesta di patta rifiutata
    
    // MARK: - Private Properties
    
    private let gameId: String
    private let currentUserId: String
    private var gameListener: ListenerRegistration?
    private var drawOfferTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    
    private let firestoreService = FirestoreService()
    private let gameActionService = GameActionService()
    private let timerService = GameTimerService()
    
    // MARK: - Initialization
    
    init(gameId: String, currentUserId: String) {
        self.gameId = gameId
        self.currentUserId = currentUserId
    }
    
    deinit {
        // Cleanup non può essere chiamato direttamente da deinit perché richiede main actor
        // La cleanup viene gestita tramite onDisappear in GameView
        gameListener?.remove()
        drawOfferTimer?.invalidate()
    }
    
    // MARK: - Lifecycle
    
    func loadGame() {
        print("🎮 Loading game: \(gameId)")
        
        gameListener = firestoreService.observeGame(gameId: gameId) { [weak self] game in
            guard let self = self else { return }
            
            Task { @MainActor in
                self.isLoading = false
                
                if let game = game {
                    let previousDrawOffer = self.gameSession?.drawOffer
                    let previousResult = self.gameSession?.result
                    
                    self.gameSession = game
                    
                    // Gestisci draw offer changes
                    self.handleDrawOfferChange(
                        previous: previousDrawOffer,
                        current: game.drawOffer
                    )
                    
                    // Gestisci game result changes
                    self.handleGameResultChange(
                        previous: previousResult,
                        current: game.result
                    )
                } else {
                    self.error = NSError(
                        domain: "GameViewModel",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Partita non trovata"]
                    )
                }
            }
        }
    }
    
    func cleanup() {
        print("🧹 Cleaning up GameViewModel")
        gameListener?.remove()
        drawOfferTimer?.invalidate()
        cancellables.removeAll()
    }
    
    // MARK: - Draw Offer Actions
    
    func offerDraw() {
        guard let game = gameSession else { return }
        guard game.isPlayer(currentUserId) else { return }
        
        // Imposta pending state
        drawOfferPending = true
        drawOfferDenied = false
        
        Task {
            do {
                try await gameActionService.offerDraw(
                    gameId: gameId,
                    playerId: currentUserId
                )
                print("✅ Draw offer sent")
            } catch {
                self.error = error
                drawOfferPending = false
                print("❌ Failed to offer draw: \(error.localizedDescription)")
            }
        }
    }
    
    func acceptDrawOffer() {
        Task {
            do {
                try await gameActionService.acceptDrawOffer(
                    gameId: gameId,
                    playerId: currentUserId
                )
                showDrawOfferPopup = false
                print("✅ Draw accepted")
            } catch {
                self.error = error
                print("❌ Failed to accept draw: \(error.localizedDescription)")
            }
        }
    }
    
    func declineDrawOffer() {
        Task {
            do {
                try await gameActionService.declineDrawOffer(
                    gameId: gameId,
                    playerId: currentUserId
                )
                showDrawOfferPopup = false
                print("✅ Draw declined")
            } catch {
                self.error = error
                print("❌ Failed to decline draw: \(error.localizedDescription)")
            }
        }
    }
    
    // MARK: - Resignation
    
    func requestResignation() {
        showResignConfirmation = true
    }
    
    func confirmResign() {
        Task {
            do {
                try await gameActionService.resignGame(
                    gameId: gameId,
                    playerId: currentUserId
                )
                showResignConfirmation = false
                print("✅ Resignation processed")
            } catch {
                self.error = error
                print("❌ Failed to resign: \(error.localizedDescription)")
            }
        }
    }
    
    func cancelResign() {
        showResignConfirmation = false
        print("🚫 Resignation cancelled")
    }
    
    // MARK: - Private Handlers
    
    private func handleDrawOfferChange(
        previous: DrawOffer?,
        current: DrawOffer?
    ) {
        guard let currentOffer = current else {
            // Draw offer removed or completed
            showDrawOfferPopup = false
            drawOfferTimer?.invalidate()
            drawOfferPending = false // Reset pending quando la richiesta è completata
            return
        }
        
        // Check if this is a new or updated offer
        let isNewOffer = previous?.timestamp != currentOffer.timestamp
        let isPending = currentOffer.status == .pending
        let isRecipient = currentOffer.offeredBy != currentUserId
        let isOfferer = currentOffer.offeredBy == currentUserId
        
        if isNewOffer && isPending && isRecipient {
            // Show popup to opponent
            showDrawOfferToOpponent(offer: currentOffer)
        }
        
        // If offer declined or expired, hide popup
        if currentOffer.status != .pending {
            showDrawOfferPopup = false
            drawOfferTimer?.invalidate()
            
            // Se la richiesta è stata rifiutata e io sono l'offerente
            if currentOffer.status == .declined && isOfferer {
                drawOfferPending = false
                drawOfferDenied = true
                
                // Reset "Draw Denied" dopo 5 secondi
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                    drawOfferDenied = false
                }
            } else if currentOffer.status == .accepted {
                // Patta accettata
                drawOfferPending = false
                drawOfferDenied = false
            } else {
                // Altri casi (expired, ecc.)
                drawOfferPending = false
                drawOfferDenied = false
            }
        }
    }
    
    private func showDrawOfferToOpponent(offer: DrawOffer) {
        guard let game = gameSession else { return }
        
        // Show draw offer popup
        showDrawOfferPopup = true
        
        // Start timer for auto-decline
        startDrawOfferTimer(offer: offer)
    }
    
    private func startDrawOfferTimer(offer: DrawOffer) {
        drawOfferTimer?.invalidate()
        
        drawOfferTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            
            Task { @MainActor in
                if !offer.isValid {
                    // Auto-decline expired offer
                    self.declineDrawOffer()
                    self.drawOfferTimer?.invalidate()
                }
            }
        }
    }
    
    private func handleGameResultChange(
        previous: GameResult?,
        current: GameResult?
    ) {
        guard let result = current, previous == nil else { return }
        
        // Game just finished - show popup
        showGameResultPopup = true
    }
    
    // MARK: - Helper Properties
    
    var opponentName: String {
        guard let game = gameSession else { return "Avversario" }
        
        if game.whitePlayer.id == currentUserId {
            return game.blackPlayer.displayName
        } else {
            return game.whitePlayer.displayName
        }
    }
    
    var isMyTurn: Bool {
        guard let game = gameSession else { return false }
        return game.isPlayerTurn(currentUserId)
    }
    
    var canOfferDraw: Bool {
        guard let game = gameSession else { return false }
        
        // Can't offer if game is finished
        guard game.status == .active else { return false }
        
        // Can't offer if there's already a pending offer
        if let offer = game.drawOffer, offer.status == .pending {
            return false
        }
        
        return true
    }
    
    // MARK: - Move Synchronization
    
    /// Salva una mossa su Firebase e aggiorna il tempo
    func saveMove(san: String, newFen: String, isWhiteTurn: Bool) async throws {
        print("💾 Saving move: \(san)")
        
        guard let game = gameSession else { return }
        
        // Determina quale giocatore ha appena mosso (turno PRIMA della mossa)
        let playerWhoMoved: String = game.currentTurn == .white ? "white" : "black"
        
        // Usa lastMoveAt se disponibile, altrimenti createdAt
        let lastMoveTime = game.lastMoveAt ?? game.createdAt
        
        // IMPORTANTE: Usa il timer service per calcolare il tempo PRECISO con serverTimeOffset
        // Questo evita il bug del "+1 secondo" causato da arrotondamenti e latenza
        let isCurrentPlayerTurn = true // Sempre true perché stiamo salvando la mossa del giocatore corrente
        let baseTime = playerWhoMoved == "white" ? game.whiteTimeRemaining : game.blackTimeRemaining
        
        let timeRemaining = timerService.calculateTimeRemaining(
            timeRemaining: baseTime,
            lastMoveAt: lastMoveTime,
            currentTurn: isCurrentPlayerTurn
        )
        
        print("⏱️ [SAVE MOVE] \(playerWhoMoved) time: \(baseTime)s in DB → \(timeRemaining)s calculated")
        
        // Estrai increment dal timeControl string (formato: "5+3" -> increment è 3)
        let increment = extractIncrement(from: game.timeControl)
        
        // Aggiorna la mossa
        let newTurn: GameSession.PlayerColor = isWhiteTurn ? .white : .black
        try await firestoreService.addMove(
            gameId: gameId,
            move: san,
            newFen: newFen,
            newTurn: newTurn
        )
        
        // Aggiorna il tempo con increment
        try await timerService.updateTimeAfterMove(
            gameId: gameId,
            playerColor: playerWhoMoved,
            timeRemaining: timeRemaining,
            increment: increment
        )
        
        print("✅ Move \(san) saved: \(timeRemaining)s + \(increment)s increment = \(timeRemaining + increment)s")
    }
    
    /// Estrae il valore di increment dalla stringa timeControl (es: "5+3" -> 3)
    private func extractIncrement(from timeControl: String) -> Int {
        let components = timeControl.split(separator: "+")
        if components.count == 2, let increment = Int(components[1]) {
            return increment
        }
        return 0 // Nessun increment
    }
    
    /// Ritorna le mosse correnti per la sincronizzazione
    var currentMoves: [String] {
        gameSession?.moves ?? []
    }
    
    /// Ritorna il FEN corrente
    var currentFen: String {
        gameSession?.fen ?? "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
    }
}
