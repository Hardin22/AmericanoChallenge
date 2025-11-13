//
//  QueueEntry.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation
import FirebaseFirestore

/// Represents a player in the matchmaking queue
struct QueueEntry: Identifiable, Codable {
    @DocumentID var id: String?
    let userId: String
    let displayName: String
    let photoURL: String?
    let timeControl: String
    let timestamp: Date
    var status: Status
    var gameId: String?
    
    enum Status: String, Codable {
        case waiting
        case matched
    }
    
    enum CodingKeys: String, CodingKey {
        case id
        case userId
        case displayName
        case photoURL
        case timeControl
        case timestamp
        case status
        case gameId
    }
}
