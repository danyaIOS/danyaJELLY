//
//  WalletGuideSheet.swift
//  Jelly
//
//  Post-install guide for Wallet cards: an animated iPhone mockup with the
//  Wallet app open on the user's card shows the correct swipe up gesture and
//  what not to do, with a button that opens Wallet right away.
//

import SwiftUI
import UIKit

struct WalletGuideSheet: View {
    @EnvironmentObject private var loc: Localizer
    let guide: WalletGuide
    @Environment(\.dismiss) private var dismiss

    @State private var swipe = false
    @State private var arrow = false
    @State private var wrong = false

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
                        phoneMockup
                        legend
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
        .jellySheetDetents()
        .onAppear {
            guard motionAllowed else { return }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                swipe = true
            }
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                arrow = true
            }
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                wrong = true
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

    // MARK: - iPhone mockup with Wallet open

    private var phoneMockup: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 36, style: .continuous)
                .fill(Color(red: 0.075, green: 0.075, blue: 0.085))
                .overlay(
                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1.5)
                )
            phoneScreen
                .padding(7)
            Capsule()
                .fill(Color.black)
                .frame(width: 52, height: 14)
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5))
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 13)
        }
        .frame(width: 178, height: 344)
        .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
        .shadow(color: Color.black.opacity(0.55), radius: 18, x: 0, y: 12)
    }

    private var phoneScreen: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.10, green: 0.10, blue: 0.12),
                    Color(red: 0.04, green: 0.04, blue: 0.05)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(spacing: 0) {
                HStack {
                    Text("Wallet")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                }
                .padding(.horizontal, 14)
                .padding(.top, 18)

                Spacer(minLength: 6)

                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color.white.opacity(0.09))
                        .frame(width: 108, height: 70)
                        .offset(y: 34)
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color.white.opacity(0.15))
                        .frame(width: 112, height: 72)
                        .offset(y: 18)
                    frontCard
                        .offset(y: swipe ? -22 : 10)
                        .scaleEffect(swipe ? 1.06 : 1.0)
                    swipeHint
                        .offset(y: swipe ? -64 : -46)
                }
                .frame(height: 150)

                Spacer(minLength: 6)

                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Color.white.opacity(0.10))
                            .frame(width: 30, height: 20)
                    }
                }
                .padding(.bottom, 10)

                Capsule()
                    .fill(Color.white.opacity(0.35))
                    .frame(width: 54, height: 4)
                    .padding(.bottom, 8)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var frontCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.22, green: 0.42, blue: 0.82),
                            Color(red: 0.34, green: 0.30, blue: 0.72)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 118, height: 76)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
                )
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("VISA")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundColor(.white.opacity(0.92))
                    Spacer()
                    Circle()
                        .fill(Color.white.opacity(0.35))
                        .frame(width: 12, height: 12)
                    Circle()
                        .fill(Color.white.opacity(0.55))
                        .frame(width: 12, height: 12)
                        .offset(x: -6)
                }
                Spacer()
                Text(guide.cardName)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.95))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(10)
            .frame(width: 118, height: 76, alignment: .leading)
        }
        .overlay(alignment: .topTrailing) {
            ZStack {
                Circle()
                    .fill(JellyPalette.ok)
                    .frame(width: 22, height: 22)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundColor(.white)
            }
            .scaleEffect(swipe ? 1 : 0.5)
            .opacity(swipe ? 1 : 0.35)
            .offset(x: 7, y: -7)
        }
        .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 5)
        .animation(.easeInOut(duration: 1.5), value: swipe)
    }

    private var swipeHint: some View {
        VStack(spacing: 3) {
            Image(systemName: "arrow.up")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(.white)
                .offset(y: arrow ? -3 : 3)
            Text(loc.t("wallet_guide_swipe"))
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.85))
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.10), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        .opacity(swipe ? 1 : 0.7)
        .animation(.easeInOut(duration: 1.0), value: arrow)
        .animation(.easeInOut(duration: 1.5), value: swipe)
    }

    // MARK: - Right and wrong legend

    private var legend: some View {
        VStack(spacing: 8) {
            legendRow(
                icon: "checkmark.circle.fill",
                color: JellyPalette.ok,
                text: loc.t("wallet_guide_do")
            )
            legendRow(
                icon: "xmark.circle.fill",
                color: JellyPalette.error,
                text: loc.t("wallet_guide_dont")
            )
        }
        .frame(maxWidth: 420)
    }

    private func legendRow(icon: String, color: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(color)
                .scaleEffect(color == JellyPalette.error && wrong ? 1.08 : 1)
                .animation(.easeInOut(duration: 1.2), value: wrong)
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.86))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(color.opacity(0.35), lineWidth: 1)
        )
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
