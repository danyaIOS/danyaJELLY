//
//  InstallGuideSheet.swift
//  Jelly
//
//  Compact step-by-step guide shown after a .tendies pack has been written into
//  PosterBoard and available anytime from Settings.
//

import SwiftUI
import UIKit

struct InstallGuideSheet: View {
    @EnvironmentObject private var loc: Localizer
    let guide: InstallGuide
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        ZStack {
            JellyBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(JellyPalette.buttonGradient)
                                .frame(width: 42, height: 42)
                                .shadow(color: JellyPalette.sky.opacity(0.45), radius: 10, x: 0, y: 5)
                            Image(systemName: "checkmark")
                                .font(.system(size: 18, weight: .heavy))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(loc.t("wallpaper_guide_title"))
                                .font(.system(size: 18, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(loc.f("wallpaper_guide_subtitle", guide.name))
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.72))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 6)

                    GlassCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 11) {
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

                    if guide.descriptorCount > 0 {
                        Text(loc.f("wallpaper_guide_details", providerName, guide.descriptorCount))
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.48))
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

                    Button {
                        dismiss()
                    } label: {
                        Text(loc.t("wallpaper_guide_done"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyPrimaryButtonStyle())
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
        }
        .preferredColorScheme(.dark)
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
                .background(JellyPalette.buttonGradient, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text(text)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.76))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
