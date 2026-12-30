//
//  HomeView.swift
//  Jelly
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct HomeView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    let settingsOpen: Bool
    let onOpenSettings: () -> Void

    @State private var gearRotation: Double = 0
    @State private var entered = false
    @State private var showEngine = false
    @State private var showWallpapers = false
    @State private var showPasscode = false
    @State private var showWallet = false
    @State private var showTrash = false
    @State private var trashCount = 0
    @State private var comingSoon: ComingSoonItem?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                header
                    .modifier(StaggeredEntrance(index: 0, active: entered))
                DevicePlaqueView(device: DeviceCatalog.current)
                    .modifier(StaggeredEntrance(index: 1, active: entered))
                exploitSection
                    .modifier(StaggeredEntrance(index: 2, active: entered))
                passcodeSection
                    .modifier(StaggeredEntrance(index: 3, active: entered))
                wallpapersSection
                    .modifier(StaggeredEntrance(index: 4, active: entered))
                resolutionSection
                    .modifier(StaggeredEntrance(index: 5, active: entered))
                walletSection
                    .modifier(StaggeredEntrance(index: 6, active: entered))
                trashSection
                    .modifier(StaggeredEntrance(index: 7, active: entered))
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .onAppear {
            entered = true
            refreshTrashCount()
        }
        .onChange(of: engine.phase) { phase in
            switch phase {
            case .active:
                JellyHaptics.success()
            case .failed:
                JellyHaptics.error()
                withAnimation(.easeInOut(duration: 0.2)) {
                    showEngine = true
                }
            default:
                break
            }
        }
        .onChange(of: settingsOpen) { open in
            if !open {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) {
                    gearRotation = 0
                }
            }
        }
        .fullScreenCover(isPresented: $showEngine) {
            EngineView(onClose: { showEngine = false })
                .environmentObject(loc)
                .environmentObject(engine)
        }
        .fullScreenCover(isPresented: $showWallpapers, onDismiss: { refreshTrashCount() }) {
            WallpapersHubView(onClose: { showWallpapers = false })
                .environmentObject(loc)
                .environmentObject(engine)
                .environmentObject(store)
        }
        .fullScreenCover(isPresented: $showPasscode, onDismiss: { refreshTrashCount() }) {
            PasscodeHubView(onClose: { showPasscode = false })
                .environmentObject(loc)
                .environmentObject(engine)
        }
        .fullScreenCover(isPresented: $showWallet, onDismiss: { refreshTrashCount() }) {
            WalletHubView(onClose: { showWallet = false })
                .environmentObject(loc)
                .environmentObject(engine)
        }
        .fullScreenCover(isPresented: $showTrash, onDismiss: { refreshTrashCount() }) {
            RecentlyDeletedView(onClose: { showTrash = false })
                .environmentObject(loc)
                .environmentObject(store)
        }
        .sheet(item: $comingSoon) { item in
            ComingSoonSheet(item: item)
                .environmentObject(loc)
                .jellySheetSmallDetent(height: 330)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                GradientTitle(text: "Jelly")
                Text(loc.t("app_tagline"))
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
            }
            Spacer(minLength: 0)
            Button {
                JellyHaptics.tap()
                withAnimation(.easeInOut(duration: 0.6)) {
                    gearRotation += 360
                }
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(JellyPalette.lightGray)
                    .rotationEffect(.degrees(gearRotation))
                    .shadow(color: Color.black.opacity(0.45), radius: 6, x: 0, y: 3)
                    .frame(width: 46, height: 46)
                    .jellyGlassCircle(tint: Color.white.opacity(0.05), interactive: true)
                    .contentShape(Rectangle())
            }
            .buttonStyle(JellyPressableStyle(scale: 0.88, hapticOnPress: false))
            .accessibilityLabel(loc.t("tab_settings"))
        }
        .padding(.top, 4)
    }

    // MARK: - Sections

    private var exploitSection: some View {
        section(icon: "bolt.fill", titleKey: "home_exploit_section") {
            ToolRowCard(
                icon: "bolt.fill",
                colors: JellyAccent.pair(.red),
                title: loc.t("home_exploit_title"),
                subtitle: loc.t(exploitSubtitleKey),
                statusColor: engineColor
            ) {
                exploitTapped()
            }
            .accessibilityValue(loc.t(engine.statusKey))
        }
    }

    private var passcodeSection: some View {
        section(icon: "circle.grid.3x3.fill", titleKey: "home_passcode_section") {
            ToolRowCard(
                icon: "circle.grid.3x3.fill",
                colors: JellyAccent.pair(.indigo),
                title: loc.t("home_passcode_title"),
                subtitle: loc.t("home_passcode_sub")
            ) {
                showPasscode = true
            }
        }
    }

    private var wallpapersSection: some View {
        section(icon: "photo.stack.fill", titleKey: "home_wallpapers_section") {
            ToolRowCard(
                icon: "photo.stack.fill",
                colors: JellyAccent.pair(.blue),
                title: loc.t("home_wallpapers_title"),
                subtitle: loc.t("home_wallpapers_sub")
            ) {
                showWallpapers = true
            }
        }
    }

    private var resolutionSection: some View {
        section(icon: "arrow.up.left.and.arrow.down.right", titleKey: "home_resolution_section") {
            ToolRowCard(
                icon: "arrow.up.left.and.arrow.down.right",
                colors: JellyAccent.pair(.teal),
                title: loc.t("home_resolution_title"),
                subtitle: loc.t("home_resolution_sub")
            ) {
                presentComingSoon(titleKey: "home_resolution_title", icon: "arrow.up.left.and.arrow.down.right", colors: JellyAccent.pair(.teal))
            }
        }
    }

    private var walletSection: some View {
        section(icon: "creditcard.fill", titleKey: "home_wallet_section") {
            ToolRowCard(
                icon: "creditcard.fill",
                colors: JellyAccent.pair(.amber),
                title: loc.t("home_wallet_title"),
                subtitle: loc.t("home_wallet_sub")
            ) {
                showWallet = true
            }
        }
    }

    private var trashSection: some View {
        section(icon: "clock.arrow.circlepath", titleKey: "trash_home_section") {
            ToolRowCard(
                icon: "trash.fill",
                colors: JellyAccent.pair(.slate),
                title: loc.t("trash_title"),
                subtitle: loc.t("trash_home_sub"),
                trailingText: trashCount > 0 ? "\(trashCount)" : nil
            ) {
                showTrash = true
            }
        }
    }

    private func refreshTrashCount() {
        trashCount = RecentlyDeletedManager.count()
    }

    private func section<Content: View>(
        icon: String,
        titleKey: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(loc.t(titleKey).uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .kerning(1.2)
            }
            .foregroundColor(.white.opacity(0.42))
            .padding(.leading, 4)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Exploit state

    private var engineColor: Color {
        switch engine.phase {
        case .active: return JellyPalette.ok
        case .working: return JellyPalette.lightGray
        case .failed: return JellyPalette.error
        case .idle: return JellyPalette.gray
        }
    }

    private var exploitSubtitleKey: String {
        switch engine.phase {
        case .idle: return "home_exploit_sub_idle"
        case .working: return "home_exploit_sub_working"
        case .active: return "home_exploit_sub_active"
        case .failed: return "home_exploit_sub_failed"
        }
    }

    private func exploitTapped() {
        switch engine.phase {
        case .idle:
            engine.activate()
        case .working, .active, .failed:
            showEngine = true
        }
    }

    private func presentComingSoon(titleKey: String, icon: String, colors: [Color]) {
        comingSoon = ComingSoonItem(title: loc.t(titleKey), icon: icon, colors: colors)
    }
}

// MARK: - Entrance animation

private struct StaggeredEntrance: ViewModifier {
    let index: Int
    let active: Bool

    func body(content: Content) -> some View {
        content
            .opacity(active ? 1 : 0)
            .offset(y: active ? 0 : 18)
            .animation(
                UIAccessibility.isReduceMotionEnabled
                    ? nil
                    : .spring(response: 0.55, dampingFraction: 0.86).delay(0.05 + Double(index) * 0.06),
                value: active
            )
    }
}
