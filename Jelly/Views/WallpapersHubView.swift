//
//  WallpapersHubView.swift
//  Jelly
//
//  Redesigned wallpapers area presented from the Home card: a hub with the
//  catalog, the user's library, .tendies import, collections reset and a
//  "delete all" action.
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

    private var tendiesType: UTType {
        UTType(filenameExtension: "tendies") ?? .data
    }

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            switch screen {
            case .hub:
                hubScreen
                    .transition(.opacity.combined(with: .move(edge: .leading)))
            case .library:
                WallpaperLibraryView(onBack: { go(.hub) })
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            case .catalog:
                WallpaperCatalogView(onBack: { go(.hub) })
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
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
        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
            screen = target
        }
    }

    // MARK: - Hub

    private var hubScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                header
                Text(loc.t("wallpapers_hub_section"))
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.leading, 4)
                ToolMenuCard(entries: menuEntries)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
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
            backButton {
                JellyHaptics.soft()
                onClose()
            }
            Text(loc.t("wallpapers_hub_title"))
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
    }

    private var menuEntries: [ToolMenuEntry] {
        let count = store.packs.count
        let librarySubtitle = count > 0 ? loc.f("wallpapers_library_sub_fmt", count) : loc.t("wallpapers_library_sub_empty")
        return [
            ToolMenuEntry(
                icon: "square.grid.2x2.fill",
                colors: [
                    Color(red: 0.30, green: 0.56, blue: 0.98),
                    Color(red: 0.16, green: 0.36, blue: 0.88)
                ],
                title: loc.t("wallpapers_catalog_title"),
                subtitle: loc.t("wallpapers_catalog_sub"),
                action: { go(.catalog) }
            ),
            ToolMenuEntry(
                icon: "photo.stack.fill",
                colors: [
                    Color(red: 0.86, green: 0.37, blue: 0.93),
                    Color(red: 0.62, green: 0.30, blue: 0.92)
                ],
                title: loc.t("wallpapers_library_title"),
                subtitle: librarySubtitle,
                action: { go(.library) }
            ),
            ToolMenuEntry(
                icon: "tray.and.arrow.down.fill",
                colors: [
                    Color(red: 0.48, green: 0.45, blue: 0.98),
                    Color(red: 0.33, green: 0.26, blue: 0.85)
                ],
                title: loc.t("wallpapers_import"),
                subtitle: loc.t("wallpapers_import_sub"),
                action: {
                    JellyHaptics.soft()
                    showImporter = true
                }
            ),
            ToolMenuEntry(
                icon: "arrow.counterclockwise.circle.fill",
                colors: [
                    Color(red: 0.98, green: 0.62, blue: 0.26),
                    Color(red: 0.92, green: 0.42, blue: 0.16)
                ],
                title: loc.t("wallpapers_reset_collections"),
                titleColor: Color(red: 0.98, green: 0.66, blue: 0.30),
                showsChevron: false,
                action: { resetCollections() }
            ),
            ToolMenuEntry(
                icon: "trash.fill",
                colors: [
                    Color(red: 0.96, green: 0.32, blue: 0.32),
                    Color(red: 0.82, green: 0.18, blue: 0.20)
                ],
                title: loc.t("wallpapers_delete_all"),
                destructive: true,
                showsChevron: false,
                action: {
                    dialog = HubDialog(
                        kind: .deleteAll,
                        title: loc.t("wallpapers_delete_all_confirm_title"),
                        message: loc.t("wallpapers_delete_all_confirm_note")
                    )
                }
            )
        ]
    }

    private func backButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 42, height: 42)
                .background(JellyPalette.darkGray.opacity(0.85), in: Circle())
                .overlay(Circle().strokeBorder(JellyPalette.gray.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
        .accessibilityLabel(loc.t("common_back"))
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
