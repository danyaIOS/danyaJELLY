//
//  LicenseManager.swift
//  Jelly
//
//  Offline key system: keys are HMAC-signed tokens issued only by the developer
//  (via keys/issue_keys.py in the repository). A key can be universal or bound
//  to one device (by its 8-hex device code), and lasts 1 / 7 / 30 days or forever.
//

import Foundation
import SwiftUI
import CryptoKit
import UIKit

struct KeyPayload: Equatable {
    let days: Int          // 0 = forever, otherwise 1, 7 or 30
    let deviceCode: String? // 8 hex chars, nil = universal key
}

enum KeyVerificationError: Error {
    case malformed
    case badSignature
    case wrongDevice
    case universalNotAllowed
}

enum JellyKeys {
    /// Shared with keys/issue_keys.py.
    static let secret = "Jelly-Key-Secret-2026-danyaJELLY-9f3c7a1e5b2d4c6f"
    /// Release stage: a universal key (no device part) works on every device.
    /// Set to true once every user should get a personal, device-bound key.
    static let enforceDeviceBinding = false

    static func currentDeviceCode() -> String {
        let base = UIDevice.current.identifierForVendor?.uuidString ?? UIDevice.current.name
        let digest = SHA256.hash(data: Data(base.utf8))
        return digest.prefix(4).map { String(format: "%02X", $0) }.joined()
    }

    static func verify(_ rawKey: String) -> Result<KeyPayload, KeyVerificationError> {
        var token = rawKey.uppercased().filter { $0.isLetter || $0.isNumber }
        if token.hasPrefix("JELLY"), token.count == 25 {
            token.removeFirst(5)
        }
        guard let data = base32Decode(token), data.count == 12 else {
            return .failure(.malformed)
        }
        let payload = data.prefix(6)
        let signature = data.suffix(6)
        let key = SymmetricKey(data: Data(secret.utf8))
        let mac = Data(HMAC<SHA256>.authenticationCode(for: payload, using: key).prefix(6))
        guard mac == signature else {
            return .failure(.badSignature)
        }
        let bytes = [UInt8](payload)
        guard bytes[0] == 0x4A, [0, 1, 7, 30].contains(Int(bytes[1])) else {
            return .failure(.malformed)
        }
        let days = Int(bytes[1])
        let deviceHex = bytes[2..<6].map { String(format: "%02X", $0) }.joined()
        let device: String? = deviceHex == "00000000" ? nil : deviceHex
        if let device {
            guard device == currentDeviceCode() else {
                return .failure(.wrongDevice)
            }
        } else if enforceDeviceBinding {
            return .failure(.universalNotAllowed)
        }
        return .success(KeyPayload(days: days, deviceCode: device))
    }

    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")

    static func base32Decode(_ string: String) -> Data? {
        var bits = 0
        var value: UInt32 = 0
        var output = Data()
        for character in string {
            guard let index = alphabet.firstIndex(of: character) else { return nil }
            value = (value << 5) | UInt32(index)
            bits += 5
            if bits >= 8 {
                bits -= 8
                output.append(UInt8((value >> UInt32(bits)) & 0xFF))
            }
        }
        return output
    }
}

struct StoredLicense: Codable, Equatable {
    let key: String
    let days: Int
    let deviceCode: String?
    let activatedAt: Date

    var expiresAt: Date? {
        days == 0 ? nil : activatedAt.addingTimeInterval(Double(days) * 86_400)
    }
}

@MainActor
final class LicenseManager: ObservableObject {
    enum Status: Equatable {
        case none
        case active
        case expired
        case invalid
    }

    @Published private(set) var status: Status = .none
    @Published private(set) var license: StoredLicense?
    @Published var manualPrompt = false
    @Published var lastErrorKey: String?

    private let storageKey = "jelly.license.v1"
    private var timer: Timer?

    init() {
        load()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshStatus() }
        }
    }

    var isActive: Bool { status == .active }
    var needsGate: Bool { status != .active || manualPrompt }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let stored = try? JSONDecoder().decode(StoredLicense.self, from: data) else {
            license = nil
            status = .none
            return
        }
        license = stored
        refreshStatus()
    }

    private func refreshStatus() {
        guard let license else {
            status = .none
            return
        }
        switch JellyKeys.verify(license.key) {
        case .success(let payload):
            if payload.days != license.days, payload.deviceCode != license.deviceCode {
                if status != .invalid { status = .invalid }
                return
            }
            if let expiresAt = license.expiresAt, Date() >= expiresAt {
                if status != .expired { status = .expired }
            } else if status != .active {
                status = .active
            }
        case .failure:
            if status != .invalid { status = .invalid }
        }
    }

    /// Returns true when the key was accepted.
    func redeem(_ rawKey: String) -> Bool {
        switch JellyKeys.verify(rawKey) {
        case .failure(let error):
            lastErrorKey = errorKey(for: error)
            return false
        case .success(let payload):
            let normalized = rawKey.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let stored = StoredLicense(
                key: normalized,
                days: payload.days,
                deviceCode: payload.deviceCode,
                activatedAt: Date()
            )
            guard let data = try? JSONEncoder().encode(stored) else {
                lastErrorKey = "license_error_malformed"
                return false
            }
            UserDefaults.standard.set(data, forKey: storageKey)
            license = stored
            manualPrompt = false
            lastErrorKey = nil
            refreshStatus()
            return true
        }
    }

    func requestNewKey() {
        lastErrorKey = nil
        manualPrompt = true
    }

    func dismissPrompt() {
        manualPrompt = false
        lastErrorKey = nil
    }

    private func errorKey(for error: KeyVerificationError) -> String {
        switch error {
        case .malformed: return "license_error_malformed"
        case .badSignature: return "license_error_signature"
        case .wrongDevice: return "license_error_device"
        case .universalNotAllowed: return "license_error_universal"
        }
    }

    // MARK: - Presentation helpers

    var days: Int? { license?.days }

    func remainingText(at date: Date, loc: Localizer) -> String {
        guard let license else { return "—" }
        guard let expiresAt = license.expiresAt else { return "∞" }
        let remaining = max(0, Int(expiresAt.timeIntervalSince(date)))
        if remaining <= 0 { return loc.t("license_expired") }
        let days = remaining / 86_400
        let hours = (remaining % 86_400) / 3_600
        let minutes = (remaining % 3_600) / 60
        let seconds = remaining % 60
        if days > 0 {
            return String(format: loc.t("license_remaining_dhm"), days, hours, minutes, seconds)
        }
        return String(format: loc.t("license_remaining_hms"), hours, minutes, seconds)
    }
}
