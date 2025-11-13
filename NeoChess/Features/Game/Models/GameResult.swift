//
//  GameResult.swift
//  NeoChess
//
//  Created by Francesco Albano on 08/11/25.
//

import Foundation

/// Rappresenta il risultato finale di una partita
struct GameResult: Codable, Equatable {
    let type: ResultType          // Tipo di risultato
    let reason: ResultReason      // Motivo del risultato
    let winner: String?           // ID del vincitore (null se patta)
    let timestamp: Date           // Quando è finita la partita
    
    enum ResultType: String, Codable {
        case win    // Vittoria
        case draw   // Patta
        case loss   // Sconfitta (usato per context del player)
    }
    
    enum ResultReason: String, Codable {
        case resignation    // Abbandono
        case agreement      // Accordo (patta accettata)
        case checkmate      // Scaccomatto
        case stalemate      // Stallo
        case timeout        // Tempo scaduto
        case draw50Moves    // Regola delle 50 mosse
        case drawRepetition // Ripetizione posizione (3 volte)
        case insufficient   // Materiale insufficiente
    }
    
    /// Messaggio descrittivo del risultato
    /// - Parameter playerColor: Il colore del giocatore ("white" o "black")
    func message(for playerColor: String) -> String {
        let isWinner = winner == playerColor
        let isDraw = type == .draw
        
        if isDraw {
            switch reason {
            case .agreement:
                return "By agreement"
            case .stalemate:
                return "By stalemate"
            case .draw50Moves:
                return "By 50-move rule"
            case .drawRepetition:
                return "By threefold repetition"
            case .insufficient:
                return "By insufficient material"
            default:
                return "Draw"
            }
        }
        
        
        let reasonText: String
        
        switch reason {
        case .resignation:
            reasonText = isWinner ? "By opponent resignation" : "By resignation"
        case .checkmate:
            reasonText = "By checkmate"
        case .timeout:
            reasonText = "On time"
        default:
            reasonText = ""
        }
        
        return "\(reasonText)"
    }
    
    /// Icona SF Symbol per il risultato
    /// - Parameter playerColor: Il colore del giocatore ("white" o "black")
    func icon(for playerColor: String) -> String {
        let isWinner = winner == playerColor
        let isDraw = type == .draw
        
        if isDraw {
            return "equal.circle.fill"
        }
        
        return isWinner ? "crown.fill" : "xmark.circle.fill"
    }
}
