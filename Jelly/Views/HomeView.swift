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
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .onAppear {
            entered = true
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
        .fullScreenCover(isPresented: $showWallpapers) {
            WallpapersView(onClose: { showWallpapers = false })
                .environmentObject(loc)
                .environmentObject(engine)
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
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.78))
            }
            Spacer(minLength: 0)
            Button {
                JellyHaptics.tap()
                withAnimation(.easeInOut(duration: 0.6)) {
                    gearRotation += 360
                }
                onOpenSettings()
            } label: {
                ZStack {
                    Circle()
                        .fill(JellyPalette.buttonGradient)
                        .frame(width: 58, height: 58)
                        .shadow(color: Color.black.opacity(0.5), radius: 14, x: 0, y: 8)
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.black)
                        .rotationEffect(.degrees(gearRotation))
                }
            }
            .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
            .accessibilityLabel(loc.t("tab_settings"))
        }
        .padding(.top, 4)
    }

    // MARK: - Sections

    private var exploitSection: some View {
        section(icon: "checkmark.shield.fill", titleKey: "home_exploit_section") {
            ToolRowCard(
                icon: "play.fill",
                colors: [Color(red: 0.30, green: 0.56, blue: 0.98), Color(red: 0.16, green: 0.36, blue: 0.88)],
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
        section(icon: "lock.fill", titleKey: "home_passcode_section") {
            ToolRowCard(
                icon: "circle.grid.3x3.fill",
                colors: [Color(red: 0.48, green: 0.45, blue: 0.98), Color(red: 0.33, green: 0.26, blue: 0.85)],
                title: loc.t("home_passcode_title"),
                subtitle: loc.t("home_passcode_sub")
            ) {
                presentComingSoon(titleKey: "home_passcode_title", icon: "circle.grid.3x3.fill", colors: [
                    Color(red: 0.48, green: 0.45, blue: 0.98), Color(red: 0.33, green: 0.26, blue: 0.85)
                ])
            }
        }
    }

    private var wallpapersSection: some View {
        section(icon: "photo.stack.fill", titleKey: "home_wallpapers_section") {
            ToolRowCard(
                icon: "photo.on.rectangle.angled",
                colors: [Color(red: 0.86, green: 0.37, blue: 0.93), Color(red: 0.62, green: 0.30, blue: 0.92)],
                title: loc.t("home_wallpapers_title"),
                subtitle: loc.t("home_wallpapers_sub")
            ) {
                showWallpapers = true
            }
        }
    }

    private var resolutionSection: some View {
        section(icon: "rectangle.dashed", titleKey: "home_resolution_section") {
            ToolRowCard(
                icon: "arrow.up.left.and.arrow.down.right",
                colors: [Color(red: 0.28, green: 0.80, blue: 0.78), Color(red: 0.13, green: 0.58, blue: 0.68)],
                title: loc.t("home_resolution_title"),
                subtitle: loc.t("home_resolution_sub")
            ) {
                presentComingSoon(titleKey: "home_resolution_title", icon: "arrow.up.left.and.arrow.down.right", colors: [
                    Color(red: 0.28, green: 0.80, blue: 0.78), Color(red: 0.13, green: 0.58, blue: 0.68)
                ])
            }
        }
    }

    private var walletSection: some View {
        section(icon: "creditcard.fill", titleKey: "home_wallet_section") {
            ToolRowCard(
                icon: "wallet.pass.fill",
                colors: [Color(red: 0.35, green: 0.62, blue: 0.97), Color(red: 0.24, green: 0.42, blue: 0.88)],
                title: loc.t("home_wallet_title"),
                subtitle: loc.t("home_wallet_sub")
            ) {
                presentComingSoon(titleKey: "home_wallet_title", icon: "wallet.pass.fill", colors: [
                    Color(red: 0.35, green: 0.62, blue: 0.97), Color(red: 0.24, green: 0.42, blue: 0.88)
                ])
            }
        }
    }

    private func section<Content: View>(
        icon: String,
        titleKey: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                Text(loc.t(titleKey))
                    .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                    .kerning(0.4)
            }
            .foregroundColor(.white.opacity(0.52))
            .padding(.leading, 6)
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

// MARK: - Tool row card

private struct ToolRowCard: View {
    let icon: String
    let colors: [Color]
    let title: String
    let subtitle: String
    var statusColor: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: colors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 46, height: 46)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.28), Color.clear],
                                        startPoint: .topLeading,
                                        endPoint: .center
                                    )
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.26), lineWidth: 1)
                        )
                        .shadow(color: (colors.first ?? .clear).opacity(0.45), radius: 9, x: 0, y: 5)
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: Color.black.opacity(0.25), radius: 2, x: 0, y: 1)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(subtitle)
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.62))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 7) {
                    if let statusColor {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 9, height: 9)
                            .shadow(color: statusColor.opacity(0.9), radius: 5)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .jellyGlass(cornerRadius: 24, tint: (colors.first ?? JellyPalette.darkGray).opacity(0.09))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.975))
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
