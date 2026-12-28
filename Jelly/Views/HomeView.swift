//
//  HomeView.swift
//  Jelly
//

import SwiftUI
import UniformTypeIdentifiers

struct HomeView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @Binding var tab: JellyTab
    let onOpenSettings: () -> Void
    @State private var showCarrierPicker = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                header
                engineCard
                quickWallpapersCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .jellyReveal()
        .sheet(isPresented: $showCarrierPicker) {
            FolderPicker(onPick: { url in
                engine.setCarrierFolder(url)
            })
            .ignoresSafeArea()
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
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(loc.t("tab_settings"))
        }
        .padding(.top, 4)
    }

    // MARK: - Engine card

    private var engineColor: Color {
        switch engine.phase {
        case .active: return JellyPalette.white
        case .working: return JellyPalette.lightGray
        case .failed: return JellyPalette.brightGray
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

    private var failureMessage: String? {
        guard let key = engine.failureKey else { return nil }
        switch key {
        case "simulator": return loc.t("engine_simulator")
        case "unsupported": return loc.t("engine_unsupported")
        case "no_carrier", "carrier": return loc.t("engine_error_carrier")
        case "carrier_pick": return loc.t("engine_carrier_pick_failed")
        case "signing": return loc.t("engine_error_signing")
        case "siri": return loc.t("engine_error_siri")
        default:
            if let detail = engine.lastErrorDetail, !detail.isEmpty {
                return "\(loc.t("engine_error_prefix")): \(detail)"
            }
            return "\(loc.t("engine_error_prefix"))"
        }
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
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        Text(loc.t("engine_card_note"))
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.72))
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
                        value: engine.carrierOK
                            ? (engine.carrierLabel ?? loc.t("engine_granted"))
                            : loc.t("engine_carrier_none"),
                        valueColor: engine.carrierOK ? engineColor : Color.white.opacity(0.75)
                    )
                    if engine.isActive {
                        InfoRow(
                            label: loc.t("engine_library_access"),
                            value: loc.t(engine.libraryOK ? "engine_granted" : "engine_denied"),
                            valueColor: engine.libraryOK ? engineColor : JellyPalette.gray
                        )
                        InfoRow(
                            label: loc.t("engine_containers_access"),
                            value: loc.t(engine.containersOK ? "engine_granted" : "engine_denied"),
                            valueColor: engine.containersOK ? engineColor : JellyPalette.gray
                        )
                    }
                }

                if let failureMessage {
                    Text(failureMessage)
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundColor(JellyPalette.lightGray)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !engine.isActive && !engine.isWorking {
                    Button {
                        showCarrierPicker = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "folder.fill")
                            Text(loc.t("engine_choose_carrier"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellySecondaryButtonStyle())
                }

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

    // MARK: - Quick wallpapers card

    private var quickWallpapersCard: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                tab = .wallpapers
            }
        } label: {
            GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 16) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(JellyPalette.buttonGradient)
                            .frame(width: 52, height: 52)
                            .shadow(color: Color.black.opacity(0.5), radius: 10, x: 0, y: 6)
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.black)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(loc.t("home_quick_wallpapers_title"))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text(loc.t("home_quick_wallpapers_sub"))
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.72))
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(JellyPalette.brightGray)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct InfoRow: View {
    let label: String
    let value: String
    var valueColor: Color = .white

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.62))
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}
