//
//  DrawOffer.swift
//  NeoChess
//
//  Created by Francesco Albano on 08/11/25.
//

import Foundation

/// Rappresenta un'offerta di patta
struct DrawOffer: Codable, Equatable {
    let offeredBy: String      // Player ID che ha offerto la patta
    let timestamp: Date         // Quando è stata offerta
    var status: DrawOfferStatus // Stato dell'offerta
    
    enum DrawOfferStatus: String, Codable {
        case pending    // In attesa di risposta
        case accepted   // Accettata
        case declined   // Rifiutata
        case expired    // Scaduta (timeout)
    }
    
    /// Verifica se l'offerta è ancora valida (30 secondi)
    var isValid: Bool {
        let expirationTime: TimeInterval = 30
        return status == .pending && Date().timeIntervalSince(timestamp) < expirationTime
    }
    
    /// Tempo rimanente in secondi
    var remainingSeconds: Int {
        let expirationTime: TimeInterval = 30
        let elapsed = Date().timeIntervalSince(timestamp)
        let remaining = expirationTime - elapsed
        return max(0, Int(remaining))
    }
}
