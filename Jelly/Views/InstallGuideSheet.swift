//
//  InstallGuideSheet.swift
//  Jelly
//
//  Compact step-by-step guide: larger text in a smaller sheet, sized so all
//  steps fit without scrolling. The "installed" header appears only right after
//  an install; from Settings it shows the plain instruction.
//

import SwiftUI
import UIKit

struct InstallGuideSheet: View {
    @EnvironmentObject private var loc: Localizer
    let guide: InstallGuide
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 9) {
                        header
                        GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 12) {
                            VStack(alignment: .leading, spacing: 8) {
                                step(
                                    number: 1,
                                    title: loc.t("wallpaper_guide_step1_title"),
                                    text: loc.t("wallpaper_guide_step1")
                                )
                                step(
                                    number: 2,
                                    title: loc.t("wallpaper_guide_step2_title"),
                                    text: loc.t("wallpaper_guide_step2")
                                )
                                step(
                                    number: 3,
                                    title: loc.t("wallpaper_guide_step3_title"),
                                    text: loc.f("wallpaper_guide_step3", guide.name)
                                )
                                step(
                                    number: 4,
                                    title: loc.t("wallpaper_guide_step4_title"),
                                    text: loc.t("wallpaper_guide_step4")
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                }

                footer
            }
        }
        .jellySheetSmallDetent(height: guide.justInstalled ? 475 : 450)
        .onDisappear {
            // Right after an install run the silent quick refresh so PosterBoard
            // re-reads its descriptor store and the new pack shows up in the gallery.
            guard guide.justInstalled else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                ScreenRefresh.shared.trigger()
            }
        }
        .preferredColorScheme(.dark)
    }

    private var footer: some View {
        Button {
            dismiss()
        } label: {
            Text(loc.t("wallpaper_guide_done"))
                .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(JellyPalette.buttonGradient, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.45), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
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
            }
            .padding(.top, 2)
        }
    }

    private func step(number: Int, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 22, height: 22)
                .background(JellyPalette.gray.opacity(0.8), in: Circle())
                .overlay(Circle().strokeBorder(JellyPalette.brightGray.opacity(0.4), lineWidth: 1))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text(text)
                    .font(.system(size: 13.5, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.lightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
