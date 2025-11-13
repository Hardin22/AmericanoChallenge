//
//  GameNavigationCoordinator.swift
//  NeoChess
//
//  Created by Francesco Albano on 07/11/25.
//

import Foundation
import Combine

/// Coordinator per la navigazione tra le mosse della partita
class GameNavigationCoordinator: ObservableObject {
    var navigateBack: (() -> Void)?
    var navigateForward: (() -> Void)?
    
    func handleNavigateBack() {
        navigateBack?()
    }
    
    func handleNavigateForward() {
        navigateForward?()
    }
}
