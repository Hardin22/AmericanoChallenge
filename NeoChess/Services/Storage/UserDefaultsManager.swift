//
//  UserDefaultsManager.swift
//  NeoChess
//
//  Created by Francesco Albano on 04/11/25.
//

import Foundation

/// Manager for UserDefaults storage
final class UserDefaultsManager {
    
    static let shared = UserDefaultsManager()
    
    private let defaults = UserDefaults.standard
    
    private init() {}
    
    // MARK: - Authentication
    
    var isUserAuthenticated: Bool {
        get { defaults.bool(forKey: Constants.UserDefaultsKeys.isUserAuthenticated) }
        set { defaults.set(newValue, forKey: Constants.UserDefaultsKeys.isUserAuthenticated) }
    }
    
    var userID: String? {
        get { defaults.string(forKey: Constants.UserDefaultsKeys.userID) }
        set { defaults.set(newValue, forKey: Constants.UserDefaultsKeys.userID) }
    }
    
    var userEmail: String? {
        get { defaults.string(forKey: Constants.UserDefaultsKeys.userEmail) }
        set { defaults.set(newValue, forKey: Constants.UserDefaultsKeys.userEmail) }
    }
    
    // MARK: - Clear All Data
    
    func clearAllData() {
        isUserAuthenticated = false
        userID = nil
        userEmail = nil
    }
}
