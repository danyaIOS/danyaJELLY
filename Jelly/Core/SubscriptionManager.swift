//
//  SubscriptionManager.swift
//  Jelly
//
//  Mandatory subscription step on first launch: the user is asked to follow
//  the Telegram channel @jellyios, confirms it once and is not asked again.
//

import Foundation
import SwiftUI
import UIKit

@MainActor
final class SubscriptionManager: ObservableObject {
    private let storageKey = "jelly.subscribed.v1"

    @Published private(set) var isSubscribed: Bool
    @Published var openedTelegram = false

    init() {
        isSubscribed = UserDefaults.standard.bool(forKey: storageKey)
    }

    var needsGate: Bool { !isSubscribed }

    func openChannel() {
        openedTelegram = true
        if let url = URL(string: "https://t.me/jellyios") {
            UIApplication.shared.open(url)
        }
    }

    func confirmSubscription() {
        guard openedTelegram || isSubscribed else { return }
        isSubscribed = true
        UserDefaults.standard.set(true, forKey: storageKey)
    }
}
