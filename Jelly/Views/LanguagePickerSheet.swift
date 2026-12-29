//
//  LanguagePickerSheet.swift
//  Jelly
//
//  Small scrollable language list opened from the Settings "Choose" button.
//

import SwiftUI

struct LanguagePickerSheet: View {
    @EnvironmentObject private var loc: Localizer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            JellyPalette.black.ignoresSafeArea()
            VStack(spacing: 8) {
                Text(loc.t("language_picker_title"))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.top, 14)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 8) {
                        ForEach(AppLanguage.allCases) { language in
                            Button {
                                select(language)
                            } label: {
                                HStack(spacing: 10) {
                                    Text(language.nativeName)
                                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                                        .foregroundColor(.white)
                                    Spacer()
                                    if loc.language == language {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 18, weight: .semibold))
                                            .foregroundColor(.white)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .background(
                                    JellyPalette.darkGray.opacity(loc.language == language ? 0.95 : 0.6),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(
                                            loc.language == language
                                                ? JellyPalette.brightGray.opacity(0.6)
                                                : JellyPalette.gray.opacity(0.3),
                                            lineWidth: 1
                                        )
                                )
                            }
                            .buttonStyle(JellyPressableStyle(scale: 0.97, hapticOnPress: false))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 16)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func select(_ language: AppLanguage) {
        JellyHaptics.selection()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
            loc.language = language
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            dismiss()
        }
    }
}
