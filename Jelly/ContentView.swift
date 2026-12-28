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
}

struct ContentView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    @State private var tab: JellyTab = .home

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                Group {
                    switch tab {
                    case .home:
                        HomeView(tab: $tab)
                    case .wallpapers:
                        WallpapersView()
                    case .settings:
                        SettingsView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                tabBar
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 4)
            }
        }
        .preferredColorScheme(.dark)
        .alert(item: $store.alert) { alert in
            makeAlert(alert)
        }
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(JellyTab.allCases) { item in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                        tab = item
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 19, weight: .semibold))
                        Text(loc.t(item.titleKey))
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundColor(tab == item ? .white : .white.opacity(0.62))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        Group {
                            if tab == item {
                                Capsule().fill(JellyPalette.buttonGradient)
                                    .shadow(color: JellyPalette.pink.opacity(0.45), radius: 10, x: 0, y: 4)
                            }
                        }
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .jellyGlass(cornerRadius: 32)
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
