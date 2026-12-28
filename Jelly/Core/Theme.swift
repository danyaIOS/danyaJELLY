//
//  Theme.swift
//  Jelly
//
//  Bright liquid-glass design system. Native Liquid Glass on iOS 26+,
//  with a material fallback for iOS 15–25.
//

import SwiftUI
import UIKit

enum JellyPalette {
    static let sky = Color(red: 0.25, green: 0.62, blue: 1.00)
    static let cyan = Color(red: 0.16, green: 0.86, blue: 1.00)
    static let violet = Color(red: 0.55, green: 0.36, blue: 1.00)
    static let deep = Color(red: 0.05, green: 0.03, blue: 0.20)

    static let gradient = LinearGradient(
        colors: [cyan, sky, violet],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let buttonGradient = LinearGradient(
        colors: [sky, violet, cyan],
        startPoint: .leading,
        endPoint: .trailing
    )
}

struct JellyBackground: View {
    @State private var animate = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.02, green: 0.03, blue: 0.16),
                        Color(red: 0.05, green: 0.09, blue: 0.34),
                        Color(red: 0.09, green: 0.05, blue: 0.30)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Soft jelly glow layers filling the full 9:16 screen.
                Circle()
                    .fill(JellyPalette.sky.opacity(0.42))
                    .frame(width: w * 1.15, height: w * 1.15)
                    .blur(radius: 90)
                    .offset(x: animate ? -w * 0.28 : -w * 0.05, y: animate ? -h * 0.28 : -h * 0.36)
                Circle()
                    .fill(JellyPalette.violet.opacity(0.48))
                    .frame(width: w * 1.0, height: w * 1.0)
                    .blur(radius: 95)
                    .offset(x: animate ? w * 0.30 : w * 0.12, y: animate ? -h * 0.12 : -h * 0.02)
                Circle()
                    .fill(JellyPalette.cyan.opacity(0.34))
                    .frame(width: w * 1.1, height: w * 1.1)
                    .blur(radius: 100)
                    .offset(x: animate ? -w * 0.24 : w * 0.18, y: animate ? h * 0.26 : h * 0.34)

                // Glossy jelly sheets across the whole background.
                jellySheet(
                    width: w * 1.35,
                    height: h * 0.46,
                    top: Color(red: 0.35, green: 0.85, blue: 1.0).opacity(0.34),
                    bottom: JellyPalette.violet.opacity(0.22),
                    rotation: -16,
                    highlightOffset: CGSize(width: -w * 0.22, height: -h * 0.12)
                )
                .offset(x: animate ? -w * 0.10 : w * 0.06, y: animate ? h * 0.18 : h * 0.23)

                jellySheet(
                    width: w * 1.25,
                    height: h * 0.44,
                    top: JellyPalette.sky.opacity(0.30),
                    bottom: Color(red: 0.10, green: 0.06, blue: 0.42).opacity(0.38),
                    rotation: 14,
                    highlightOffset: CGSize(width: w * 0.20, height: -h * 0.10)
                )
                .offset(x: animate ? w * 0.12 : -w * 0.06, y: animate ? -h * 0.28 : -h * 0.22)

                ForEach(0..<10, id: \.self) { index in
                    bubble(index: index, width: w, height: h)
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .ignoresSafeArea()
        .onAppear {
            guard !UIAccessibility.isReduceMotionEnabled else { return }
            withAnimation(.easeInOut(duration: 11).repeatForever(autoreverses: true)) {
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
                            colors: [Color.white.opacity(0.42), Color.white.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            )
            .overlay(
                Capsule()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: width * 0.34, height: height * 0.12)
                    .blur(radius: 7)
                    .offset(highlightOffset)
            )
            .rotationEffect(.degrees(rotation))
            .blur(radius: 2)
    }

    private func bubble(index: Int, width: CGFloat, height: CGFloat) -> some View {
        let seed = Double(index) * 1.618
        let x = CGFloat((sin(seed * 2.3) + 1) / 2) * width
        let y = CGFloat((cos(seed * 1.7) + 1) / 2) * height
        let size = CGFloat(8 + (index * 7) % 18)
        return Circle()
            .fill(Color.white.opacity(0.05))
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
            .overlay(
                Circle()
                    .fill(Color.white.opacity(0.30))
                    .frame(width: size * 0.28, height: size * 0.28)
                    .offset(x: -size * 0.18, y: -size * 0.18)
            )
            .position(x: x, y: y + (animate ? CGFloat(-22 - (index % 3) * 10) : 12))
            .animation(
                .easeInOut(duration: 7 + Double(index % 4))
                    .repeatForever(autoreverses: true)
                    .delay(Double(index) * 0.25),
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
}

extension View {
    /// Applies the Jelly glass surface: Liquid Glass on iOS 26+, ultra-thin material below.
    @ViewBuilder
    func jellyGlass(cornerRadius: CGFloat = 28, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(
                .regular.tint(tint).interactive(),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        } else {
            self
                .background(
                    .ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
                .background(
                    Color.white.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.6), Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: Color.black.opacity(0.28), radius: 20, x: 0, y: 12)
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
            .jellyGlass(cornerRadius: 30, tint: tint)
    }
}

struct JellyPrimaryButtonStyle: ButtonStyle {
    var colors: [Color] = [JellyPalette.sky, JellyPalette.violet, JellyPalette.cyan]

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            .shadow(color: (colors.first ?? .clear).opacity(0.45), radius: 14, x: 0, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct JellySecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .padding(.vertical, 11)
            .padding(.horizontal, 16)
            .background(Color.white.opacity(configuration.isPressed ? 0.22 : 0.12), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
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
        .background(color.opacity(0.18), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.5), lineWidth: 1))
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

    var body: some View {
        Text(text)
            .font(.system(size: 36, weight: .black, design: .rounded))
            .foregroundStyle(
                LinearGradient(
                    colors: [JellyPalette.cyan, Color.white, JellyPalette.violet],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .shadow(color: JellyPalette.violet.opacity(0.6), radius: 16, x: 0, y: 6)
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
