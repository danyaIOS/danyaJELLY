//
//  ShortcutsAccess.swift
//  Jelly
//
//  Siri / Shortcuts permission helpers for the hotd0g service connection.
//

import Foundation
import Intents
import UIKit

enum ShortcutsAccess {
    static var currentKey: String {
        key(for: INPreferences.siriAuthorizationStatus())
    }

    static func request(completion: @escaping (String) -> Void) {
        INPreferences.requestSiriAuthorization { status in
            DispatchQueue.main.async {
                completion(key(for: status))
            }
        }
    }

    static func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        DispatchQueue.main.async {
            UIApplication.shared.open(url)
        }
    }

    private static func key(for status: INSiriAuthorizationStatus) -> String {
        switch status {
        case .authorized: return "shortcuts_authorized"
        case .denied: return "shortcuts_denied"
        case .restricted: return "shortcuts_restricted"
        case .notDetermined: return "shortcuts_not_determined"
        @unknown default: return "shortcuts_not_determined"
        }
    }
}
