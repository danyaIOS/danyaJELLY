//
//  SubscriptionGateView.swift
//  Jelly
//
//  First-launch screen asking to subscribe to the @jellyios Telegram channel.
//

import SwiftUI

struct SubscriptionGateView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var subscription: SubscriptionManager

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                Spacer(minLength: 24)
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(JellyPalette.buttonGradient)
                            .frame(width: 64, height: 64)
                            .shadow(color: Color.black.opacity(0.5), radius: 14, x: 0, y: 8)
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.black)
                    }
                    Text(loc.t("subscribe_title"))
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                    Text(loc.t("subscribe_subtitle"))
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(JellyPalette.brightGray)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        subscription.openChannel()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "paperplane.fill")
                            Text(loc.t("subscribe_button"))
                        }
                    }
                    .buttonStyle(JellyPrimaryButtonStyle())
                    Button {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                            subscription.confirmSubscription()
                        }
                    } label: {
                        Text(loc.t("subscribe_confirm"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellySecondaryButtonStyle())
                    .disabled(!subscription.openedTelegram)
                    .opacity(subscription.openedTelegram ? 1 : 0.5)
                    Text(loc.t("subscribe_hint"))
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundColor(JellyPalette.gray)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(22)
                .jellyGlass(cornerRadius: 30)
                .padding(.horizontal, 18)
                Spacer(minLength: 24)
            }
        }
        .preferredColorScheme(.dark)
    }
}
