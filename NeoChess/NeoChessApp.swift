//
//  NeoChessApp.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import SwiftUI
import FirebaseCore

@main
struct NeoChessApp: App {
    
    @StateObject private var authService = AuthenticationService()
    
    init() {
        // Configure Firebase
        FirebaseManager.configure()
    }
    
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(authService)
        }
    }
}
