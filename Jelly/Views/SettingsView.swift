//
//  SettingsView.swift
//  Jelly
//

import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var loc: Localizer
    let onClose: () -> Void
    @State private var showLanguagePicker = false

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    header
                    section(icon: "slider.horizontal.3", titleKey: "settings_section_interface") {
                        ToolMenuCard(entries: [
                            ToolMenuEntry(
                                icon: "globe",
                                colors: [
                                    Color(red: 0.36, green: 0.55, blue: 0.98),
                                    Color(red: 0.25, green: 0.36, blue: 0.88)
                                ],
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
                    section(icon: "sparkles", titleKey: "settings_section_jelly") {
                        ToolMenuCard(entries: [
                            ToolMenuEntry(
                                icon: "paperplane.fill",
                                colors: [
                                    Color(red: 0.25, green: 0.68, blue: 0.98),
                                    Color(red: 0.14, green: 0.46, blue: 0.85)
                                ],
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
                                colors: [
                                    Color(red: 0.42, green: 0.42, blue: 0.46),
                                    Color(red: 0.26, green: 0.26, blue: 0.30)
                                ],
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
        .sheet(isPresented: $showLanguagePicker) {
            LanguagePickerSheet()
                .environmentObject(loc)
                .jellySheetSmallDetent(height: 230)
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

    private var aboutCard: some View {
        GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(loc.t("settings_version"))
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.75))
                    Spacer()
                    Text(appVersion)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                Divider().background(Color.white.opacity(0.12))
                Text(loc.t("settings_about_text"))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.lightGray)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_title"))
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.82))
                Text(loc.t("settings_credits_hotd0g"))
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_zip"))
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_app"))
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
