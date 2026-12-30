//
//  InstallGuideSheet.swift
//  Jelly
//
//  Compact post-install guide: opens PosterBoard (closing it from the app
//  switcher makes PosterBoard reload its descriptor store, no reboot needed)
//  and tells where to find the pack in the wallpaper gallery. The "installed"
//  header appears only right after an install; from a pack card it shows the
//  plain instruction.

import SwiftUI
import UIKit

struct InstallGuideSheet: View {
    @EnvironmentObject private var loc: Localizer
    let guide: InstallGuide
    @Environment(\.dismiss) private var dismiss
    @State private var openPosterBoardAfterDismiss = false
    @State private var respringAfterDismiss = false

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 9) {
                        header
                        if guide.justInstalled {
                            refreshNotice
                        }
                        stepsCard
                        fallbackCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                }

                footer
            }
        }
        .jellySheetSmallDetent(height: guide.justInstalled ? 560 : 420)
        .onDisappear {
            if respringAfterDismiss {
                respringAfterDismiss = false
                openPosterBoardAfterDismiss = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    ScreenRefresh.shared.trigger()
                }
                return
            }
            // PosterBoard reads descriptors only when its process starts.
            // Opening it and closing it from the app switcher makes the
            // gallery re-read the packs without any reboot.
            guard openPosterBoardAfterDismiss else { return }
            openPosterBoardAfterDismiss = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                PosterBoardLauncher.openPosterBoard()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func dismissGuide(openPosterBoard: Bool = false, respring: Bool = false) {
        openPosterBoardAfterDismiss = openPosterBoard
        respringAfterDismiss = respring
        dismiss()
    }

    private var refreshNotice: some View {
        GlassCard(tint: JellyPalette.white.opacity(0.08), padding: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "arrow.up.forward.app.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t("wallpaper_refresh_title"))
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(loc.t("wallpaper_refresh_note"))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(JellyPalette.lightGray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var stepsCard: some View {
        GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "photo.stack.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 22, height: 22)
                    Text(loc.t("wallpaper_find_title"))
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                stepRow(
                    number: 1,
                    title: loc.t("wallpaper_guide_step1_title"),
                    detail: loc.t("wallpaper_guide_step1")
                )
                stepRow(
                    number: 2,
                    title: loc.t("wallpaper_guide_step2_title"),
                    detail: loc.t("wallpaper_guide_step2")
                )
                stepRow(
                    number: 3,
                    title: loc.t("wallpaper_guide_step3_title"),
                    detail: loc.f("wallpaper_guide_step3", guide.name)
                )
            }
        }
    }

    private func stepRow(number: Int, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 22, height: 22)
                .background(Color.white.opacity(0.10), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.lightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var fallbackCard: some View {
        GlassCard(tint: JellyAccent.blue.opacity(0.10), padding: 12) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "arrow.up.forward.app.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 22, height: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc.t("wallpaper_guide_step4_title"))
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text(loc.t("wallpaper_guide_step4"))
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(JellyPalette.lightGray)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button {
                    dismissGuide(openPosterBoard: true)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.up.forward.app.fill")
                        Text(loc.t("wallpaper_open_posterboard"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellySecondaryButtonStyle())
            }
        }
    }

    private var closeButton: some View {
        Button {
            dismissGuide(openPosterBoard: false)
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white.opacity(0.9))
                .frame(width: 32, height: 32)
                .background(JellyPalette.darkGray.opacity(0.9), in: Circle())
                .overlay(Circle().strokeBorder(JellyPalette.gray.opacity(0.55), lineWidth: 1))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.9))
        .accessibilityLabel(loc.t("common_cancel"))
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Button {
                dismissGuide(openPosterBoard: guide.justInstalled)
            } label: {
                Text(loc.t(guide.justInstalled ? "wallpaper_open_posterboard" : "common_done"))
                    .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(JellyPalette.buttonGradient, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.45), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(JellyPressableStyle(scale: 0.97))
            if guide.justInstalled {
                Button {
                    dismissGuide(respring: true)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.clockwise")
                        Text(loc.t("wallpaper_respring"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellySecondaryButtonStyle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(
            LinearGradient(
                colors: [Color.clear, JellyPalette.black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    @ViewBuilder
    private var header: some View {
        if guide.justInstalled {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(JellyPalette.buttonGradient)
                        .frame(width: 40, height: 40)
                        .shadow(color: Color.black.opacity(0.5), radius: 8, x: 0, y: 4)
                    Image(systemName: "checkmark")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundColor(.black)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(loc.t("wallpaper_guide_title"))
                        .font(.system(size: 18.5, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(loc.f("wallpaper_guide_subtitle", guide.name))
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundColor(JellyPalette.brightGray)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                closeButton
            }
            .padding(.top, 2)
        } else {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(JellyPalette.buttonGradient)
                        .frame(width: 40, height: 40)
                    Image(systemName: "book.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.black)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(loc.t("settings_guide_title"))
                        .font(.system(size: 18.5, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text(loc.t("settings_guide_subtitle"))
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundColor(JellyPalette.brightGray)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                closeButton
            }
            .padding(.top, 2)
        }
    }
}
