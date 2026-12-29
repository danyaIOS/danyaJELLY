//
//  ComingSoonSheet.swift
//  Jelly
//
//  Small sheet shown when a redesigned Home card opens a feature that is
//  still on the roadmap.
//

import SwiftUI

struct ComingSoonItem: Identifiable {
    let id = UUID()
    let title: String
    let icon: String
    let colors: [Color]
}

struct ComingSoonSheet: View {
    @EnvironmentObject private var loc: Localizer
    let item: ComingSoonItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: item.colors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 62, height: 62)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.3), lineWidth: 1)
                        )
                        .shadow(color: (item.colors.first ?? .clear).opacity(0.5), radius: 12, x: 0, y: 6)
                    Image(systemName: item.icon)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.top, 6)

                Text(loc.t("coming_soon_badge").uppercased())
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .kerning(1.2)
                    .foregroundColor(.white.opacity(0.7))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.08), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))

                Text(loc.f("coming_soon_title_fmt", item.title))
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text(loc.t("coming_soon_note"))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.lightGray)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                Button {
                    JellyHaptics.soft()
                    dismiss()
                } label: {
                    Text(loc.t("common_ok"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellyPrimaryButtonStyle())
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 14)
        }
        .preferredColorScheme(.dark)
    }
}
