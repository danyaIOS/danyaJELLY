//
//  ContentView.swift
//  Jelly
//

import SwiftUI

enum JellyTab: String, CaseIterable, Identifiable {
    case home
    case wallpapers

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .home: return "tab_home"
        case .wallpapers: return "tab_wallpapers"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .wallpapers: return "photo.on.rectangle.angled"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    @EnvironmentObject private var respring: RespringController
    @State private var tab: JellyTab = .home
    @State private var showSettings = false
    @State private var languageFlash = false
    @Namespace private var tabPill

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                ZStack {
                    if tab == .home {
                        HomeView(settingsOpen: showSettings, onOpenSettings: openSettings)
                            .transition(.opacity.combined(with: .scale(scale: 0.985)))
                    } else {
                        WallpapersView()
                            .transition(.opacity.combined(with: .scale(scale: 0.985)))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeInOut(duration: 0.24), value: tab)
                tabBar
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 4)
            }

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
        .onChange(of: loc.language) { _ in
            flashLanguageSwitch()
        }
        .alert(item: $store.alert) { alert in
            makeAlert(alert)
        }
        .sheet(item: $store.installGuide) { guide in
            InstallGuideSheet(guide: guide)
                .environmentObject(loc)
                .environmentObject(respring)
        }
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView(onClose: { showSettings = false })
                .environmentObject(loc)
                .environmentObject(engine)
                .environmentObject(store)
                .environmentObject(respring)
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

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(JellyTab.allCases) { item in
                Button {
                    withAnimation(.spring(response: 0.48, dampingFraction: 0.78, blendDuration: 0.2)) {
                        tab = item
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 19, weight: .semibold))
                            .scaleEffect(tab == item ? 1.08 : 1)
                        Text(loc.t(item.titleKey))
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundColor(tab == item ? .black : JellyPalette.brightGray)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        ZStack {
                            if tab == item {
                                Capsule()
                                    .fill(JellyPalette.buttonGradient)
                                    .overlay(
                                        Capsule().fill(
                                            LinearGradient(
                                                colors: [
                                                    Color.white.opacity(0.6),
                                                    Color.clear,
                                                    Color.white.opacity(0.15)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                    )
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                                    .shadow(color: Color.black.opacity(0.5), radius: 10, x: 0, y: 4)
                                    .matchedGeometryEffect(id: "jellyTabPill", in: tabPill)
                            }
                        }
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .jellyGlass(cornerRadius: 32)
        .animation(.spring(response: 0.46, dampingFraction: 0.78), value: tab)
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
        .environmentObject(SubscriptionManager())
        .environmentObject(RespringController())
}
