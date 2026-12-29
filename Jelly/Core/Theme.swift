//
//  Theme.swift
//  Jelly
//
//  Monochrome dark design system: black, white, gray, dark gray, bright gray.
//  Native Liquid Glass on iOS 26+, material fallback for iOS 15–25.
//

import SwiftUI
import UIKit

enum JellyPalette {
    static let black = Color(red: 0.03, green: 0.03, blue: 0.035)
    static let darkGray = Color(red: 0.11, green: 0.11, blue: 0.12)
    static let gray = Color(red: 0.36, green: 0.36, blue: 0.38)
    static let brightGray = Color(red: 0.62, green: 0.62, blue: 0.65)
    static let lightGray = Color(red: 0.82, green: 0.82, blue: 0.84)
    static let white = Color.white
    static let ok = Color(red: 0.24, green: 0.82, blue: 0.45)
    static let error = Color(red: 0.96, green: 0.36, blue: 0.36)

    static let gradient = LinearGradient(
        colors: [white, brightGray, gray],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let buttonGradient = LinearGradient(
        colors: [lightGray, brightGray],
        startPoint: .leading,
        endPoint: .trailing
    )
    static let subtleGradient = LinearGradient(
        colors: [darkGray, Color(red: 0.07, green: 0.07, blue: 0.08)],
        startPoint: .top,
        endPoint: .bottom
    )
}

/// Restrained accent set for the business-like redesign: muted tones used
/// sparingly on icons and small highlights, never on large surfaces.
enum JellyAccent {
    enum Tone {
        case blue
        case indigo
        case plum
        case teal
        case amber
        case red
        case slate

        var color: Color {
            switch self {
            case .blue: return JellyAccent.blue
            case .indigo: return JellyAccent.indigo
            case .plum: return JellyAccent.plum
            case .teal: return JellyAccent.teal
            case .amber: return JellyAccent.amber
            case .red: return JellyAccent.red
            case .slate: return JellyAccent.slate
            }
        }
    }

    static let blue = Color(red: 0.16, green: 0.30, blue: 0.58)
    static let indigo = Color(red: 0.26, green: 0.26, blue: 0.54)
    static let plum = Color(red: 0.40, green: 0.22, blue: 0.48)
    static let teal = Color(red: 0.10, green: 0.36, blue: 0.38)
    static let amber = Color(red: 0.48, green: 0.34, blue: 0.14)
    static let red = Color(red: 0.46, green: 0.18, blue: 0.20)
    static let slate = Color(red: 0.24, green: 0.28, blue: 0.36)

    /// Saturated tones reserved for primary action buttons.
    static let actionBlue = Color(red: 0.20, green: 0.44, blue: 0.96)
    static let actionIndigo = Color(red: 0.46, green: 0.30, blue: 0.92)
    static var actionPair: [Color] { [actionBlue, actionIndigo] }

    static func pair(_ tone: Tone) -> [Color] {
        [tone.color, tone.color.opacity(0.68)]
    }
}

struct JellyBackground: View {
    /// Animated only where it is the main screen backdrop: full-screen sheets and
    /// Settings use the static variant so Liquid Glass cards stop re-blurring every frame.
    var animated: Bool = true
    @State private var animate = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                LinearGradient(
                    colors: [
                        JellyPalette.black,
                        Color(red: 0.075, green: 0.075, blue: 0.085),
                        JellyPalette.black
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Lightweight radial glows (no blur passes, cheap to animate).
                Rectangle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.10), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: w * 0.7
                        )
                    )
                    .frame(width: w * 1.5, height: w * 1.5)
                    .offset(x: animate ? -w * 0.30 : -w * 0.06, y: animate ? -h * 0.30 : -h * 0.38)
                Rectangle()
                    .fill(
                        RadialGradient(
                            colors: [JellyPalette.brightGray.opacity(0.14), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: w * 0.62
                        )
                    )
                    .frame(width: w * 1.4, height: w * 1.4)
                    .offset(x: animate ? w * 0.30 : w * 0.14, y: animate ? -h * 0.12 : -h * 0.02)
                Rectangle()
                    .fill(
                        RadialGradient(
                            colors: [JellyPalette.gray.opacity(0.26), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: w * 0.7
                        )
                    )
                    .frame(width: w * 1.5, height: w * 1.5)
                    .offset(x: animate ? -w * 0.26 : w * 0.18, y: animate ? h * 0.28 : h * 0.38)

                jellySheet(
                    width: w * 1.3,
                    height: h * 0.46,
                    top: Color.white.opacity(0.10),
                    bottom: JellyPalette.gray.opacity(0.14),
                    rotation: -16,
                    highlightOffset: CGSize(width: -w * 0.20, height: -h * 0.12)
                )
                .offset(x: animate ? -w * 0.12 : w * 0.08, y: animate ? h * 0.20 : h * 0.26)

                jellySheet(
                    width: w * 1.2,
                    height: h * 0.44,
                    top: JellyPalette.brightGray.opacity(0.12),
                    bottom: JellyPalette.darkGray.opacity(0.4),
                    rotation: 14,
                    highlightOffset: CGSize(width: w * 0.18, height: -h * 0.10)
                )
                .offset(x: animate ? w * 0.14 : -w * 0.08, y: animate ? -h * 0.30 : -h * 0.24)

                ForEach(0..<9, id: \.self) { index in
                    bubble(index: index, width: w, height: h)
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .ignoresSafeArea()
        .onAppear {
            guard animated,
                  !UIAccessibility.isReduceMotionEnabled,
                  !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
            withAnimation(.easeInOut(duration: 7.5).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }

    private func jellySheet(
        width: CGFloat,
        height: CGFloat,
        top: Color,
        bottom: Color,
        rotation: Double,
        highlightOffset: CGSize
    ) -> some View {
        let radius = min(width, height) * 0.42
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [top, bottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: width, height: height)
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.20), Color.white.opacity(0.03)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            )
            .overlay(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.16), Color.white.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: width * 0.34, height: height * 0.12)
                    .offset(highlightOffset)
            )
            .rotationEffect(.degrees(rotation))
    }

    private func bubble(index: Int, width: CGFloat, height: CGFloat) -> some View {
        let seed = Double(index) * 1.618
        let x = CGFloat((sin(seed * 2.3) + 1) / 2) * width
        let y = CGFloat((cos(seed * 1.7) + 1) / 2) * height
        let size = CGFloat(8 + (index * 7) % 18)
        return Circle()
            .fill(Color.white.opacity(0.035))
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.17), lineWidth: 1))
            .overlay(
                Circle()
                    .fill(Color.white.opacity(0.24))
                    .frame(width: size * 0.28, height: size * 0.28)
                    .offset(x: -size * 0.18, y: -size * 0.18)
            )
            // Static placement; motion is a transform-only offset so no layout runs per frame.
            .position(x: x, y: y)
            .offset(y: animate ? CGFloat(-30 - (index % 3) * 12) : 14)
            .animation(
                animated
                    ? .easeInOut(duration: 4.4 + Double(index % 3) * 0.9)
                        .repeatForever(autoreverses: true)
                        .delay(Double(index % 4) * 0.2)
                    : nil,
                value: animate
            )
    }
}

struct JellyReveal: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 14)
            .onAppear {
                guard !UIAccessibility.isReduceMotionEnabled else {
                    shown = true
                    return
                }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.86).delay(0.03)) {
                    shown = true
                }
            }
    }
}

extension View {
    func jellyReveal() -> some View {
        modifier(JellyReveal())
    }

    @ViewBuilder
    func jellySheetDetents() -> some View {
        if #available(iOS 16.0, *) {
            self.presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        } else {
            self
        }
    }

    @ViewBuilder
    func jellySheetSmallDetent(height: CGFloat = 240) -> some View {
        if #available(iOS 16.0, *) {
            self.presentationDetents([.height(height)]).presentationDragIndicator(.visible)
        } else {
            self
        }
    }

    @ViewBuilder
    func jellySheetLarge() -> some View {
        if #available(iOS 16.0, *) {
            self.presentationDetents([.large]).presentationDragIndicator(.visible)
        } else {
            self
        }
    }

    /// Applies the Jelly glass surface: Liquid Glass on iOS 26+, cheap solid gradient below.
    @ViewBuilder
    func jellyGlass(cornerRadius: CGFloat = 28, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(
                .regular.tint(tint ?? JellyPalette.darkGray.opacity(0.35)),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        } else {
            self
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 0.13, green: 0.13, blue: 0.14).opacity(0.94),
                            Color(red: 0.07, green: 0.07, blue: 0.08).opacity(0.94)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.22), Color.white.opacity(0.04)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: Color.black.opacity(0.45), radius: 16, x: 0, y: 10)
        }
    }
}

struct GlassCard<Content: View>: View {
    private let tint: Color?
    private let padding: CGFloat
    private let content: () -> Content

    init(tint: Color? = nil, padding: CGFloat = 18, @ViewBuilder content: @escaping () -> Content) {
        self.tint = tint
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .jellyGlass(cornerRadius: 24, tint: tint)
    }
}

struct JellyPrimaryButtonStyle: ButtonStyle {
    var colors: [Color] = [JellyPalette.white, JellyPalette.lightGray]
    var textColor: Color = .black

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(textColor)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(textColor == .black ? 0.45 : 0.35), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.5), radius: 12, x: 0, y: 6)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.62), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { JellyHaptics.tap() }
            }
    }
}

struct JellySecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(.white)
            .padding(.vertical, 11)
            .padding(.horizontal, 16)
            .background(
                JellyPalette.darkGray.opacity(configuration.isPressed ? 0.95 : 0.78),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(JellyPalette.gray.opacity(0.55), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.62), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { JellyHaptics.soft() }
            }
    }
}

/// For plain buttons that draw their own background (tiles, pill buttons,
/// close icons): adds the shared press spring and a light haptic.
struct JellyPressableStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    var hapticOnPress: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.62), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed && hapticOnPress { JellyHaptics.tap() }
            }
    }
}

struct StatusPill: View {
    let text: String
    let color: Color
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let icon {
                Image(systemName: icon).font(.system(size: 11, weight: .bold))
            }
            Text(text)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundColor(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.14), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.45), lineWidth: 1))
    }
}

struct JellySectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 20, weight: .heavy, design: .rounded))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GradientTitle: View {
    let text: String
    @State private var sweep = false

    private var titleFont: Font {
        .system(size: 36, weight: .black, design: .rounded)
    }

    var body: some View {
        Text(text)
            .font(titleFont)
            .foregroundStyle(
                LinearGradient(
                    colors: [Color.white, JellyPalette.lightGray, JellyPalette.brightGray],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay {
                if !UIAccessibility.isReduceMotionEnabled {
                    GeometryReader { geo in
                        let w = max(geo.size.width, 1)
                        let h = max(geo.size.height, 1)
                        LinearGradient(
                            colors: [
                                Color.clear,
                                Color.white.opacity(0.85),
                                Color(white: 0.72, opacity: 0.95),
                                Color(white: 0.86, opacity: 0.85),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: max(w * 0.72, 46), height: h * 2)
                        .rotationEffect(.degrees(16))
                        .offset(x: sweep ? w * 1.25 : -w * 1.15, y: -h * 0.5)
                        .animation(.linear(duration: 3.2).repeatForever(autoreverses: false), value: sweep)
                    }
                    .mask(
                        GeometryReader { geo in
                            Text(text)
                                .font(titleFont)
                                .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
                        }
                    )
                    .allowsHitTesting(false)
                }
            }
            .shadow(color: Color.black.opacity(0.6), radius: 14, x: 0, y: 6)
            .onAppear {
                guard !UIAccessibility.isReduceMotionEnabled else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    sweep = true
                }
            }
    }
}

extension DateFormatter {
    static let jellyMedium: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}
