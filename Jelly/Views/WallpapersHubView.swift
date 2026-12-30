//
//  WallpapersHubView.swift
//  Jelly
//
//  Wallpapers area presented from the Home card. Own dashboard layout:
//  a featured catalog card, library and import tiles, and compact actions.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct WallpapersHubView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    let onClose: () -> Void

    private enum Screen {
        case hub
        case library
        case catalog
    }

    private struct HubDialog: Identifiable {
        enum Kind {
            case info
            case deleteAll
        }

        let id = UUID()
        let kind: Kind
        let title: String
        let message: String?
    }

    @State private var screen: Screen = .hub
    @State private var showImporter = false
    @State private var dialog: HubDialog?
    @State private var entered = false

    private var tendiesType: UTType {
        UTType(filenameExtension: "tendies") ?? .data
    }

    var body: some View {
        ZStack {
            JellyBackground()
            switch screen {
            case .hub:
                hubScreen
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            case .library:
                WallpaperLibraryView(onBack: { go(.hub) })
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            case .catalog:
                WallpaperCatalogView(onBack: { go(.hub) })
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showImporter) {
            DocumentPicker(
                contentTypes: [tendiesType, .zip],
                onPick: { urls in
                    showImporter = false
                    store.importPacks(from: urls)
                    go(.library)
                },
                onCancel: { showImporter = false }
            )
            .ignoresSafeArea()
        }
        .sheet(item: $store.installGuide) { guide in
            InstallGuideSheet(guide: guide)
                .environmentObject(loc)
        }
        .alert(item: $dialog) { item in
            switch item.kind {
            case .deleteAll:
                return Alert(
                    title: Text(item.title),
                    message: item.message.map { Text($0) },
                    primaryButton: .destructive(Text(loc.t("common_delete"))) {
                        JellyHaptics.medium()
                        store.deleteAll()
                        go(.library)
                    },
                    secondaryButton: .cancel(Text(loc.t("common_cancel")))
                )
            case .info:
                return Alert(
                    title: Text(item.title),
                    message: item.message.map { Text($0) },
                    dismissButton: .default(Text(loc.t("common_ok")))
                )
            }
        }
    }

    private func go(_ target: Screen) {
        JellyHaptics.selection()
        withAnimation(.easeInOut(duration: 0.22)) {
            screen = target
        }
    }

    // MARK: - Dashboard

    private var hubScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 12)
                    .animation(.easeOut(duration: 0.35), value: entered)
                catalogHero
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 16)
                    .animation(.easeOut(duration: 0.4).delay(0.05), value: entered)
                HStack(spacing: 12) {
                    tile(
                        icon: "photo.stack.fill",
                        colors: JellyAccent.pair(.plum),
                        title: loc.t("wallpapers_library_title"),
                        subtitle: store.packs.isEmpty
                            ? loc.t("wallpapers_library_sub_empty")
                            : loc.f("wallpapers_library_sub_fmt", store.packs.count)
                    ) {
                        go(.library)
                    }
                    tile(
                        icon: "tray.and.arrow.down.fill",
                        colors: JellyAccent.pair(.indigo),
                        title: loc.t("wallpapers_import"),
                        subtitle: loc.t("wallpapers_import_sub")
                    ) {
                        JellyHaptics.soft()
                        showImporter = true
                    }
                }
                .opacity(entered ? 1 : 0)
                .offset(y: entered ? 0 : 16)
                .animation(.easeOut(duration: 0.4).delay(0.1), value: entered)

                Text(loc.t("wallpapers_manage_section").uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .kerning(1.2)
                    .foregroundColor(.white.opacity(0.42))
                    .padding(.leading, 4)
                    .padding(.top, 4)

                HStack(spacing: 12) {
                    compactAction(
                        icon: "arrow.counterclockwise",
                        title: loc.t("wallpapers_reset_collections"),
                        color: JellyAccent.amber
                    ) {
                        resetCollections()
                    }
                    compactAction(
                        icon: "trash",
                        title: loc.t("wallpapers_delete_all"),
                        color: JellyAccent.red
                    ) {
                        guard !store.packs.isEmpty else {
                            dialog = HubDialog(
                                kind: .info,
                                title: loc.t("wallpapers_library_title"),
                                message: loc.t("wallpapers_library_sub_empty")
                            )
                            return
                        }
                        dialog = HubDialog(
                            kind: .deleteAll,
                            title: loc.t("wallpapers_delete_all_confirm_title"),
                            message: loc.t("wallpapers_delete_all_confirm_note")
                        )
                    }
                }
                .opacity(entered ? 1 : 0)
                .animation(.easeOut(duration: 0.4).delay(0.14), value: entered)

                ToolRowCard(
                    icon: "arrow.up.forward.app.fill",
                    colors: JellyAccent.pair(.blue),
                    title: loc.t("wallpaper_open_posterboard"),
                    subtitle: loc.t("wallpaper_open_posterboard_sub")
                ) {
                    JellyHaptics.soft()
                    PosterBoardLauncher.openPosterBoard()
                }
                .opacity(entered ? 1 : 0)
                .offset(y: entered ? 0 : 16)
                .animation(.easeOut(duration: 0.4).delay(0.18), value: entered)

                ToolRowCard(
                    icon: "arrow.clockwise",
                    colors: JellyAccent.pair(.teal),
                    title: loc.t("wallpaper_respring"),
                    subtitle: loc.t("wallpaper_respring_sub")
                ) {
                    JellyHaptics.soft()
                    ScreenRefresh.shared.trigger()
                }
                .opacity(entered ? 1 : 0)
                .offset(y: entered ? 0 : 16)
                .animation(.easeOut(duration: 0.4).delay(0.22), value: entered)

                Text(loc.t("wallpapers_hub_footer"))
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.38))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
                    .padding(.horizontal, 12)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .onAppear { entered = true }
        .alert(item: $store.alert) { alert in
            var messageText: String?
            if let detail = alert.detail, !detail.isEmpty {
                messageText = detail
            } else if let key = alert.messageKey {
                messageText = loc.t(key)
            }
            return Alert(
                title: Text(loc.t(alert.titleKey)),
                message: messageText.map { Text($0) },
                dismissButton: .default(Text(loc.t("common_ok")))
            )
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                JellyHaptics.soft()
                onClose()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .jellyGlassCircle(tint: Color.white.opacity(0.06), interactive: true)
            }
            .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
            .accessibilityLabel(loc.t("common_back"))
            VStack(alignment: .leading, spacing: 2) {
                Text(loc.t("wallpapers_hub_title"))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(loc.t("wallpapers_hub_subtitle"))
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.55))
            }
            Spacer(minLength: 0)
        }
    }

    private var catalogHero: some View {
        Button {
            go(.catalog)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    ToolIconTile(icon: "square.grid.2x2.fill", colors: JellyAccent.pair(.blue), size: 46)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.55))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.07), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(loc.t("wallpapers_catalog_title"))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.white)
                    Text(loc.t("wallpapers_catalog_sub"))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(.white.opacity(0.58))
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10, weight: .semibold))
                    Text(loc.t("wallpapers_catalog_badge"))
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(.white.opacity(0.72))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.07), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .jellyGlass(cornerRadius: 26, tint: JellyAccent.blue.opacity(0.10))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.98))
    }

    private func tile(
        icon: String,
        colors: [Color],
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                ToolIconTile(icon: icon, colors: colors, size: 42)
                Spacer(minLength: 14)
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.52))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 136, alignment: .leading)
            .jellyGlass(cornerRadius: 22, tint: Color.white.opacity(0.035))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.975))
    }

    private func compactAction(
        icon: String,
        title: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .jellyGlass(cornerRadius: 18, tint: Color.white.opacity(0.03))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.975))
    }

    private func resetCollections() {
        guard engine.isActive else {
            dialog = HubDialog(
                kind: .info,
                title: loc.t("wallpaper_engine_needed"),
                message: nil
            )
            return
        }
        JellyHaptics.soft()
        let core = engine.core
        Task {
            let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
                do {
                    try PosterBoardInstaller.resetCollections(engine: core)
                    return true
                } catch {
                    return false
                }
            }.value
            if ok {
                JellyHaptics.success()
                dialog = HubDialog(
                    kind: .info,
                    title: loc.t("wallpapers_reset_done"),
                    message: loc.t("wallpapers_reset_done_detail")
                )
            } else {
                JellyHaptics.error()
                dialog = HubDialog(
                    kind: .info,
                    title: loc.t("wallpapers_reset_failed"),
                    message: nil
                )
            }
        }
    }
}
