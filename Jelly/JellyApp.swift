//
//  JellyApp.swift
//  Jelly
//

import SwiftUI

@main
struct JellyApp: App {
    @StateObject private var localizer = Localizer.shared
    @StateObject private var engine = Hotd0gEngine()
    @StateObject private var store = TendiesStore()
    @StateObject private var subscription = SubscriptionManager()
    @StateObject private var respring = RespringController()

    var body: some Scene {
        WindowGroup {
            ZStack {
                if subscription.needsGate {
                    SubscriptionGateView()
                        .transition(.opacity.combined(with: .scale(scale: 1.02)))
                } else {
                    ContentView()
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.35), value: subscription.needsGate)
            .overlay {
                if respring.isRespiring {
                    RespringOverlay(text: localizer.t("respring_in_progress"))
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: respring.isRespiring)
            .environmentObject(localizer)
            .environmentObject(engine)
            .environmentObject(store)
            .environmentObject(subscription)
            .environmentObject(respring)
            .onOpenURL { url in
                guard url.isFileURL else { return }
                store.importPacks(from: [url])
            }
        }
    }
}
