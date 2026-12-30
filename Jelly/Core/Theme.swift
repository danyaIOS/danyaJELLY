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
    static let black = Color(red: 0.012, green: 0.012, blue: 0.015)
    static let darkGray = Color(red: 0.09, green: 0.09, blue: 0.10)
    static let gray = Color(red: 0.33, green: 0.33, blue: 0.35)
    static let brightGray = Color(red: 0.62, green: 0.62, blue: 0.65)
    static let lightGray = Color(red: 0.86, green: 0.86, blue: 0.88)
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

    /// Monochrome black / dark-light accent shades: no saturated colors, only
    /// charcoal, graphite and silver highlights that sit on the black theme.
    static let blue = Color(white: 0.36)
    static let indigo = Color(white: 0.24)
    static let plum = Color(white: 0.30)
    static let teal = Color(white: 0.40)
    static let amber = Color(white: 0.46)
    static let red = Color(white: 0.20)
    static let slate = Color(white: 0.15)

    /// Graphite action gradient with a bright glass rim (used with white text).
    static let actionBlue = Color(white: 0.30)
    static let actionIndigo = Color(white: 0.12)
    static var actionPair: [Color] { [actionBlue, actionIndigo] }

    static func pair(_ tone: Tone) -> [Color] {
        [tone.color, tone.color.opacity(0.68)]
    }
}

/// Runtime glass capability tiers, so the same surfaces look like Liquid Glass
/// on every supported iOS without recomputing heavy blurs on weak hardware:
/// - `native` (iOS 26+): system Liquid Glass, GPU-batched by the OS.
/// - `frosted` (newer devices): one thin material blur + specular rim.
/// - `light` (older devices, low power, reduce transparency): pre-composed
///   smoked glass gradients — no blur passes at all, 60 fps everywhere.
enum JellyGlassSupport {
    enum Tier {
        case native
        case frosted
        case light
    }

    static let tier: Tier = {
        if #available(iOS 26.0, *) { return .native }
        if UIAccessibility.isReduceTransparencyEnabled { return .light }
        if ProcessInfo.processInfo.isLowPowerModeEnabled { return .light }
        return ProcessInfo.processInfo.physicalMemory >= 2_800_000_000 ? .frosted : .light
    }()

    static var prefersReducedMotion: Bool {
        UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// Ambient icon/background motion switch, evaluated live so changing Low
    /// Power Mode or Reduce Motion takes effect without relaunching.
    static var ambientMotionAllowed: Bool {
        !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// Animated backdrops only where they stay cheap: on iOS 26 the system
    /// glass batches blurring, below that blur-backed cards re-sample the
    /// backdrop every frame, so only newer hardware keeps the motion.
    static var allowsAnimatedBackdrop: Bool {
        if prefersReducedMotion { return false }
        if #available(iOS 26.0, *) { return true }
        if UIAccessibility.isReduceTransparencyEnabled { return false }
        return ProcessInfo.processInfo.physicalMemory >= 5_500_000_000
    }
}

/// The fallback Liquid Glass material used below iOS 26. Layered so it reads
/// as thick glass instead of a flat gray card, with a single composited shadow
/// to keep scrolling smooth.
struct JellyGlassShapeSurface<S: InsettableShape>: View {
    let shape: S
    var tint: Color?
    var castsShadow: Bool = true

    var body: some View {
        let tier = JellyGlassSupport.tier
        ZStack {
            switch tier {
            case .frosted:
                shape.fill(.ultraThinMaterial)
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.10),
                            Color.white.opacity(0.02),
                            Color.black.opacity(0.18)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            case .light, .native:
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color(white: 0.13).opacity(0.92),
                            Color(white: 0.045).opacity(0.95)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
            if let tint {
                shape.fill(tint)
            }
            // Soft liquid sheen pooling in the top-leading corner.
            shape.fill(
                RadialGradient(
                    colors: [
                        Color.white.opacity(tier == .light ? 0.12 : 0.16),
                        Color.white.opacity(0.025),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 0,
                    endRadius: 150
                )
            )
            // Refracting rim: bright edge on the lit side, faint bounce opposite.
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.38),
                        Color.white.opacity(0.08),
                        Color.white.opacity(0.04),
                        Color.white.opacity(0.18)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1
            )
        }
        .compositingGroup()
        .shadow(
            color: Color.black.opacity(castsShadow ? 0.30 : 0),
            radius: castsShadow ? 14 : 0,
            x: 0,
            y: castsShadow ? 8 : 0
        )
    }
}

struct JellyBackground: View {
    /// Active on every screen by default. Motion is driven by a slow periodic
    /// timeline (about 6 fps) rather than repeatForever animations, so glass
    /// cards above it re-sample the backdrop rarely and the phone stays cool.
    var animated: Bool = true

    var body: some View {
        let moving = animated && JellyGlassSupport.ambientMotionAllowed
        TimelineView(.periodic(from: .now, by: moving ? 0.25 : 3600)) { context in
            let phase = moving ? timelinePhase(context.date) : 0
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    LinearGradient(
                        colors: [
                            JellyPalette.black,
                            Color(red: 0.045, green: 0.045, blue: 0.052),
                            JellyPalette.black
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    // Lightweight radial glows (no blur passes).
                    Rectangle()
                        .fill(
                            RadialGradient(
                                colors: [Color.white.opacity(0.10), Color.clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: w * 0.7
                            )
                        )
                        .frame(width: w * 1.35, height: w * 1.35)
                        .offset(
                            x: -w * (0.06 + 0.24 * phase),
                            y: -h * (0.38 - 0.08 * phase)
                        )
                    Rectangle()
                        .fill(
                            RadialGradient(
                                colors: [JellyPalette.gray.opacity(0.26), Color.clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: w * 0.7
                            )
                        )
                        .frame(width: w * 1.35, height: w * 1.35)
                        .offset(
                            x: w * (0.18 - 0.44 * phase),
                            y: h * (0.38 - 0.10 * phase)
                        )

                    jellySheet(
                        width: w * 1.3,
                        height: h * 0.46,
                        top: Color.white.opacity(0.10),
                        bottom: JellyPalette.gray.opacity(0.14),
                        rotation: -16,
                        highlightOffset: CGSize(width: -w * 0.20, height: -h * 0.12)
                    )
                    .offset(
                        x: w * (0.08 - 0.20 * phase),
                        y: h * (0.26 - 0.06 * phase)
                    )

                    jellySheet(
                        width: w * 1.2,
                        height: h * 0.44,
                        top: JellyPalette.brightGray.opacity(0.12),
                        bottom: JellyPalette.darkGray.opacity(0.4),
                        rotation: 14,
                        highlightOffset: CGSize(width: w * 0.18, height: -h * 0.10)
                    )
                    .offset(
                        x: w * (-0.08 + 0.22 * phase),
                        y: -h * (0.24 + 0.06 * phase)
                    )

                    ForEach(0..<6, id: \.self) { index in
                        bubble(index: index, width: w, height: h, phase: phase)
                    }
                }
                .frame(width: w, height: h)
                .clipped()
            }
            .ignoresSafeArea()
        }
    }

    private func timelinePhase(_ date: Date) -> CGFloat {
        let t = date.timeIntervalSinceReferenceDate
        return CGFloat((sin(t * 2 * .pi / 15.0) + 1) / 2)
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

    private func bubble(index: Int, width: CGFloat, height: CGFloat, phase: CGFloat) -> some View {
        let seed = Double(index) * 1.618
        let x = CGFloat((sin(seed * 2.3) + 1) / 2) * width
        let y = CGFloat((cos(seed * 1.7) + 1) / 2) * height
        let size = CGFloat(8 + (index * 7) % 18)
        let local = CGFloat((sin(Double(phase) * .pi + Double(index) * 0.8) + 1) / 2)
        let travel = -CGFloat(44 + (index % 3) * 12)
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
            .position(x: x, y: y)
            .offset(y: 14 + (travel - 14) * local)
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

    /// Applies the Jelly glass surface: Liquid Glass on iOS 26+, adaptive
    /// material or smoked-glass fallback below, tuned per device tier.
    @ViewBuilder
    func jellyGlass(cornerRadius: CGFloat = 28, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(
                interactive
                    ? .regular.tint(tint ?? JellyPalette.darkGray.opacity(0.35)).interactive()
                    : .regular.tint(tint ?? JellyPalette.darkGray.opacity(0.35)),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        } else {
            self.background {
                JellyGlassShapeSurface(
                    shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
                    tint: tint
                )
            }
        }
    }

    @ViewBuilder
    func jellyGlassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(
                interactive
                    ? .regular.tint(tint ?? JellyPalette.darkGray.opacity(0.30)).interactive()
                    : .regular.tint(tint ?? JellyPalette.darkGray.opacity(0.30)),
                in: Capsule()
            )
        } else {
            self.background {
                JellyGlassShapeSurface(shape: Capsule(), tint: tint, castsShadow: false)
            }
        }
    }

    @ViewBuilder
    func jellyGlassCircle(tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(
                interactive
                    ? .regular.tint(tint ?? Color.white.opacity(0.06)).interactive()
                    : .regular.tint(tint ?? Color.white.opacity(0.06)),
                in: Circle()
            )
        } else {
            self.background {
                JellyGlassShapeSurface(shape: Circle(), tint: tint, castsShadow: false)
            }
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
            .overlay(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.48),
                                Color.white.opacity(0.10),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .blendMode(.screen)
                    .allowsHitTesting(false)
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(textColor == .black ? 0.45 : 0.35), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.5), radius: 12, x: 0, y: 6)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .brightness(configuration.isPressed ? 0.06 : 0)
            .opacity(configuration.isPressed ? 0.9 : 1)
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
            .jellyGlassCapsule(tint: Color.white.opacity(0.055), interactive: true)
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
                        .animation(.linear(duration: 3.2).repeatCount(2, autoreverses: false), value: sweep)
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
