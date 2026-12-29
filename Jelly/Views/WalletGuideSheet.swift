//
//  WalletGuideSheet.swift
//  Jelly
//
//  Animated post-install guide for Wallet cards: shows what to do in the
//  Wallet app so the fresh card artwork appears, with a button that opens
//  Wallet right away.
//

import SwiftUI
import UIKit

struct WalletGuideSheet: View {
    @EnvironmentObject private var loc: Localizer
    let guide: WalletGuide
    @Environment(\.dismiss) private var dismiss

    @State private var pulse = false
    @State private var swipe = false

    private var motionAllowed: Bool {
        !UIAccessibility.isReduceMotionEnabled
    }

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        header
                        HStack(spacing: 12) {
                            guidePanel(ok: false)
                            guidePanel(ok: true)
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
                    .padding(.bottom, 10)
                }
                footer
            }
        }
        .jellySheetSmallDetent(height: 560)
        .onAppear {
            guard motionAllowed else { return }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                swipe = true
            }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(JellyPalette.buttonGradient)
                    .frame(width: 40, height: 40)
                    .shadow(color: Color.black.opacity(0.5), radius: 8, x: 0, y: 4)
                Image(systemName: "wallet.pass.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.black)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(loc.t("wallet_guide_title"))
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loc.t("wallet_guide_subtitle"))
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundColor(JellyPalette.brightGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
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

    private func guidePanel(ok: Bool) -> some View {
        let tint = ok ? JellyPalette.ok : JellyPalette.error
        return VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.045))
                if ok {
                    walletSwipeAnimation
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "creditcard.fill")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundColor(.white.opacity(0.18))
                        ZStack {
                            Circle()
                                .fill(JellyPalette.error.opacity(0.92))
                                .frame(width: 34, height: 34)
                                .scaleEffect(pulse ? 1.12 : 0.94)
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .heavy))
                                .foregroundColor(.white)
                        }
                    }
                }
            }
            .frame(height: 170)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(tint.opacity(0.85), lineWidth: 1.5)
            )
            Text(loc.t(ok ? "wallet_guide_swipe" : "wallet_guide_dont_collapse"))
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundColor(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var walletSwipeAnimation: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.10))
                .frame(width: 84, height: 53)
                .offset(y: 40)
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.16))
                .frame(width: 84, height: 53)
                .offset(y: 28)
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [JellyAccent.blue, JellyAccent.indigo],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 84, height: 53)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                )
                .overlay(alignment: .bottomLeading) {
                    Text("VISA")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .foregroundColor(.white.opacity(0.9))
                        .padding(7)
                }
                .offset(y: swipe ? -22 : 14)
                .shadow(color: Color.black.opacity(0.4), radius: 6, x: 0, y: 4)
            VStack(spacing: 3) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(.white.opacity(0.9))
                    .offset(y: swipe ? -3 : 4)
                ZStack {
                    Circle()
                        .fill(JellyPalette.ok)
                        .frame(width: 22, height: 22)
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundColor(.white)
                }
            }
            .offset(y: swipe ? -58 : -44)
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Button {
                openWallet()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "wallet.pass.fill")
                    Text(loc.t("wallet_guide_open"))
                }
            }
            .buttonStyle(JellyPrimaryButtonStyle(
                colors: [JellyAccent.blue, JellyAccent.indigo],
                textColor: .white
            ))

            Button {
                JellyHaptics.soft()
                dismiss()
            } label: {
                Text(loc.t("wallet_guide_done"))
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
                    .padding(.vertical, 6)
                    .padding(.horizontal, 16)
            }
            .buttonStyle(JellyPressableStyle(scale: 0.94))
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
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
