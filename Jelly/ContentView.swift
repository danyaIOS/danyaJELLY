//
//  ContentView.swift
//  Jelly
//

import SwiftUI

enum JellyTab: String, CaseIterable, Identifiable {
    case home
    case wallpapers
    case settings

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .home: return "tab_home"
        case .wallpapers: return "tab_wallpapers"
        case .settings: return "tab_settings"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .wallpapers: return "photo.on.rectangle.angled"
        case .settings: return "gearshape.fill"
        }
    }

    static let bottomTabs: [JellyTab] = [.home, .wallpapers]
}

struct ContentView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    @State private var tab: JellyTab = .home
    @State private var languageFlash = false
    @Namespace private var tabPill

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                TabView(selection: $tab) {
                    HomeView(tab: $tab)
                        .tag(JellyTab.home)
                    WallpapersView()
                        .tag(JellyTab.wallpapers)
                    SettingsView(tab: $tab)
                        .tag(JellyTab.settings)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                .jellySheetDetents()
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
            ForEach(JellyTab.bottomTabs) { item in
                Button {
                    withAnimation(.spring(response: 0.48, dampingFraction: 0.76, blendDuration: 0.2)) {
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
                    .foregroundColor(tab == item ? .white : .white.opacity(0.62))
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
                                                    Color.white.opacity(0.42),
                                                    Color.clear,
                                                    Color.white.opacity(0.14)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                    )
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
                                    .shadow(color: JellyPalette.sky.opacity(0.5), radius: 12, x: 0, y: 4)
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
        .environmentObject(LicenseManager())
}
