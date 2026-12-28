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

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(localizer)
                .environmentObject(engine)
                .environmentObject(store)
                .onOpenURL { url in
                    guard url.isFileURL else { return }
                    store.importPacks(from: [url])
                }
        }
    }
}
