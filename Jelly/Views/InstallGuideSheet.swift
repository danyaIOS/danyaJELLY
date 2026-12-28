//
//  InstallGuideSheet.swift
//  Jelly
//
//  Compact step-by-step guide. The "installed" header and details appear only
//  right after an install; from Settings it shows the plain instruction.
//

import SwiftUI
import UIKit

struct InstallGuideSheet: View {
    @EnvironmentObject private var loc: Localizer
    let guide: InstallGuide
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
    @State private var openedPosterBoard = false

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        header
                        GlassCard(tint: JellyPalette.darkGray.opacity(0.5), padding: 14) {
                            VStack(alignment: .leading, spacing: 12) {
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

                        if guide.justInstalled && guide.descriptorCount > 0 {
                            Text(loc.f("wallpaper_guide_details", providerName, guide.descriptorCount))
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundColor(JellyPalette.gray)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Button {
                                UIPasteboard.general.string = detailText
                                copied = true
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                                    Text(loc.t(copied ? "wallpaper_guide_copied" : "wallpaper_guide_copy"))
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(JellySecondaryButtonStyle())
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 12)
                }

                VStack(spacing: 8) {
                    Button {
                        openedPosterBoard = true
                        PosterBoardRefresh.openPosterBoard()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "square.stack.3d.up.fill")
                            Text(loc.t("wallpaper_open_posterboard"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellySecondaryButtonStyle())

                    Button {
                        dismiss()
                    } label: {
                        Text(loc.t("wallpaper_guide_done"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyPrimaryButtonStyle())
                }
                .padding(.horizontal, 18)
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
        }
        .onDisappear {
            // Right after an install the guide hands over to PosterBoard: opening
            // it reloads the descriptor store, so the wallpaper shows up without a reboot.
            guard guide.justInstalled, !openedPosterBoard else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                PosterBoardRefresh.openPosterBoard()
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var header: some View {
        if guide.justInstalled {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(JellyPalette.buttonGradient)
                        .frame(width: 42, height: 42)
                        .shadow(color: Color.black.opacity(0.5), radius: 10, x: 0, y: 5)
                    Image(systemName: "checkmark")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundColor(.black)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t("wallpaper_guide_title"))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(loc.f("wallpaper_guide_subtitle", guide.name))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(JellyPalette.brightGray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 6)
        } else {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(JellyPalette.buttonGradient)
                        .frame(width: 42, height: 42)
                    Image(systemName: "book.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.black)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t("settings_guide_title"))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text(loc.t("settings_guide_subtitle"))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(JellyPalette.brightGray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 6)
        }
    }

    private var providerName: String {
        if guide.provider.contains("Collections") {
            return loc.t("wallpaper_provider_collections")
        }
        return guide.provider.isEmpty ? "PosterBoard" : guide.provider
    }

    private var detailText: String {
        "\(guide.name) · \(providerName) · \(guide.ids.joined(separator: ", "))"
    }

    private func step(number: Int, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 22, height: 22)
                .background(JellyPalette.gray.opacity(0.8), in: Circle())
                .overlay(Circle().strokeBorder(JellyPalette.brightGray.opacity(0.4), lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text(text)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.lightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
