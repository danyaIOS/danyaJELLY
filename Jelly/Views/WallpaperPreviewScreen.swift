//
//  WallpaperPreviewScreen.swift
//  Jelly
//
//  Wallpaper preview opened from the library grid: a 9:16 card smaller than the
//  screen, an "Install" button under it and an X in the top-left corner.
//

import SwiftUI
import UIKit

struct WallpaperPreviewScreen: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var store: TendiesStore
    let pack: WallpaperPack
    let isInstalling: Bool
    let onInstall: () -> Void
    let onClose: () -> Void

    var body: some View {
        GeometryReader { geo in
            let maxHeight = geo.size.height - 170
            let cardWidth = max(150, min(geo.size.width - 112, maxHeight * 9.0 / 16.0))
            let cardHeight = cardWidth * 16.0 / 9.0
            ZStack {
                Color.black.opacity(0.62)
                    .ignoresSafeArea()
                    .onTapGesture { onClose() }

                VStack(spacing: 16) {
                    Spacer(minLength: 0)
                    card
                        .frame(width: cardWidth, height: cardHeight)
                    installButton
                        .frame(width: cardWidth)
                    Spacer(minLength: 0)
                }

                VStack {
                    HStack {
                        closeButton
                        Spacer(minLength: 0)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var card: some View {
        ZStack {
            Color.black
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
                    .font(.system(size: 38, weight: .bold))
                    .foregroundColor(.white.opacity(0.3))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .overlay(alignment: .bottom) {
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 104)
        }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 3) {
                Text(pack.name)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(loc.f("wallpaper_descriptors_count", pack.descriptorCount))
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.75))
            }
            .padding(14)
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.55), radius: 24, x: 0, y: 12)
    }

    private var installButton: some View {
        Button {
            onInstall()
        } label: {
            HStack(spacing: 8) {
                if isInstalling {
                    ProgressView().tint(.black)
                    Text(loc.t("wallpaper_applying"))
                } else {
                    Image(systemName: "square.and.arrow.down.fill")
                    Text(loc.t("wallpaper_apply"))
                }
            }
        }
        .buttonStyle(JellyPrimaryButtonStyle(
            colors: pack.isInstalled
                ? [JellyPalette.lightGray, JellyPalette.brightGray]
                : [JellyPalette.white, JellyPalette.lightGray]
        ))
        .disabled(isInstalling)
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 40, height: 40)
                .background(JellyPalette.darkGray.opacity(0.9), in: Circle())
                .overlay(Circle().strokeBorder(JellyPalette.gray.opacity(0.55), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc.t("common_close"))
    }
}
