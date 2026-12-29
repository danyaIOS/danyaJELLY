//
//  WallpapersView.swift
//  Jelly
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct WallpapersView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    let onClose: () -> Void
    @State private var showImporter = false
    @State private var deleteConfirmID: String?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var tendiesType: UTType {
        UTType(filenameExtension: "tendies") ?? .data
    }

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    header
                    importButton
                    if store.packs.isEmpty {
                        emptyState
                    } else {
                        LazyVGrid(columns: gridColumns, spacing: 14) {
                            ForEach(store.packs) { pack in
                                wallpaperTile(pack)
                            }
                        }
                    }
                    noteFooter
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .jellyReveal()
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showImporter) {
            DocumentPicker(
                contentTypes: [tendiesType, .zip],
                onPick: { urls in
                    showImporter = false
                    store.importPacks(from: urls)
                },
                onCancel: { showImporter = false }
            )
            .ignoresSafeArea()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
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
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(loc.t("wallpapers_title"))
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    if !store.packs.isEmpty {
                        StatusPill(
                            text: loc.f("wallpapers_count", store.packs.count),
                            color: JellyPalette.lightGray,
                            icon: "square.stack.3d.up.fill"
                        )
                    }
                }
                Text(loc.t("wallpapers_subtitle"))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.72))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Import

    private var importButton: some View {
        Button {
            JellyHaptics.soft()
            showImporter = true
        } label: {
            HStack(spacing: 10) {
                if store.isImporting {
                    ProgressView().tint(.black)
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
        GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 24) {
            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(JellyPalette.buttonGradient)
                        .frame(width: 88, height: 88)
                        .shadow(color: Color.black.opacity(0.5), radius: 16, x: 0, y: 8)
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(.black)
                }
                Text(loc.t("wallpapers_empty_title"))
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text(loc.t("wallpapers_empty_sub"))
                    .font(.system(size: 13.5, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.lightGray)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Library tile

    private func wallpaperTile(_ pack: WallpaperPack) -> some View {
        VStack(spacing: 8) {
            tileArtwork(pack)
            installButton(pack)
        }
    }

    /// Strict 9:16 artwork: the tile is always exactly 9:16 no matter the image
    /// size, and the picture is cropped (never stretched) to fill it. A quick
    /// long press reveals the delete button right on this tile.
    private func tileArtwork(_ pack: WallpaperPack) -> some View {
        let isDeleting = deleteConfirmID == pack.id
        return Color.clear
            .aspectRatio(9.0 / 16.0, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    ZStack {
                        if let image = store.previewImage(for: pack) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                        } else {
                            LinearGradient(
                                colors: [JellyPalette.darkGray, JellyPalette.black],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            Image(systemName: "photo.fill")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.white.opacity(0.3))
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                }
            }
            .overlay(alignment: .bottom) {
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.85)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 70)
            }
            .overlay(alignment: .bottomLeading) {
                Text(pack.name)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(10)
            }
            .overlay(alignment: .topTrailing) {
                if pack.isInstalled && !isDeleting {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundColor(.black)
                        .frame(width: 22, height: 22)
                        .background(JellyPalette.buttonGradient, in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.4), lineWidth: 1))
                        .padding(8)
                }
            }
            .overlay {
                if isDeleting {
                    deleteOverlay(pack)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        isDeleting ? JellyPalette.error.opacity(0.85) : Color.white.opacity(0.22),
                        lineWidth: isDeleting ? 2 : 1
                    )
            )
            .shadow(color: Color.black.opacity(0.4), radius: 10, x: 0, y: 6)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .onLongPressGesture(minimumDuration: 0.25) {
                JellyHaptics.medium()
                withAnimation(.easeInOut(duration: 0.12)) {
                    deleteConfirmID = pack.id
                }
            }
            .animation(.easeInOut(duration: 0.12), value: isDeleting)
    }

    private func deleteOverlay(_ pack: WallpaperPack) -> some View {
        ZStack {
            Color.black.opacity(0.6)
            VStack(spacing: 8) {
                Button {
                    store.delete(pack)
                    deleteConfirmID = nil
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(loc.t("common_delete"))
                    }
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 16)
                    .background(JellyPalette.error.opacity(0.95), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.94))

                Button {
                    withAnimation(.easeInOut(duration: 0.12)) {
                        deleteConfirmID = nil
                    }
                } label: {
                    Text(loc.t("common_cancel"))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.8))
                        .padding(.vertical, 4)
                        .padding(.horizontal, 10)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.92))
            }
        }
    }

    private func installButton(_ pack: WallpaperPack) -> some View {
        Button {
            store.install(pack, engine: engine)
        } label: {
            HStack(spacing: 6) {
                if store.installingPackID == pack.id {
                    ProgressView().tint(.black)
                    Text(loc.t("wallpaper_applying"))
                } else {
                    Image(systemName: "square.and.arrow.down.fill")
                    Text(loc.t("wallpaper_apply"))
                }
            }
            .font(.system(size: 12.5, weight: .bold, design: .rounded))
            .foregroundColor(.black)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(
                LinearGradient(
                    colors: pack.isInstalled
                        ? [JellyPalette.lightGray, JellyPalette.brightGray]
                        : [JellyPalette.white, JellyPalette.lightGray],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.96))
        .disabled(store.installingPackID != nil)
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
