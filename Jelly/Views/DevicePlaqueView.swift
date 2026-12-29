//
//  DevicePlaqueView.swift
//  Jelly
//
//  Hero plaque on the Home screen: shows the current iPhone drawn as a vector
//  back panel in its real finish color, its model name, iOS version, color,
//  and the hotd0g engine range. Tap expands screen size and release year.
//

import SwiftUI
import UIKit

struct DevicePlaqueView: View {
    @EnvironmentObject private var loc: Localizer
    let device: DeviceIdentity

    @State private var expanded = false
    @State private var glow = false
    @State private var shimmer = false
    @State private var floating = false

    private var finishHex: UInt32 { device.finishHex ?? 0x2E3641 }
    private var finishColor: Color { Color(jellyHex: finishHex) }
    private var hasSpecs: Bool { device.screen != nil || device.year != nil }
    private var motionAllowed: Bool {
        !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    private var lensCount: Int {
        let name = device.modelName
        if name.contains("Pro") { return 3 }
        if name.contains("SE") || name.contains("16e") { return 1 }
        if let year = device.year {
            if year <= 2017 { return 1 }
            return 2
        }
        return 2
    }

    private var colorText: String {
        let label = loc.t("device_color_label")
        if let finish = device.finishName, !finish.isEmpty {
            return "\(label): \(finish)"
        }
        return "\(label): —"
    }

    var body: some View {
        Button {
            toggleSpecs()
        } label: {
            plaqueContent
        }
        .buttonStyle(JellyPressableStyle(scale: 0.985, hapticOnPress: false))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .onAppear { startAnimations() }
    }

    // MARK: - Content

    private var plaqueContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                PhoneBackArt(hex: finishHex, lensCount: lensCount)
                    .shadow(color: finishColor.opacity(0.55), radius: 12, x: 0, y: 8)
                    .scaleEffect(floating ? 1.02 : 1)
                    .rotationEffect(.degrees(floating ? 2.4 : -2.4))
                    .offset(y: floating ? -4 : 3)
                    .animation(
                        motionAllowed
                            ? .easeInOut(duration: 4.2).repeatForever(autoreverses: true)
                            : nil,
                        value: floating
                    )

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(finishColor)
                            .frame(width: 6, height: 6)
                            .shadow(color: finishColor.opacity(0.95), radius: 4)
                        Text(loc.t("device").uppercased())
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .kerning(1.4)
                            .foregroundColor(.white.opacity(0.55))
                    }

                    Text(device.modelName)
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)

                    Text("iOS \(device.osVersion)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.78))

                    HStack(spacing: 7) {
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(jellyHex: mixHex(finishHex, 0xFFFFFF, 0.3)),
                                        finishColor,
                                        Color(jellyHex: mixHex(finishHex, 0x000000, 0.35))
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 15, height: 15)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
                            )
                            .shadow(color: finishColor.opacity(0.6), radius: 5, x: 0, y: 2)
                        Text(colorText)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.85))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    enginePill
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if hasSpecs {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(.white.opacity(0.6))
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: expanded)
                }
            }

            if expanded && hasSpecs {
                specsRow
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }
        }
        .padding(18)
        .background(plaqueBackground)
        .overlay(plaqueBorder)
        .overlay(shimmerLayer)
    }

    private var enginePill: some View {
        HStack(spacing: 5) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 9, weight: .heavy))
            Text(loc.t("device_engine_range"))
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundColor(.white.opacity(0.88))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.08), in: Capsule())
        .overlay(Capsule().strokeBorder(finishColor.opacity(0.55), lineWidth: 1))
        .padding(.top, 1)
    }

    private var specsRow: some View {
        HStack(spacing: 10) {
            if let screen = device.screen {
                specTile(
                    icon: "rectangle.portrait",
                    label: loc.t("device_screen_label"),
                    value: String(format: "%.1f″", screen)
                )
            }
            if let year = device.year {
                specTile(
                    icon: "calendar",
                    label: loc.t("device_year_label"),
                    value: String(year)
                )
            }
        }
    }

    private func specTile(icon: String, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                Text(label)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundColor(.white.opacity(0.55))
            Text(value)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: - Surface

    private var plaqueBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.135, green: 0.135, blue: 0.148),
                            Color(red: 0.055, green: 0.055, blue: 0.065)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [finishColor.opacity(glow ? 0.34 : 0.16), Color.clear],
                        center: .topTrailing,
                        startRadius: 0,
                        endRadius: 240
                    )
                )
                .animation(
                    motionAllowed
                        ? .easeInOut(duration: 2.8).repeatForever(autoreverses: true)
                        : nil,
                    value: glow
                )
        }
        .shadow(color: finishColor.opacity(glow ? 0.36 : 0.14), radius: glow ? 22 : 12, x: 0, y: 8)
        .shadow(color: Color.black.opacity(0.45), radius: 14, x: 0, y: 8)
    }

    private var plaqueBorder: some View {
        RoundedRectangle(cornerRadius: 30, style: .continuous)
            .strokeBorder(
                LinearGradient(
                    colors: [
                        finishColor.opacity(0.9),
                        Color.white.opacity(0.16),
                        finishColor.opacity(0.38)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.5
            )
            .allowsHitTesting(false)
    }

    private var shimmerLayer: some View {
        GeometryReader { geo in
            let w = geo.size.width
            LinearGradient(
                colors: [Color.clear, Color.white.opacity(0.11), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(width: 68, height: geo.size.height * 1.6)
            .rotationEffect(.degrees(18))
            .offset(x: shimmer ? w + 90 : -110, y: -geo.size.height * 0.3)
            .animation(
                motionAllowed
                    ? .easeInOut(duration: 2.6).repeatForever(autoreverses: false)
                    : nil,
                value: shimmer
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .allowsHitTesting(false)
    }

    // MARK: - Behaviour

    private var accessibilityText: String {
        var parts = [device.modelName, "iOS \(device.osVersion)"]
        if let finish = device.finishName, !finish.isEmpty {
            parts.append("\(loc.t("device_color_label")): \(finish)")
        }
        if let screen = device.screen {
            parts.append("\(loc.t("device_screen_label")): \(String(format: "%.1f", screen))")
        }
        if let year = device.year {
            parts.append("\(loc.t("device_year_label")): \(year)")
        }
        return parts.joined(separator: ", ")
    }

    private func toggleSpecs() {
        guard hasSpecs else { return }
        JellyHaptics.selection()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) {
            expanded.toggle()
        }
    }

    private func startAnimations() {
        guard motionAllowed else { return }
        withAnimation(.easeInOut(duration: 4.2).repeatForever(autoreverses: true)) {
            floating = true
        }
        withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
            glow = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            shimmer = true
        }
    }
}

// MARK: - Vector iPhone back

private struct PhoneBackArt: View {
    let hex: UInt32
    let lensCount: Int

    var body: some View {
        let w: CGFloat = 54
        let h: CGFloat = 108
        let module: CGFloat = 28
        let lighter = Color(jellyHex: mixHex(hex, 0xFFFFFF, 0.26))
        let darker = Color(jellyHex: mixHex(hex, 0x000000, 0.42))

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [lighter, Color(jellyHex: hex), darker],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: w, height: h)

            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.30), Color.clear, Color.white.opacity(0.07)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: w, height: h)

            cameraModule(module: module)
                .offset(x: 4.5, y: 4.5)

            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.white.opacity(0.30), lineWidth: 0.8)
                .frame(width: w, height: h)
        }
        .frame(width: w, height: h)
    }

    private func cameraModule(module: CGFloat) -> some View {
        let radius = module * 0.3
        return ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(jellyHex: mixHex(hex, 0xFFFFFF, 0.16)),
                            Color(jellyHex: mixHex(hex, 0x000000, 0.5))
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color.black.opacity(0.3), lineWidth: 0.8)

            lens(markedAt: lensCenters(module: module))
        }
        .frame(width: module, height: module)
    }

    @ViewBuilder
    private func lens(markedAt centers: [(CGFloat, CGFloat, CGFloat)]) -> some View {
        ForEach(0..<centers.count, id: \.self) { index in
            let entry = centers[index]
            let cx = entry.0
            let cy = entry.1
            let d = entry.2
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(white: 0.28), Color.black.opacity(0.95)],
                            center: .center,
                            startRadius: 0.5,
                            endRadius: d * 0.55
                        )
                    )
                Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.6)
                Circle()
                    .fill(Color.white.opacity(0.22))
                    .frame(width: d * 0.24, height: d * 0.24)
                    .offset(x: -d * 0.16, y: -d * 0.16)
            }
            .frame(width: d, height: d)
            .position(x: cx, y: cy)
        }
    }

    private func lensCenters(module: CGFloat) -> [(CGFloat, CGFloat, CGFloat)] {
        switch lensCount {
        case 3:
            let d = module * 0.27
            return [
                (module * 0.29, module * 0.29, d),
                (module * 0.29, module * 0.71, d),
                (module * 0.71, module * 0.50, d)
            ]
        case 2:
            let d = module * 0.35
            return [
                (module * 0.31, module * 0.31, d),
                (module * 0.69, module * 0.69, d)
            ]
        default:
            let d = module * 0.44
            return [(module * 0.5, module * 0.5, d)]
        }
    }
}

// MARK: - Color mixing

private func mixHex(_ hex: UInt32, _ target: UInt32, _ amount: Double) -> UInt32 {
    func channel(_ value: UInt32, _ shift: UInt32) -> Double {
        Double((value >> shift) & 0xFF)
    }
    let r = channel(hex, 16) + (channel(target, 16) - channel(hex, 16)) * amount
    let g = channel(hex, 8) + (channel(target, 8) - channel(hex, 8)) * amount
    let b = channel(hex, 0) + (channel(target, 0) - channel(hex, 0)) * amount
    let ri = UInt32(min(255, max(0, r)))
    let gi = UInt32(min(255, max(0, g)))
    let bi = UInt32(min(255, max(0, b)))
    return (ri << 16) | (gi << 8) | bi
}
