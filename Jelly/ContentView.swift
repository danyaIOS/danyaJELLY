//
//  ContentView.swift
//  Jelly
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false
    @State private var languageFlash = false

    var body: some View {
        ZStack {
            JellyBackground()
            HomeView(settingsOpen: showSettings, onOpenSettings: openSettings)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if languageFlash {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.25), value: loc.language)
        .onAppear {
            engine.startOnLaunch()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                engine.handleForeground()
            }
        }
        .onChange(of: loc.language) { _ in
            flashLanguageSwitch()
        }
        .alert(item: $store.alert) { alert in
            makeAlert(alert)
        }
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView(onClose: { showSettings = false })
                .environmentObject(loc)
                .environmentObject(engine)
                .environmentObject(store)
        }
    }

    private func openSettings() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            showSettings = true
        }
    }

    private func flashLanguageSwitch() {
        withAnimation(.easeIn(duration: 0.12)) {
            languageFlash = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) {
            withAnimation(.easeOut(duration: 0.28)) {
                languageFlash = false
            }
        }
    }

    private func makeAlert(_ alert: StoreAlert) -> Alert {
        let title = Text(loc.t(alert.titleKey))
        var messageText: String?
        if let detail = alert.detail, !detail.isEmpty {
            messageText = detail
        } else if let key = alert.messageKey {
            messageText = loc.t(key)
        }
        return Alert(
            title: title,
            message: messageText.map { Text($0) },
            dismissButton: .default(Text(loc.t("common_ok")))
        )
    }
}

#Preview {
    ContentView()
        .environmentObject(Localizer.shared)
        .environmentObject(Hotd0gEngine())
        .environmentObject(TendiesStore())
}
