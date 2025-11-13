//
//  TimeControl.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation

/// Represents a chess time control (cadence)
struct TimeControl: Identifiable, Equatable {
    let id = UUID()
    let minutes: Int
    let increment: Int
    
    /// Display text for the time control (e.g., "1+0", "5+3")
    var displayText: String {
        "\(minutes)+\(increment)"
    }
    
    /// Category of the time control
    var category: TimeCategory {
        let totalTime = minutes * 60 + increment * 40 // Estimate ~40 moves
        
        if totalTime < 180 { // Less than 3 minutes
            return .bullet
        } else if totalTime < 600 { // Less than 10 minutes
            return .blitz
        } else if totalTime < 1800 { // Less than 30 minutes
            return .rapid
        } else {
            return .classical
        }
    }
    
    enum TimeCategory: String {
        case bullet = "Bullet"
        case blitz = "Blitz"
        case rapid = "Rapid"
        case classical = "Classical"
    }
}

// MARK: - Predefined Time Controls
extension TimeControl {
    static let popular: [TimeControl] = [
        TimeControl(minutes: 1, increment: 1),
        TimeControl(minutes: 3, increment: 2),
        TimeControl(minutes: 5, increment: 3),
        TimeControl(minutes: 10, increment: 0)
    ]
}
