//
//  WalletGuideSheet.swift
//  Jelly
//
//  Simple post-install guide for Wallet cards, following the reference: two
//  animated boards show what to do (swipe the card up) and what not to do
//  (collapse the card), with a button that opens Wallet right away.
//

import SwiftUI
import UIKit

struct WalletGuideSheet: View {
    @EnvironmentObject private var loc: Localizer
    let guide: WalletGuide
    @Environment(\.dismiss) private var dismiss

    @State private var swipe = false
    @State private var wrong = false

    private var motionAllowed: Bool {
        !UIAccessibility.isReduceMotionEnabled
    }

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        header
                        HStack(spacing: 12) {
                            wrongPanel
                            correctPanel
                        }
                        Text(loc.t("wallet_guide_note"))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.6))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                }
                footer
            }
        }
        .jellySheetSmallDetent(height: 520)
        .onAppear {
            guard motionAllowed else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                swipe = true
            }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                wrong = true
            }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(JellyPalette.buttonGradient)
                    .frame(width: 38, height: 38)
                    .shadow(color: Color.black.opacity(0.5), radius: 8, x: 0, y: 4)
                Image(systemName: "wallet.pass.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.black)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(loc.t("wallet_guide_title"))
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(loc.t("wallet_guide_subtitle"))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button {
                JellyHaptics.soft()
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

    // MARK: - Simple animated boards

    private var wrongPanel: some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.045))
                ZStack {
                    Circle()
                        .fill(JellyPalette.error.opacity(0.92))
                        .frame(width: 36, height: 36)
                        .scaleEffect(wrong ? 1.12 : 0.96)
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(.white)
                }
            }
            .frame(height: 166)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(JellyPalette.error.opacity(0.85), lineWidth: 1.5)
            )
            Text(loc.t("wallet_guide_dont_collapse"))
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundColor(JellyPalette.error)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
    }

    private var correctPanel: some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.045))
                VStack(spacing: 0) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(.white.opacity(swipe ? 0.95 : 0.45))
                        .offset(y: swipe ? -4 : 4)
                        .padding(.bottom, 8)
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: JellyAccent.actionPair,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 88, height: 54)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                            )
                            .shadow(color: Color.black.opacity(0.4), radius: 6, x: 0, y: 4)
                        ZStack {
                            Circle()
                                .fill(JellyPalette.ok)
                                .frame(width: 24, height: 24)
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .heavy))
                                .foregroundColor(.white)
                        }
                    }
                    .offset(y: swipe ? -18 : 16)
                }
                .padding(.vertical, 12)
            }
            .frame(height: 166)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(JellyPalette.ok.opacity(0.85), lineWidth: 1.5)
            )
            Text(loc.t("wallet_guide_swipe"))
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundColor(JellyPalette.ok)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Button {
                openWallet()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "wallet.pass.fill")
                    Text(loc.t("wallet_guide_open"))
                }
            }
            .buttonStyle(JellyPrimaryButtonStyle(
                colors: JellyAccent.actionPair,
                textColor: .white
            ))

            Button {
                JellyHaptics.soft()
                dismiss()
            } label: {
                Text(loc.t("wallet_guide_done"))
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
                    .padding(.vertical, 5)
                    .padding(.horizontal, 16)
            }
            .buttonStyle(JellyPressableStyle(scale: 0.94))
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .background(
            LinearGradient(
                colors: [Color.clear, JellyPalette.black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private func openWallet() {
        JellyHaptics.soft()
        guard let url = URL(string: "shoebox://") else { return }
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
}
