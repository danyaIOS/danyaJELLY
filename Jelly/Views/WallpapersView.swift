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
    @State private var showImporter = false
    @State private var pendingDelete: WallpaperPack?
    @State private var previewPack: WallpaperPack?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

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
                    LazyVGrid(columns: gridColumns, spacing: 14) {
                        ForEach(store.packs) { pack in
                            wallpaperTile(pack)
                        }
                    }
                }
                noteFooter
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .jellyReveal()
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
        .fullScreenCover(item: $previewPack) { pack in
            WallpaperPreviewScreen(
                pack: pack,
                image: store.previewImage(for: pack),
                isInstalling: store.installingPackID == pack.id,
                onInstall: {
                    store.install(pack, engine: engine)
                    previewPack = nil
                },
                onClose: { previewPack = nil }
            )
            .environmentObject(loc)
            .modifier(ClearCoverBackground())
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
                        color: JellyPalette.lightGray,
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
        ZStack {
            Color.clear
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
                    .font(.system(size: 30, weight: .bold))
                    .foregroundColor(.white.opacity(0.3))
            }
        }
        .aspectRatio(9.0 / 16.0, contentMode: .fit)
        .overlay(alignment: .bottom) {
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 78)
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
            if pack.isInstalled {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundColor(.black)
                    .frame(width: 22, height: 22)
                    .background(JellyPalette.buttonGradient, in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.4), lineWidth: 1))
                    .padding(8)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.4), radius: 10, x: 0, y: 6)
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture {
            previewPack = pack
        }
        .onLongPressGesture(minimumDuration: 0.45) {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            pendingDelete = pack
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

/// Lets the preview cover's dimmed background show the screen behind it.
private struct ClearCoverBackground: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.presentationBackground(.clear)
        } else {
            content
        }
    }
}
