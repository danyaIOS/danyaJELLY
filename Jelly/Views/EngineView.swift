//
//  EngineView.swift
//  Jelly
//
//  Full-screen engine screen opened from the Home "Run exploit" card:
//  engine status, diagnostics, signing help, activation and log.
//

import SwiftUI
import UIKit

struct EngineView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    let onClose: () -> Void
    @State private var copiedAppID = false
    @State private var showSigningHelp = false
    @State private var autoShowedSigningHelp = false
    @State private var showCarrierPicker = false
    @State private var siriStatusKey = ShortcutsAccess.currentKey
    @State private var requestingSiri = false

    var body: some View {
        ZStack {
            JellyBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    header
                    engineCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            siriStatusKey = ShortcutsAccess.currentKey
            if engine.failureKey == "signing", !autoShowedSigningHelp {
                autoShowedSigningHelp = true
                showSigningHelp = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            siriStatusKey = ShortcutsAccess.currentKey
        }
        .sheet(isPresented: $showSigningHelp) {
            SigningHelpSheet(
                signingAppID: signingAppID,
                bundleID: Bundle.main.bundleIdentifier ?? "?"
            )
            .environmentObject(loc)
        }
        .sheet(isPresented: $showCarrierPicker) {
            FolderPicker(
                onPick: { url in
                    showCarrierPicker = false
                    engine.setCarrierFolder(url)
                },
                onCancel: { showCarrierPicker = false }
            )
            .ignoresSafeArea()
        }
    }

    // MARK: - Header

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
                Text(loc.t("engine_card_title"))
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                Text(loc.t("device_engine_range"))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(JellyPalette.brightGray)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Engine card

    private var engineColor: Color {
        switch engine.phase {
        case .active: return JellyPalette.ok
        case .working: return JellyPalette.lightGray
        case .failed: return JellyPalette.error
        case .idle: return JellyPalette.gray
        }
    }

    private var engineIcon: String {
        switch engine.phase {
        case .active: return "checkmark.seal.fill"
        case .working: return "bolt.horizontal.fill"
        case .failed: return "exclamationmark.triangle.fill"
        case .idle: return "bolt.slash.fill"
        }
    }

    private var signingAppID: String {
        let signed = engine.identity["applicationIdentifier"] ?? ""
        if let dot = signed.firstIndex(of: ".") {
            return String(signed[signed.index(after: dot)...])
        }
        return signed
    }

    private var failureMessage: String? {
        if engine.failureKey == "signing" {
            let signed = engine.identity["applicationIdentifier"] ?? ""
            let bundleID = Bundle.main.bundleIdentifier ?? "?"
            return loc.f(
                "engine_error_signing_fmt",
                signed.isEmpty ? "?" : signed,
                bundleID
            )
        }
        return loc.engineFailure(key: engine.failureKey, detail: engine.lastErrorDetail)
    }

    private var engineCard: some View {
        GlassCard(tint: engineColor.opacity(0.16)) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(engineColor.opacity(0.22))
                            .frame(width: 44, height: 44)
                        Image(systemName: "bolt.shield.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(engineColor)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(loc.t("engine_card_title"))
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                        Text(loc.t("engine_card_note"))
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(.white.opacity(0.68))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    StatusPill(text: loc.t(engine.statusKey), color: engineColor, icon: engineIcon)
                }

                Divider().background(Color.white.opacity(0.15))

                VStack(spacing: 8) {
                    InfoRow(label: loc.t("device"), value: engine.deviceModel)
                    InfoRow(label: loc.t("ios_version"), value: engine.osVersionText)
                    InfoRow(
                        label: loc.t("engine_carrier_access"),
                        value: engine.carrierChosen
                            ? (engine.carrierLabel ?? loc.t("engine_carrier_auto"))
                            : loc.t("engine_carrier_none"),
                        valueColor: engine.carrierChosen ? JellyPalette.ok : Color.white.opacity(0.75)
                    )
                    if engine.failureKey == "siri" {
                        InfoRow(
                            label: loc.t("shortcuts_status"),
                            value: loc.t(siriStatusKey),
                            valueColor: siriStatusKey == "shortcuts_authorized" ? JellyPalette.ok : Color.white.opacity(0.75)
                        )
                    }
                    if engine.isActive {
                        InfoRow(
                            label: loc.t("engine_library_access"),
                            value: loc.t(engine.libraryOK ? "engine_granted" : "engine_denied"),
                            valueColor: engine.libraryOK ? JellyPalette.ok : JellyPalette.error
                        )
                        InfoRow(
                            label: loc.t("engine_containers_access"),
                            value: loc.t(engine.containersOK ? "engine_granted" : "engine_denied"),
                            valueColor: engine.containersOK ? JellyPalette.ok : JellyPalette.error
                        )
                    }
                }

                if let failureMessage {
                    Text(failureMessage)
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundColor(JellyPalette.error)
                        .fixedSize(horizontal: false, vertical: true)
                }

                failureActions

                Button {
                    engine.activate()
                } label: {
                    HStack(spacing: 8) {
                        if engine.isWorking {
                            ProgressView().tint(.black)
                            Text(loc.t("engine_status_working"))
                        } else {
                            Image(systemName: engine.isActive ? "arrow.clockwise" : "bolt.fill")
                            Text(loc.t(engine.isActive ? "engine_retry" : "engine_activate"))
                        }
                    }
                }
                .buttonStyle(JellyPrimaryButtonStyle(
                    colors: engine.isActive
                        ? [JellyPalette.lightGray, JellyPalette.brightGray]
                        : [JellyPalette.white, JellyPalette.lightGray]
                ))
                .disabled(engine.isWorking)

                if !engine.log.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(loc.t("engine_log_title"))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.55))
                        ForEach(Array(engine.log.suffix(5).enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundColor(.white.opacity(0.55))
                                .lineLimit(3)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var failureActions: some View {
        if engine.failureKey == "signing" {
            VStack(spacing: 8) {
                Button {
                    JellyHaptics.soft()
                    showSigningHelp = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "signature")
                        Text(loc.t("engine_signing_help"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellyPrimaryButtonStyle(colors: JellyAccent.actionPair, textColor: .white))

                if !signingAppID.isEmpty {
                    Button {
                        UIPasteboard.general.string = signingAppID
                        JellyHaptics.success()
                        copiedAppID = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: copiedAppID ? "checkmark.circle.fill" : "doc.on.doc.fill")
                            Text(loc.t(copiedAppID ? "engine_copied" : "engine_copy_app_id"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellySecondaryButtonStyle())
                }
            }
        } else if engine.failureKey == "carrier" || engine.failureKey == "carrier_pick" {
            VStack(alignment: .leading, spacing: 8) {
                Text(loc.t("engine_carrier_folder_note"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.62))
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    JellyHaptics.soft()
                    showCarrierPicker = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill")
                        Text(loc.t("engine_choose_carrier_folder"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellyPrimaryButtonStyle(colors: JellyAccent.actionPair, textColor: .white))
                .disabled(engine.isWorking)
            }
        } else if engine.failureKey == "siri" {
            VStack(spacing: 8) {
                if siriStatusKey == "shortcuts_not_determined" {
                    Button {
                        requestSiri()
                    } label: {
                        HStack(spacing: 8) {
                            if requestingSiri {
                                ProgressView().tint(.white).scaleEffect(0.8)
                            } else {
                                Image(systemName: "mic.fill")
                            }
                            Text(loc.t("shortcuts_request"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyPrimaryButtonStyle(colors: JellyAccent.actionPair, textColor: .white))
                    .disabled(requestingSiri || engine.isWorking)
                }
                Button {
                    JellyHaptics.soft()
                    ShortcutsAccess.openSettings()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "gearshape.fill")
                        Text(loc.t("shortcuts_open_settings"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(
                    siriStatusKey == "shortcuts_not_determined"
                        ? AnyButtonStyle(JellySecondaryButtonStyle())
                        : AnyButtonStyle(JellyPrimaryButtonStyle(colors: JellyAccent.actionPair, textColor: .white))
                )
            }
        }
    }

    private func requestSiri() {
        guard !requestingSiri else { return }
        requestingSiri = true
        JellyHaptics.soft()
        ShortcutsAccess.request { status in
            requestingSiri = false
            siriStatusKey = status
            if status == "shortcuts_authorized" {
                engine.activate()
            }
        }
    }
}

/// Type-erased button style so a view can switch between the primary and
/// secondary Jelly button styles inline.
private struct AnyButtonStyle: ButtonStyle {
    private let makeBodyClosure: (Configuration) -> AnyView

    init<S: ButtonStyle>(_ style: S) {
        makeBodyClosure = { configuration in
            AnyView(style.makeBody(configuration: configuration))
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        makeBodyClosure(configuration)
    }
}

// MARK: - Signing help

private struct SigningHelpSheet: View {
    @EnvironmentObject private var loc: Localizer
    @Environment(\.dismiss) private var dismiss
    let signingAppID: String
    let bundleID: String
    @State private var copied = false

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        header
                        Text(loc.t("engine_signing_help_sub"))
                            .font(.system(size: 13.5, weight: .medium, design: .rounded))
                            .foregroundColor(JellyPalette.lightGray)
                            .fixedSize(horizontal: false, vertical: true)
                        helpCard(
                            icon: "checkmark.seal.fill",
                            title: loc.t("engine_signing_help_easy_title"),
                            text: loc.t("engine_signing_help_easy")
                        )
                        helpCard(
                            icon: "signature",
                            title: loc.t("engine_signing_help_cert_title"),
                            text: loc.f("engine_signing_help_cert", signingAppID.isEmpty ? "?" : signingAppID)
                        )
                        if !signingAppID.isEmpty {
                            GlassCard(tint: JellyAccent.blue.opacity(0.10), padding: 12) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(loc.t("engine_signing_help_copy_hint"))
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                        .foregroundColor(.white.opacity(0.55))
                                    Text(signingAppID)
                                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.75)
                                    Text("\(loc.t("engine_signing")) · \(bundleID)")
                                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                        .foregroundColor(.white.opacity(0.5))
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.75)
                                    Button {
                                        UIPasteboard.general.string = signingAppID
                                        JellyHaptics.success()
                                        copied = true
                                    } label: {
                                        HStack(spacing: 7) {
                                            Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                                            Text(loc.t(copied ? "engine_copied" : "engine_copy_app_id"))
                                        }
                                        .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(JellySecondaryButtonStyle())
                                }
                            }
                        }
                        Text(loc.t("engine_signing_help_note"))
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.52))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                }
                Button {
                    JellyHaptics.soft()
                    dismiss()
                } label: {
                    Text(loc.t("common_done"))
                        .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(JellyPalette.buttonGradient, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.45), lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.97))
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 10)
            }
        }
        .jellySheetSmallDetent(height: 600)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(JellyAccent.actionPair[0])
                    .frame(width: 40, height: 40)
                Image(systemName: "signature")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
            }
            Text(loc.t("engine_signing_help_title"))
                .font(.system(size: 18.5, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.top, 2)
    }

    private func helpCard(icon: String, title: String, text: String) -> some View {
        GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(JellyPalette.lightGray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

private struct InfoRow: View {
    let label: String
    let value: String
    var valueColor: Color = .white

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(.white.opacity(0.58))
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}
