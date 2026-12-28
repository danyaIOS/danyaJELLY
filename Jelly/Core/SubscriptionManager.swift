//
//  SubscriptionManager.swift
//  Jelly
//
//  Mandatory subscription step on first launch: the user is sent to the
//  Telegram channel @jellyios; three seconds after the link is opened the app
//  unlocks automatically and is not asked again.
//

import Foundation
import SwiftUI
import UIKit

@MainActor
final class SubscriptionManager: ObservableObject {
    private let storageKey = "jelly.subscribed.v1"

    @Published private(set) var isSubscribed: Bool
    @Published var openedTelegram = false

    private var confirmDeadline: Date?
    private var timer: Timer?

    init() {
        isSubscribed = UserDefaults.standard.bool(forKey: storageKey)
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.confirmIfDue() }
        }
    }

    var needsGate: Bool { !isSubscribed }

    func openChannel() {
        openedTelegram = true
        confirmDeadline = Date().addingTimeInterval(3.0)
        if let url = URL(string: "https://t.me/jellyios") {
            UIApplication.shared.open(url)
        }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.confirmIfDue() }
        }
    }

    private func confirmIfDue() {
        guard !isSubscribed else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard let deadline = confirmDeadline, Date() >= deadline else { return }
        timer?.invalidate()
        timer = nil
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            UserDefaults.standard.set(true, forKey: storageKey)
            isSubscribed = true
        }
    }
}
