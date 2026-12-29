//
//  SettingsView.swift
//  Jelly
//

import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    let onClose: () -> Void
    @State private var showLanguagePicker = false
    @State private var siriStatusKey = ShortcutsAccess.currentKey
    @State private var requestingSiri = false

    private var showsSiriSection: Bool {
        engine.failureKey == "siri" || (engine.phase != .active && siriStatusKey != "shortcuts_authorized")
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        ZStack {
            JellyBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    header
                    section(icon: "slider.horizontal.3", titleKey: "settings_section_interface") {
                        ToolMenuCard(entries: [
                            ToolMenuEntry(
                                icon: "globe",
                                colors: JellyAccent.pair(.blue),
                                title: loc.t("settings_language_title"),
                                subtitle: loc.t("settings_language_note"),
                                value: loc.language.nativeName,
                                action: {
                                    JellyHaptics.soft()
                                    showLanguagePicker = true
                                }
                            )
                        ])
                    }
                    if showsSiriSection {
                        section(icon: "mic.fill", titleKey: "shortcuts_title") {
                            siriCard
                        }
                    }
                    section(icon: "sparkles", titleKey: "settings_section_jelly") {
                        ToolMenuCard(entries: [
                            ToolMenuEntry(
                                icon: "paperplane.fill",
                                colors: JellyAccent.pair(.teal),
                                title: loc.t("settings_telegram_title"),
                                subtitle: loc.t("settings_telegram_sub"),
                                action: {
                                    if let url = URL(string: "https://t.me/jellyios") {
                                        UIApplication.shared.open(url)
                                    }
                                }
                            ),
                            ToolMenuEntry(
                                icon: "chevron.left.forwardslash.chevron.right",
                                colors: JellyAccent.pair(.slate),
                                title: loc.t("settings_github_title"),
                                subtitle: loc.t("settings_github_sub"),
                                action: {
                                    if let url = URL(string: "https://github.com/danyaIOS/danyaJELLY") {
                                        UIApplication.shared.open(url)
                                    }
                                }
                            )
                        ])
                    }
                    section(icon: "info.circle.fill", titleKey: "settings_section_about") {
                        aboutCard
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            siriStatusKey = ShortcutsAccess.currentKey
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            siriStatusKey = ShortcutsAccess.currentKey
        }
        .sheet(isPresented: $showLanguagePicker) {
            LanguagePickerSheet()
                .environmentObject(loc)
                .jellySheetSmallDetent(height: 230)
        }
    }

    private var siriCard: some View {
        ToolMenuCard(entries: [
            ToolMenuEntry(
                icon: siriStatusKey == "shortcuts_not_determined" ? "mic.fill" : "gearshape.fill",
                colors: JellyAccent.pair(.indigo),
                title: loc.t(siriStatusKey == "shortcuts_not_determined" ? "shortcuts_request" : "shortcuts_open_settings"),
                subtitle: loc.t("shortcuts_note"),
                value: loc.t(siriStatusKey),
                action: {
                    JellyHaptics.soft()
                    if siriStatusKey == "shortcuts_not_determined" {
                        requestSiri()
                    } else {
                        ShortcutsAccess.openSettings()
                    }
                }
            )
        ])
    }

    private func requestSiri() {
        guard !requestingSiri else { return }
        requestingSiri = true
        ShortcutsAccess.request { status in
            requestingSiri = false
            siriStatusKey = status
            if status == "shortcuts_authorized" {
                engine.activate()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                JellyHaptics.soft()
                onClose()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(JellyPalette.darkGray.opacity(0.85), in: Circle())
                    .overlay(Circle().strokeBorder(JellyPalette.gray.opacity(0.5), lineWidth: 1))
            }
            .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
            .accessibilityLabel(loc.t("common_back"))
            VStack(alignment: .leading, spacing: 2) {
                Text(loc.t("settings_title"))
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(loc.t("app_tagline"))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
            }
            Spacer(minLength: 0)
        }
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

    private var aboutCard: some View {
        GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(loc.t("settings_version"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))
                    Spacer()
                    Text(appVersion)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                }
                Divider().background(Color.white.opacity(0.12))
                Text(loc.t("settings_about_text"))
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(JellyPalette.lightGray)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_title"))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.82))
                Text(loc.t("settings_credits_hotd0g"))
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_zip"))
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_app"))
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
