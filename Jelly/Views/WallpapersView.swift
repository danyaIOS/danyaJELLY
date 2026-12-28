//
//  WallpapersView.swift
//  Jelly
//

import SwiftUI
import UniformTypeIdentifiers

struct WallpapersView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    @State private var showImporter = false
    @State private var pendingDelete: WallpaperPack?

    private var tendiesType: UTType {
        UTType(filenameExtension: "tendies") ?? .data
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                header
                importButton
                if store.packs.isEmpty {
                    emptyState
                } else {
                    ForEach(store.packs) { pack in
                        packCard(pack)
                    }
                }
                noteFooter
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [tendiesType, .zip],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                store.importPacks(from: urls)
            case .failure(let error):
                store.alert = StoreAlert(
                    titleKey: "wallpaper_import_failed",
                    messageKey: nil,
                    detail: error.localizedDescription
                )
            }
        }
        .confirmationDialog(
            loc.t("wallpaper_delete_title"),
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(loc.t("common_delete"), role: .destructive) {
                if let pack = pendingDelete {
                    store.delete(pack)
                }
                pendingDelete = nil
            }
            Button(loc.t("common_cancel"), role: .cancel) {
                pendingDelete = nil
            }
        } message: {
            Text(loc.t("wallpaper_delete_message"))
        }
        .sheet(item: $store.installGuide) { guide in
            InstallGuideSheet(guide: guide)
                .environmentObject(loc)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(loc.t("wallpapers_title"))
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
                if !store.packs.isEmpty {
                    StatusPill(
                        text: loc.f("wallpapers_count", store.packs.count),
                        color: JellyPalette.cyan,
                        icon: "square.stack.3d.up.fill"
                    )
                }
            }
            Text(loc.t("wallpapers_subtitle"))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.72))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Import

    private var importButton: some View {
        Button {
            showImporter = true
        } label: {
            HStack(spacing: 10) {
                if store.isImporting {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "plus.circle.fill")
                }
                Text(store.isImporting ? loc.t("wallpapers_importing") : loc.t("wallpapers_import"))
            }
        }
        .buttonStyle(JellyPrimaryButtonStyle())
        .disabled(store.isImporting)
    }

    private var emptyState: some View {
        GlassCard(tint: JellyPalette.sky.opacity(0.12), padding: 24) {
            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(JellyPalette.buttonGradient)
                        .frame(width: 88, height: 88)
                        .shadow(color: JellyPalette.sky.opacity(0.45), radius: 18, x: 0, y: 8)
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(.white)
                }
                Text(loc.t("wallpapers_empty_title"))
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text(loc.t("wallpapers_empty_sub"))
                    .font(.system(size: 13.5, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Pack card

    private func packCard(_ pack: WallpaperPack) -> some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    preview(pack)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(pack.name)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(2)
                        Text(loc.f("wallpaper_descriptors_count", pack.descriptorCount))
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.66))
                        Text(DateFormatter.jellyMedium.string(from: pack.importedAt))
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                        HStack(spacing: 6) {
                            StatusPill(
                                text: loc.t("wallpaper_saved_badge"),
                                color: JellyPalette.cyan,
                                icon: "checkmark.circle.fill"
                            )
                            if pack.isInstalled {
                                StatusPill(
                                    text: loc.t("wallpaper_installed_badge"),
                                    color: Color(red: 0.30, green: 0.95, blue: 0.62),
                                    icon: "sparkles"
                                )
                            }
                        }
                        if let installedAt = pack.installedAt {
                            Text(loc.f("wallpaper_installed_at", DateFormatter.jellyMedium.string(from: installedAt)))
                                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        if pack.isInstalled {
                            Text(loc.t("wallpaper_find_hint"))
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(JellyPalette.cyan.opacity(0.9))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                    Button {
                        pendingDelete = pack
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white.opacity(0.78))
                            .padding(9)
                            .background(Color.white.opacity(0.1), in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    store.install(pack, engine: engine)
                } label: {
                    HStack(spacing: 8) {
                        if store.installingPackID == pack.id {
                            ProgressView().tint(.white)
                            Text(loc.t("wallpaper_applying"))
                        } else {
                            Image(systemName: "square.and.arrow.down.fill")
                            Text(loc.t("wallpaper_apply"))
                        }
                    }
                }
                .buttonStyle(JellyPrimaryButtonStyle(
                    colors: pack.isInstalled
                        ? [JellyPalette.cyan, JellyPalette.violet]
                        : [JellyPalette.sky, JellyPalette.violet, JellyPalette.cyan]
                ))
                .disabled(store.installingPackID != nil)

                if pack.isInstalled {
                    Button {
                        store.showGuide(for: pack)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "questionmark.circle.fill")
                            Text(loc.t("wallpaper_how_to_find"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellySecondaryButtonStyle())
                }
            }
        }
    }

    @ViewBuilder
    private func preview(_ pack: WallpaperPack) -> some View {
        let size = CGSize(width: 84, height: 112)
        if let image = store.previewImage(for: pack) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size.width, height: size.height)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(JellyPalette.buttonGradient)
                Image(systemName: "photo.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white.opacity(0.9))
            }
            .frame(width: size.width, height: size.height)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)
        }
    }

    private var noteFooter: some View {
        Text(loc.t("wallpaper_install_note"))
            .font(.system(size: 11.5, weight: .medium, design: .rounded))
            .foregroundColor(.white.opacity(0.5))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }
}
