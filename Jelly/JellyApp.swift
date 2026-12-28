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
    @StateObject private var license = LicenseManager()

    var body: some Scene {
        WindowGroup {
            ZStack {
                if license.needsGate {
                    LicenseGateView()
                        .transition(.opacity.combined(with: .scale(scale: 1.02)))
                } else {
                    ContentView()
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.35), value: license.needsGate)
            .environmentObject(localizer)
            .environmentObject(engine)
            .environmentObject(store)
            .environmentObject(license)
            .onOpenURL { url in
                guard url.isFileURL else { return }
                store.importPacks(from: [url])
            }
        }
    }
}
