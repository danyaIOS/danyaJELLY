//
//  SettingsView.swift
//  Jelly
//

import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @State private var logCopied = false
    @State private var siriStatusKey: String = ShortcutsAccess.currentKey

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                header
                languageCard
                diagnosticsCard
                shortcutsCard
                aboutCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(loc.t("settings_title"))
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundColor(.white)
            Text(loc.t("app_tagline"))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.72))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Language

    private var languageCard: some View {
        GlassCard(tint: JellyPalette.violet.opacity(0.18)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(JellyPalette.violet)
                    Text(loc.t("settings_language_title"))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                HStack(spacing: 8) {
                    ForEach(AppLanguage.allCases) { language in
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                loc.language = language
                            }
                        } label: {
                            Text(language.nativeName)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(loc.language == language ? .white : .white.opacity(0.75))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(
                                    Group {
                                        if loc.language == language {
                                            Capsule().fill(JellyPalette.buttonGradient)
                                        } else {
                                            Capsule().fill(Color.white.opacity(0.08))
                                        }
                                    }
                                )
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text(loc.t("settings_language_note"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.68))
            }
        }
    }

    // MARK: - Diagnostics

    private var engineColor: Color {
        switch engine.phase {
        case .active: return Color(red: 0.30, green: 0.95, blue: 0.62)
        case .working: return Color(red: 1.00, green: 0.86, blue: 0.35)
        case .failed: return Color(red: 1.00, green: 0.45, blue: 0.58)
        case .idle: return Color.white.opacity(0.8)
        }
    }

    private var diagnosticsCard: some View {
        GlassCard(tint: JellyPalette.cyan.opacity(0.12)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(JellyPalette.cyan)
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
                    if let build = engine.identity["build"], !build.isEmpty {
                        diagRow(loc.t("settings_engine_build"), build)
                    }
                    if let identityOS = engine.identity["os"], !identityOS.isEmpty {
                        diagRow(loc.t("settings_engine_identity"), "\(identityOS) · uid \(engine.identity["uid"] ?? "-")")
                    }
                    diagRow(
                        loc.t("engine_library_access"),
                        loc.t(engine.libraryOK ? "engine_granted" : "engine_denied")
                    )
                    diagRow(
                        loc.t("engine_containers_access"),
                        loc.t(engine.containersOK ? "engine_granted" : "engine_denied")
                    )
                    diagRow(
                        loc.t("engine_carrier_access"),
                        engine.carrierOK
                            ? (engine.carrierLabel ?? loc.t("engine_granted"))
                            : loc.t("engine_carrier_none")
                    )
                }

                if let summary = engine.identity["summary"], !summary.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(loc.t("engine_signing"))
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                        Text(summary)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.6))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Button {
                    engine.activate()
                } label: {
                    HStack(spacing: 8) {
                        if engine.isWorking {
                            ProgressView().tint(.white)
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
                        .foregroundColor(.white.opacity(0.6))
                    if engine.log.isEmpty {
                        Text(loc.t("settings_logs_empty"))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.45))
                    } else {
                        ForEach(Array(engine.log.suffix(6).enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundColor(.white.opacity(0.55))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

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

    private var shortcutsCard: some View {
        GlassCard(tint: JellyPalette.pink.opacity(0.12)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(JellyPalette.pink)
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
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func diagRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.62))
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
    }

    // MARK: - About

    private var aboutCard: some View {
        GlassCard(tint: JellyPalette.pink.opacity(0.12)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(JellyPalette.pink)
                    Text(loc.t("settings_about_section"))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                Text(loc.t("settings_about_text"))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text(loc.t("settings_version"))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.62))
                    Spacer()
                    Text(appVersion)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                Divider().background(Color.white.opacity(0.15))
                Text(loc.t("settings_credits_title"))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
                Text(loc.t("settings_credits_hotd0g"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_zip"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("settings_credits_app"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.68))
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
                    .background(Color.white.opacity(0.12), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
                }
            }
        }
    }
}
