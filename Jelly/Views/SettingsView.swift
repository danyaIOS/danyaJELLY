//
//  SettingsView.swift
//  Jelly
//

import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    @EnvironmentObject private var respring: RespringController
    let onClose: () -> Void
    @State private var logCopied = false
    @State private var showLanguagePicker = false
    @State private var guideSheet: InstallGuide?
    @State private var siriStatusKey: String = ShortcutsAccess.currentKey

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    header
                    languageCard
                    guideCard
                    telegramCard
                    diagnosticsCard
                    shortcutsCard
                    aboutCard
                    footer
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .sheet(item: $guideSheet) { guide in
            InstallGuideSheet(guide: guide)
                .environmentObject(loc)
                .environmentObject(respring)
        }
        .preferredColorScheme(.dark)
    }

    private var footer: some View {
        Text(loc.f("settings_footer_version", appVersion))
            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            .foregroundColor(JellyPalette.gray)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                onClose()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(JellyPalette.darkGray.opacity(0.85), in: Circle())
                    .overlay(Circle().strokeBorder(JellyPalette.gray.opacity(0.5), lineWidth: 1))
            }
            .buttonStyle(.plain)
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

    // MARK: - Language

    private var languageCard: some View {
        GlassCard(tint: JellyPalette.darkGray.opacity(0.5)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(JellyPalette.lightGray)
                    Text(loc.t("settings_language_title"))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                HStack(spacing: 10) {
                    Text(loc.language.nativeName)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Button {
                        showLanguagePicker = true
                    } label: {
                        HStack(spacing: 6) {
                            Text(loc.t("settings_language_choose"))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.black)
                        .padding(.vertical, 9)
                        .padding(.horizontal, 14)
                        .background(JellyPalette.buttonGradient, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(JellyPalette.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(JellyPalette.gray.opacity(0.3), lineWidth: 1))
                Text(loc.t("settings_language_note"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
            }
        }
        .sheet(isPresented: $showLanguagePicker) {
            LanguagePickerSheet()
                .environmentObject(loc)
                .jellySheetSmallDetent(height: 230)
        }
    }

    // MARK: - Wallpaper guide

    private var guideCard: some View {
        Button {
            guideSheet = store.makeGuide(loc: loc)
        } label: {
            GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 16) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(JellyPalette.buttonGradient)
                            .frame(width: 44, height: 44)
                        Image(systemName: "book.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.black)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(loc.t("settings_guide_title"))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text(loc.t("settings_guide_subtitle"))
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(JellyPalette.brightGray)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(JellyPalette.brightGray)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Telegram

    private var telegramCard: some View {
        Button {
            if let url = URL(string: "https://t.me/jellyios") {
                UIApplication.shared.open(url)
            }
        } label: {
            GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 16) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(JellyPalette.buttonGradient)
                            .frame(width: 44, height: 44)
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.black)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(loc.t("subscribe_settings_title"))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text(loc.t("subscribe_settings_subtitle"))
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(JellyPalette.brightGray)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(JellyPalette.brightGray)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Diagnostics

    private var engineColor: Color {
        switch engine.phase {
        case .active: return JellyPalette.ok
        case .working: return JellyPalette.lightGray
        case .failed: return JellyPalette.error
        case .idle: return JellyPalette.gray
        }
    }

    private var diagnosticsCard: some View {
        GlassCard(tint: JellyPalette.darkGray.opacity(0.5)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(JellyPalette.lightGray)
                    Text(loc.t("settings_diagnostics"))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    StatusPill(text: loc.t(engine.statusKey), color: engineColor)
                }

                VStack(spacing: 8) {
                    diagRow(loc.t("settings_engine_state"), loc.t(engine.statusKey))
                    diagRow(loc.t("settings_engine_device"), engine.deviceModel)
                    diagRow(loc.t("settings_engine_ios"), engine.osVersionText)
                    diagRow(
                        loc.t("engine_library_access"),
                        loc.t(engine.libraryOK ? "engine_granted" : "engine_denied"),
                        color: engine.libraryOK ? JellyPalette.ok : JellyPalette.error
                    )
                    diagRow(
                        loc.t("engine_containers_access"),
                        loc.t(engine.containersOK ? "engine_granted" : "engine_denied"),
                        color: engine.containersOK ? JellyPalette.ok : JellyPalette.error
                    )
                    diagRow(
                        loc.t("engine_carrier_access"),
                        engine.carrierChosen
                            ? (engine.carrierLabel ?? loc.t("engine_granted"))
                            : loc.t("engine_carrier_none"),
                        color: engine.carrierChosen ? JellyPalette.ok : JellyPalette.brightGray
                    )
                }

                if let failure = loc.engineFailure(key: engine.failureKey, detail: engine.lastErrorDetail) {
                    Text(failure)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(JellyPalette.error)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let summary = engine.identity["summary"], !summary.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(loc.t("engine_signing"))
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(JellyPalette.brightGray)
                        Text(summary)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(JellyPalette.gray)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Button {
                    engine.activate()
                } label: {
                    HStack(spacing: 8) {
                        if engine.isWorking {
                            ProgressView().tint(.black)
                            Text(loc.t("engine_status_working"))
                        } else {
                            Image(systemName: "bolt.fill")
                            Text(loc.t(engine.isActive ? "engine_retry" : "engine_activate"))
                        }
                    }
                }
                .buttonStyle(JellyPrimaryButtonStyle())
                .disabled(engine.isWorking)

                VStack(alignment: .leading, spacing: 4) {
                    Text(loc.t("settings_engine_logs"))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(JellyPalette.brightGray)
                    if engine.log.isEmpty {
                        Text(loc.t("settings_logs_empty"))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(JellyPalette.gray)
                    } else {
                        ForEach(Array(engine.log.suffix(6).enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundColor(JellyPalette.gray)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                Button {
                    UIPasteboard.general.string = diagnosticText()
                    logCopied = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: logCopied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                        Text(loc.t(logCopied ? "settings_log_copied" : "settings_copy_log"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellySecondaryButtonStyle())
            }
        }
    }

    private func diagnosticText() -> String {
        var lines: [String] = []
        lines.append("Jelly \(appVersion)")
        lines.append("device: \(engine.deviceModel), iOS \(engine.osVersionText)")
        lines.append("engine: \(engine.statusKey)")
        if let summary = engine.identity["summary"], !summary.isEmpty {
            lines.append("signing: \(summary)")
        }
        if let detail = engine.lastErrorDetail, !detail.isEmpty {
            lines.append("error: \(detail)")
        }
        lines.append("log:")
        lines.append(contentsOf: engine.log)
        return lines.joined(separator: "\n")
    }

    // MARK: - Shortcuts

    private var shortcutsCard: some View {
        GlassCard(tint: JellyPalette.darkGray.opacity(0.5)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(JellyPalette.lightGray)
                    Text(loc.t("shortcuts_title"))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                diagRow(loc.t("shortcuts_status"), loc.t(siriStatusKey))
                Button {
                    ShortcutsAccess.request { key in
                        siriStatusKey = key
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "mic.fill")
                        Text(loc.t("shortcuts_request"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellySecondaryButtonStyle())
                Button {
                    ShortcutsAccess.openSettings()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "gearshape.2.fill")
                        Text(loc.t("shortcuts_open_settings"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellySecondaryButtonStyle())
                Text(loc.t("shortcuts_note"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func diagRow(_ label: String, _ value: String, color: Color = .white) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(JellyPalette.brightGray)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(color)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
    }

    // MARK: - About

    private var aboutCard: some View {
        GlassCard(tint: JellyPalette.darkGray.opacity(0.5)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(JellyPalette.lightGray)
                    Text(loc.t("settings_about_section"))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                Text(loc.t("settings_about_text"))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.lightGray)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text(loc.t("settings_version"))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(JellyPalette.brightGray)
                    Spacer()
                    Text(appVersion)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                Divider().background(JellyPalette.gray.opacity(0.4))
                Text(loc.t("settings_credits_title"))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
                Text(loc.t("settings_credits_hotd0g"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_zip"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_app"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
                Link(destination: URL(string: "https://github.com/danyaIOS/danyaJELLY")!) {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                        Text(loc.t("settings_source_link"))
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                    .background(JellyPalette.darkGray.opacity(0.85), in: Capsule())
                    .overlay(Capsule().strokeBorder(JellyPalette.gray.opacity(0.5), lineWidth: 1))
                }
            }
        }
    }
}
