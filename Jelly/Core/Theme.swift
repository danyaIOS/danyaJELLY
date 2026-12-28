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

struct JellyBackground: View {
    @State private var animate = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                LinearGradient(
                    colors: [
                        JellyPalette.black,
                        Color(red: 0.07, green: 0.07, blue: 0.08),
                        JellyPalette.black
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: w * 1.15, height: w * 1.15)
                    .blur(radius: 95)
                    .offset(x: animate ? -w * 0.28 : -w * 0.05, y: animate ? -h * 0.28 : -h * 0.36)
                Circle()
                    .fill(JellyPalette.brightGray.opacity(0.10))
                    .frame(width: w * 1.0, height: w * 1.0)
                    .blur(radius: 100)
                    .offset(x: animate ? w * 0.30 : w * 0.12, y: animate ? -h * 0.12 : -h * 0.02)
                Circle()
                    .fill(JellyPalette.gray.opacity(0.14))
                    .frame(width: w * 1.1, height: w * 1.1)
                    .blur(radius: 105)
                    .offset(x: animate ? -w * 0.24 : w * 0.18, y: animate ? h * 0.26 : h * 0.34)

                jellySheet(
                    width: w * 1.35,
                    height: h * 0.46,
                    top: Color.white.opacity(0.10),
                    bottom: JellyPalette.gray.opacity(0.14),
                    rotation: -16,
                    highlightOffset: CGSize(width: -w * 0.22, height: -h * 0.12)
                )
                .offset(x: animate ? -w * 0.10 : w * 0.06, y: animate ? h * 0.18 : h * 0.23)

                jellySheet(
                    width: w * 1.25,
                    height: h * 0.44,
                    top: JellyPalette.brightGray.opacity(0.10),
                    bottom: JellyPalette.darkGray.opacity(0.45),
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
                            colors: [Color.white.opacity(0.20), Color.white.opacity(0.03)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            )
            .overlay(
                Capsule()
                    .fill(Color.white.opacity(0.10))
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
            .fill(Color.white.opacity(0.03))
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            .overlay(
                Circle()
                    .fill(Color.white.opacity(0.22))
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

    @ViewBuilder
    func jellySheetSmallDetent(height: CGFloat = 240) -> some View {
        if #available(iOS 16.0, *) {
            self.presentationDetents([.height(height)]).presentationDragIndicator(.visible)
        } else {
            self
        }
    }

    /// Applies the Jelly glass surface: Liquid Glass on iOS 26+, ultra-thin material below.
    @ViewBuilder
    func jellyGlass(cornerRadius: CGFloat = 28, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(
                .regular.tint(tint ?? JellyPalette.darkGray.opacity(0.35)).interactive(),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        } else {
            self
                .background(
                    .ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
                .background(
                    JellyPalette.darkGray.opacity(0.55),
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
                .shadow(color: Color.black.opacity(0.45), radius: 18, x: 0, y: 10)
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
    var colors: [Color] = [JellyPalette.white, JellyPalette.lightGray]

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundColor(.black)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.45), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.5), radius: 12, x: 0, y: 6)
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
            .background(
                JellyPalette.darkGray.opacity(configuration.isPressed ? 0.95 : 0.78),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(JellyPalette.gray.opacity(0.55), lineWidth: 1))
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

    var body: some View {
        Text(text)
            .font(.system(size: 36, weight: .black, design: .rounded))
            .foregroundStyle(
                LinearGradient(
                    colors: [Color.white, JellyPalette.lightGray, JellyPalette.gray],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .shadow(color: Color.black.opacity(0.6), radius: 14, x: 0, y: 6)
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
