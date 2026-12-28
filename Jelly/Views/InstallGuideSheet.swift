//
//  InstallGuideSheet.swift
//  Jelly
//
//  Compact step-by-step guide. Sized so all four steps fit without scrolling;
//  the "installed" header and details appear only right after an install;
//  from Settings it shows the plain instruction.
//

import SwiftUI
import UIKit

struct InstallGuideSheet: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var respring: RespringController
    let guide: InstallGuide
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
    @State private var refreshedInGuide = false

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

                        if guide.justInstalled && guide.descriptorCount > 0 {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(loc.f("wallpaper_guide_details", providerName, guide.descriptorCount))
                                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                    .foregroundColor(JellyPalette.gray)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                Button {
                                    UIPasteboard.general.string = detailText
                                    copied = true
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                                            .font(.system(size: 11.5, weight: .bold))
                                        Text(loc.t(copied ? "wallpaper_guide_copied" : "wallpaper_guide_copy"))
                                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    }
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 32)
                                    .background(JellyPalette.darkGray.opacity(0.78), in: Capsule())
                                    .overlay(Capsule().strokeBorder(JellyPalette.gray.opacity(0.5), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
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
        .jellySheetSmallDetent(height: guide.justInstalled ? 580 : 500)
        .onDisappear {
            // Right after an install the guide hands over to the quick refresh:
            // a respring makes PosterBoard re-read the store, so the wallpaper
            // shows up without a full reboot.
            guard guide.justInstalled, !refreshedInGuide else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                respring.trigger()
            }
        }
        .preferredColorScheme(.dark)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button {
                refreshedInGuide = true
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    respring.trigger()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 13, weight: .bold))
                    Text(loc.t("respring_confirm"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(JellyPalette.darkGray.opacity(0.9), in: Capsule())
                .overlay(Capsule().strokeBorder(JellyPalette.gray.opacity(0.55), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                dismiss()
            } label: {
                Text(loc.t("wallpaper_guide_done"))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.black)
                    .frame(width: 122, height: 44)
                    .background(JellyPalette.buttonGradient, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.45), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(.plain)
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
            HStack(spacing: 9) {
                ZStack {
                    Circle()
                        .fill(JellyPalette.buttonGradient)
                        .frame(width: 38, height: 38)
                        .shadow(color: Color.black.opacity(0.5), radius: 8, x: 0, y: 4)
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(.black)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(loc.t("wallpaper_guide_title"))
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(loc.f("wallpaper_guide_subtitle", guide.name))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(JellyPalette.brightGray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 2)
        } else {
            HStack(spacing: 9) {
                ZStack {
                    Circle()
                        .fill(JellyPalette.buttonGradient)
                        .frame(width: 38, height: 38)
                    Image(systemName: "book.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.black)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(loc.t("settings_guide_title"))
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text(loc.t("settings_guide_subtitle"))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(JellyPalette.brightGray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 2)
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
        HStack(alignment: .top, spacing: 9) {
            Text("\(number)")
                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 20, height: 20)
                .background(JellyPalette.gray.opacity(0.8), in: Circle())
                .overlay(Circle().strokeBorder(JellyPalette.brightGray.opacity(0.4), lineWidth: 1))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text(text)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.lightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
