//
//  PasscodeGuideSheet.swift
//  Jelly
//
//  Post-install guide shown after a passcode theme is applied: what to do to
//  see the new keypad and how to bring the stock one back.
//

import SwiftUI
import UIKit

struct PasscodeGuideSheet: View {
    @EnvironmentObject private var loc: Localizer
    let guide: PasscodeGuide
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        header
                        stepsCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                }

                footer
            }
        }
        .jellySheetSmallDetent(height: 480)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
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
                Text(loc.t("passcode_guide_title"))
                    .font(.system(size: 18.5, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.f("passcode_guide_subtitle_fmt", guide.name, guide.files))
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button {
                dismiss()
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
        .padding(.top, 2)
    }

    private var stepsCard: some View {
        VStack(spacing: 0) {
            stepRow(
                icon: "lock.rotation",
                titleKey: "passcode_guide_step1_title",
                noteKey: "passcode_guide_step1_note"
            )
            divider
            stepRow(
                icon: "circle.grid.3x3.fill",
                titleKey: "passcode_guide_step2_title",
                noteKey: "passcode_guide_step2_note"
            )
            divider
            stepRow(
                icon: "arrow.counterclockwise",
                titleKey: "passcode_guide_step3_title",
                noteKey: "passcode_guide_step3_note"
            )
        }
        .padding(.vertical, 4)
        .jellyGlass(cornerRadius: 22, tint: JellyPalette.darkGray.opacity(0.5))
    }

    private func stepRow(icon: String, titleKey: String, noteKey: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 26, height: 26)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(loc.t(titleKey))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t(noteKey))
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundColor(JellyPalette.lightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 1)
            .padding(.leading, 50)
            .padding(.trailing, 12)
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
        .buttonStyle(JellyPressableStyle(scale: 0.97))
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
}
