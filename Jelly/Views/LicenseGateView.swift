//
//  LicenseGateView.swift
//  Jelly
//
//  Apple-style activation window shown on launch when no valid key is stored.
//

import SwiftUI
import UIKit

struct LicenseGateView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var license: LicenseManager
    @State private var keyText = ""
    @State private var copied = false
    @FocusState private var fieldFocused: Bool

    private var deviceCode: String { JellyKeys.currentDeviceCode() }

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(spacing: 0) {
                Spacer(minLength: 24)
                VStack(spacing: 18) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(JellyPalette.buttonGradient)
                                .frame(width: 46, height: 46)
                                .shadow(color: JellyPalette.sky.opacity(0.5), radius: 12, x: 0, y: 6)
                            Image(systemName: "drop.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(loc.t("license_gate_title"))
                                .font(.system(size: 24, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                            Text(loc.t("license_gate_subtitle"))
                                .font(.system(size: 13.5, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.72))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }

                    if license.status == .expired {
                        HStack(spacing: 8) {
                            Image(systemName: "clock.badge.exclamationmark.fill")
                            Text(loc.t("license_expired_gate"))
                                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .foregroundColor(Color(red: 1.0, green: 0.80, blue: 0.60))
                        .padding(10)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        TextField(loc.t("license_gate_field"), text: $keyText)
                            .font(.system(size: 16, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white)
                            .textInputAutocapitalization(.characters)
                            .disableAutocorrection(true)
                            .focused($fieldFocused)
                            .submitLabel(.done)
                            .onSubmit(activate)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 13)
                            .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                            )

                        if let errorKey = license.lastErrorKey {
                            Text(loc.t(errorKey))
                                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                .foregroundColor(Color(red: 1.0, green: 0.72, blue: 0.55))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Button(action: activate) {
                        Text(loc.t("license_gate_button"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyPrimaryButtonStyle())
                    .disabled(keyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .opacity(keyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)

                    if license.isActive {
                        Button {
                            license.dismissPrompt()
                        } label: {
                            Text(loc.t("license_gate_cancel"))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(JellySecondaryButtonStyle())
                    }

                    VStack(spacing: 6) {
                        HStack(spacing: 8) {
                            Text(loc.f("license_gate_device", deviceCode))
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.85))
                            Button {
                                UIPasteboard.general.string = deviceCode
                                copied = true
                            } label: {
                                Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(JellyPalette.cyan)
                            }
                            .buttonStyle(.plain)
                        }
                        Text(loc.t("license_gate_device_hint"))
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 2)
                }
                .padding(22)
                .jellyGlass(cornerRadius: 30)
                .padding(.horizontal, 18)
                Spacer(minLength: 24)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func activate() {
        let trimmed = keyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        fieldFocused = false
        _ = license.redeem(trimmed)
    }
}
