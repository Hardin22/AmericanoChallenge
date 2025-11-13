//
//  Player.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation

/// Represents a chess player
struct Player: Codable, Identifiable {
    let id: String // Firebase userId
    let displayName: String
    let photoURL: String?
    
    enum CodingKeys: String, CodingKey {
        case id = "userId"
        case displayName
        case photoURL
    }
    
    /// Convert to dictionary for Firestore
    func toDictionary() -> [String: Any] {
        var dict: [String: Any] = [
            "userId": id,
            "displayName": displayName
        ]
        if let photoURL = photoURL {
            dict["photoURL"] = photoURL
        }
        return dict
    }
}
