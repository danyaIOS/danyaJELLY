//
//  SubscriptionGateView.swift
//  Jelly
//
//  First-launch screen: open the @jellyios Telegram channel, then the app
//  unlocks on its own after 1.5 seconds.
//

import SwiftUI

struct SubscriptionGateView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var subscription: SubscriptionManager

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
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

                    if subscription.openedTelegram {
                        HStack(spacing: 8) {
                            ProgressView().tint(JellyPalette.lightGray)
                            Text(loc.t("subscribe_waiting"))
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundColor(JellyPalette.brightGray)
                        }
                        .padding(.top, 2)
                    } else {
                        Text(loc.t("subscribe_hint"))
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundColor(JellyPalette.gray)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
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
