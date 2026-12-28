//
//  InstallGuideSheet.swift
//  Jelly
//
//  Step-by-step guide shown after a .tendies pack has been written into
//  PosterBoard, explaining how to pick the wallpaper in the iOS gallery.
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
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(JellyPalette.buttonGradient)
                                .frame(width: 54, height: 54)
                                .shadow(color: JellyPalette.sky.opacity(0.5), radius: 14, x: 0, y: 6)
                            Image(systemName: "checkmark")
                                .font(.system(size: 24, weight: .heavy))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(loc.t("wallpaper_guide_title"))
                                .font(.system(size: 21, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(loc.f("wallpaper_guide_subtitle", guide.name))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.75))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 8)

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

                    Text(loc.f("wallpaper_guide_details", providerName, guide.descriptorCount))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.5))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        UIPasteboard.general.string = detailText
                        copied = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                            Text(loc.t(copied ? "wallpaper_guide_copied" : "wallpaper_guide_copy"))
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
                    .padding(.top, 2)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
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
        GlassCard(padding: 14) {
            HStack(alignment: .top, spacing: 12) {
                Text("\(number)")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .frame(width: 28, height: 28)
                    .background(JellyPalette.buttonGradient, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(text)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.78))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
