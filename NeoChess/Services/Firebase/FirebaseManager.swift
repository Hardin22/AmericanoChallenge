//
//  FirebaseManager.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

/// Singleton manager for Firebase configuration and services
final class FirebaseManager {
    
    static let shared = FirebaseManager()
    
    let auth: Auth
    let firestore: Firestore
    
    private init() {
        // Firebase will be configured in the App file
        self.auth = Auth.auth()
        self.firestore = Firestore.firestore()
        
        configureFirestore()
    }
    
    /// Configure Firebase app
    static func configure() {
        FirebaseApp.configure()
    }
    
    /// Configure Firestore settings
    private func configureFirestore() {
        let settings = FirestoreSettings()
        settings.cacheSettings = MemoryCacheSettings()
        firestore.settings = settings
    }
}
