//
//  ShortcutsAccess.swift
//  Jelly
//
//  Siri / Shortcuts permission helpers for the hotd0g service connection.
//

import Foundation
import Intents
import UIKit
import Darwin

enum ShortcutsAccess {
    private typealias SecTaskCreateFromSelfFn = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias SecTaskCopyEntitlementFn = @convention(c) (CFTypeRef, CFString, UnsafeMutableRawPointer?) -> Unmanaged<CFTypeRef>?

    /// INPreferences raises an Objective-C exception (uncatchable from Swift)
    /// when the app was signed without the Siri entitlement — which is the case
    /// for the ad-hoc/unsigned release builds. Check the entitlement first via
    /// the Security framework's SecTask API so opening Settings or the engine
    /// screen never crashes. SecTask symbols are resolved dynamically because
    /// they are not exposed in the iOS Swift Security module.
    static var hasSiriEntitlement: Bool {
        guard let handle = dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_LAZY),
              let createSym = dlsym(handle, "SecTaskCreateFromSelf"),
              let copySym = dlsym(handle, "SecTaskCopyValueForEntitlement") else {
            return false
        }
        let create = unsafeBitCast(createSym, to: SecTaskCreateFromSelfFn.self)
        let copy = unsafeBitCast(copySym, to: SecTaskCopyEntitlementFn.self)
        guard let task = create(nil)?.takeRetainedValue(),
              let value = copy(task, "com.apple.developer.siri" as CFString, nil)?.takeRetainedValue() else {
            return false
        }
        if let flag = value as? Bool { return flag }
        if let number = value as? NSNumber { return number.boolValue }
        if let list = value as? [Any] { return !list.isEmpty }
        return false
    }

    static var currentKey: String {
        guard hasSiriEntitlement else { return "shortcuts_unavailable" }
        return key(for: INPreferences.siriAuthorizationStatus())
    }

    static func request(completion: @escaping (String) -> Void) {
        guard hasSiriEntitlement else {
            DispatchQueue.main.async { completion("shortcuts_unavailable") }
            return
        }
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
