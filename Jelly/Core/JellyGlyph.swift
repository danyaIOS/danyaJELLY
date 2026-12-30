//
//  JellyGlyph.swift
//  Jelly
//
//  Bespoke monochrome line glyphs for the black / dark-light glass theme.
//  Replaces the stock SF Symbol drawings on cards and tiles with an animated
//  custom icon set (lightweight transforms only, disabled under Reduce Motion
//  and Low Power Mode).
//

import SwiftUI

enum JellyGlyphKind {
    case bolt, keypad, wallpaper, wallet, trash, gear, sliders, globe, mic
    case sparkle, plane, code, download, upload, photo, wand, info, lock
    case refresh, shield, folder, signature, close, check, archive, unknown

    init(symbol: String) {
        switch symbol {
        case "bolt.fill", "bolt":
            self = .bolt
        case "circle.grid.3x3.fill", "circle.grid.2x2.fill":
            self = .keypad
        case "photo.stack.fill", "photo.on.rectangle", "photo.on.rectangle.angled",
             "square.stack.3d.up.fill", "sparkles.rectangle.stack.fill", "square.grid.2x2.fill":
            self = .wallpaper
        case "creditcard.fill", "creditcard", "wallet.pass.fill", "rectangle.stack.fill":
            self = .wallet
        case "trash.fill", "trash", "trash.slash":
            self = .trash
        case "archivebox", "archivebox.fill":
            self = .archive
        case "gearshape.fill", "gearshape", "gearshape.2.fill":
            self = .gear
        case "slider.horizontal.3":
            self = .sliders
        case "globe":
            self = .globe
        case "mic.fill", "mic":
            self = .mic
        case "sparkles":
            self = .sparkle
        case "wand.and.stars":
            self = .wand
        case "paperplane.fill", "paperplane":
            self = .plane
        case "chevron.left.forwardslash.chevron.right":
            self = .code
        case "tray.and.arrow.down.fill", "tray.and.arrow.down",
             "square.and.arrow.down.fill", "square.and.arrow.down",
             "arrow.down.circle", "arrow.down.circle.fill":
            self = .download
        case "square.and.arrow.up", "square.and.arrow.up.fill",
             "arrow.up.forward.app.fill", "arrow.up.forward.app":
            self = .upload
        case "photo.fill", "photo", "photo.badge.plus":
            self = .photo
        case "info.circle.fill", "info.circle":
            self = .info
        case "lock.fill", "lock", "lock.shield", "lock.rotation", "lock.rectangle.stack":
            self = .lock
        case "arrow.counterclockwise", "arrow.uturn.backward", "arrow.clockwise",
             "clock.arrow.circlepath":
            self = .refresh
        case "bolt.shield.fill", "checkmark.seal.fill", "shield.fill":
            self = .shield
        case "folder.fill", "folder":
            self = .folder
        case "signature":
            self = .signature
        case "xmark", "xmark.circle.fill":
            self = .close
        case "checkmark", "checkmark.circle.fill":
            self = .check
        default:
            self = .unknown
        }
    }

    /// Motion personality for each glyph; all are cheap transform animations.
    enum Motion {
        case spin
        case sway
        case float
        case pulse
        case none
    }

    var motion: Motion {
        switch self {
        case .gear, .refresh, .sliders:
            return .spin
        case .sparkle, .wand, .plane, .bolt:
            return .sway
        case .keypad, .wallpaper, .wallet, .trash, .globe, .mic,
             .code, .download, .upload, .photo, .info, .lock, .shield,
             .folder, .signature, .archive:
            return .float
        case .close, .check, .unknown:
            return .pulse
        }
    }
}

struct JellyGlyph: View {
    let symbol: String
    var color: Color = .white

    private var kind: JellyGlyphKind { JellyGlyphKind(symbol: symbol) }

    var body: some View {
        Group {
            if kind == .unknown {
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(color)
            } else {
                Canvas { context, size in
                    let scale = min(size.width, size.height) / 24
                    guard scale > 0 else { return }
                    context.scaleBy(x: scale, y: scale)
                    draw(kind, in: &context)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func draw(_ kind: JellyGlyphKind, in context: inout GraphicsContext) {
        let ink = GraphicsContext.Shading.color(color)
        let line = StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round)

        func stroke(_ path: Path, width: CGFloat = 1.9) {
            context.stroke(path, with: ink, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        func fill(_ path: Path) {
            context.fill(path, with: ink)
        }
        func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
            fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)))
        }
        func poly(_ points: [(CGFloat, CGFloat)], closed: Bool = false) -> Path {
            var path = Path()
            for (index, point) in points.enumerated() {
                let p = CGPoint(x: point.0, y: point.1)
                if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            if closed { path.closeSubpath() }
            return path
        }

        switch kind {
        case .bolt:
            fill(poly([(13.8, 2.2), (5.4, 13.4), (11.0, 13.4), (9.8, 21.8), (18.6, 10.2), (12.6, 10.2)], closed: true))

        case .keypad:
            for row in 0..<3 {
                for col in 0..<3 {
                    dot(6.2 + CGFloat(col) * 5.8, 4.8 + CGFloat(row) * 5.6, 1.35)
                }
            }
            let zero = Path(roundedRect: CGRect(x: 9.2, y: 19.4, width: 5.6, height: 3.2), cornerRadius: 1.6)
            stroke(zero, width: 1.6)

        case .wallpaper:
            let back = Path(roundedRect: CGRect(x: 8, y: 3.5, width: 12.5, height: 12.5), cornerRadius: 3)
            stroke(back, width: 1.6)
            let front = Path(roundedRect: CGRect(x: 3.5, y: 8, width: 12.5, height: 12.5), cornerRadius: 3)
            context.fill(front, with: .color(Color.black.opacity(0.55)))
            stroke(front)
            stroke(poly([(5.6, 17.0), (8.1, 13.6), (10.0, 15.8), (11.8, 13.2), (14.0, 16.8)]), width: 1.5)
            dot(12.2, 11.4, 1.15)

        case .wallet:
            let card = Path(roundedRect: CGRect(x: 3, y: 6, width: 18, height: 12.5), cornerRadius: 3)
            stroke(card)
            stroke(poly([(3.4, 10.0), (20.6, 10.0)]), width: 1.7)
            let chip = Path(roundedRect: CGRect(x: 6.2, y: 12.6, width: 4.6, height: 3.2), cornerRadius: 1)
            stroke(chip, width: 1.5)
            dot(16.6, 14.2, 1.1)

        case .trash:
            stroke(poly([(4.6, 7.0), (19.4, 7.0)]))
            stroke(poly([(9.2, 7.0), (9.8, 4.2), (14.2, 4.2), (14.8, 7.0)]), width: 1.6)
            stroke(poly([(6.4, 7.2), (7.4, 20.0), (16.6, 20.0), (17.6, 7.2)]))
            stroke(poly([(10.2, 10.4), (10.4, 16.8)]), width: 1.5)
            stroke(poly([(13.8, 10.4), (13.6, 16.8)]), width: 1.5)

        case .archive:
            let box = Path(roundedRect: CGRect(x: 4.5, y: 8.5, width: 15, height: 11), cornerRadius: 2.2)
            stroke(box)
            stroke(poly([(3.2, 5.6), (20.8, 5.6)]), width: 2.0)
            stroke(poly([(10, 12.4), (14, 12.4)]), width: 1.6)

        case .gear:
            // Toothed cog silhouette with a centre hole — reads as a gear,
            // not a sun with thin rays.
            var gear = Path()
            let teeth = 8
            let step = CGFloat.pi * 2 / CGFloat(teeth)
            let outer: CGFloat = 10.2
            let inner: CGFloat = 7.2
            let samples: [(offset: CGFloat, radius: CGFloat)] = [
                (-0.34, inner), (-0.22, outer), (0.00, outer), (0.22, outer),
                (0.34, inner), (0.50, inner)
            ]
            var first = true
            for tooth in 0..<teeth {
                let center = CGFloat(tooth) * step - .pi / 2
                for sample in samples {
                    let angle = center + sample.offset * step
                    let point = CGPoint(x: 12 + cos(angle) * sample.radius, y: 12 + sin(angle) * sample.radius)
                    if first {
                        gear.move(to: point)
                        first = false
                    } else {
                        gear.addLine(to: point)
                    }
                }
            }
            gear.closeSubpath()
            gear.addEllipse(in: CGRect(x: 12 - 2.7, y: 12 - 2.7, width: 5.4, height: 5.4))
            context.fill(gear, with: ink, style: FillStyle(eoFill: true, antialiased: true))

        case .sliders:
            let rows: [(CGFloat, CGFloat)] = [(7.0, 9.0), (12.0, 15.0), (17.0, 7.0)]
            for (y, knobX) in rows {
                stroke(poly([(4.0, y), (knobX - 2.6, y)]), width: 1.7)
                stroke(poly([(knobX + 2.6, y), (20.0, y)]), width: 1.7)
                stroke(Path(ellipseIn: CGRect(x: knobX - 2.2, y: y - 2.2, width: 4.4, height: 4.4)), width: 1.7)
            }

        case .globe:
            stroke(Path(ellipseIn: CGRect(x: 3.5, y: 3.5, width: 17, height: 17)))
            stroke(poly([(3.8, 9.0), (20.2, 9.0)]), width: 1.4)
            stroke(poly([(3.8, 15.0), (20.2, 15.0)]), width: 1.4)
            stroke(Path(ellipseIn: CGRect(x: 8.0, y: 3.5, width: 8, height: 17)), width: 1.4)

        case .mic:
            let capsule = Path(roundedRect: CGRect(x: 9.0, y: 3.0, width: 6, height: 10.2), cornerRadius: 3)
            stroke(capsule)
            var cradle = Path()
            cradle.addArc(center: CGPoint(x: 12, y: 11.2), radius: 6.2, startAngle: .degrees(10), endAngle: .degrees(170), clockwise: false)
            stroke(cradle)
            stroke(poly([(12, 17.4), (12, 20.8)]))
            stroke(poly([(8.4, 20.8), (15.6, 20.8)]))

        case .sparkle:
            var star = Path()
            let cx: CGFloat = 9.6, cy: CGFloat = 9.6
            let outer: CGFloat = 7.2, inner: CGFloat = 1.5
            for index in 0..<8 {
                let angle = CGFloat(index) * .pi / 4 - .pi / 2
                let radius = index % 2 == 0 ? outer : inner
                let p = CGPoint(x: cx + cos(angle) * radius, y: cy + sin(angle) * radius)
                if index == 0 { star.move(to: p) } else { star.addLine(to: p) }
            }
            star.closeSubpath()
            fill(star)
            dot(18.2, 16.2, 1.5)
            dot(17.0, 5.4, 1.0)

        case .wand:
            stroke(poly([(4.0, 20.0), (14.2, 9.8)]), width: 2.1)
            var star = Path()
            let cx: CGFloat = 16.2, cy: CGFloat = 7.8
            for index in 0..<8 {
                let angle = CGFloat(index) * .pi / 4 - .pi / 2
                let radius: CGFloat = index % 2 == 0 ? 4.2 : 1.2
                let p = CGPoint(x: cx + cos(angle) * radius, y: cy + sin(angle) * radius)
                if index == 0 { star.move(to: p) } else { star.addLine(to: p) }
            }
            star.closeSubpath()
            fill(star)
            dot(7.4, 5.8, 1.1)

        case .plane:
            fill(poly([(21.0, 4.0), (13.6, 20.4), (10.8, 13.2), (3.4, 10.6)], closed: true))
            stroke(poly([(13.6, 20.4), (11.0, 13.2), (3.4, 10.6)]), width: 1.3)

        case .code:
            stroke(poly([(9.0, 6.8), (4.4, 12.0), (9.0, 17.2)]))
            stroke(poly([(15.0, 6.8), (19.6, 12.0), (15.0, 17.2)]))
            stroke(poly([(13.4, 5.0), (10.6, 19.0)]), width: 1.7)

        case .download:
            stroke(poly([(12, 4.0), (12, 14.2)]))
            stroke(poly([(7.4, 10.0), (12, 14.6), (16.6, 10.0)]))
            stroke(poly([(4.4, 15.8), (4.4, 19.6), (19.6, 19.6), (19.6, 15.8)]))

        case .upload:
            stroke(poly([(12, 14.4), (12, 4.2)]))
            stroke(poly([(7.4, 8.6), (12, 4.0), (16.6, 8.6)]))
            stroke(poly([(4.4, 15.8), (4.4, 19.6), (19.6, 19.6), (19.6, 15.8)]))

        case .photo:
            stroke(Path(roundedRect: CGRect(x: 3.4, y: 4.8, width: 17.2, height: 14.4), cornerRadius: 3.2))
            dot(8.2, 9.6, 1.45)
            stroke(poly([(5.2, 17.0), (9.6, 12.2), (12.2, 14.8), (15.2, 11.4), (19.0, 16.4)]), width: 1.6)

        case .info:
            stroke(Path(ellipseIn: CGRect(x: 3.5, y: 3.5, width: 17, height: 17)))
            dot(12, 8.0, 1.35)
            stroke(poly([(12, 11.2), (12, 16.8)]), width: 1.9)

        case .lock:
            stroke(Path(roundedRect: CGRect(x: 5.0, y: 10.4, width: 14, height: 9.8), cornerRadius: 3))
            var shackle = Path()
            shackle.move(to: CGPoint(x: 8.4, y: 10.4))
            shackle.addLine(to: CGPoint(x: 8.4, y: 8.4))
            shackle.addArc(center: CGPoint(x: 12, y: 8.4), radius: 3.6, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            shackle.addLine(to: CGPoint(x: 15.6, y: 10.4))
            stroke(shackle)
            dot(12, 15.0, 1.35)
            stroke(poly([(12, 15.0), (12, 17.2)]), width: 1.6)

        case .refresh:
            // Clean circular arrow: 280° arc with a single solid arrowhead.
            let center = CGPoint(x: 12, y: 12)
            let radius: CGFloat = 7.2
            var arc = Path()
            arc.addArc(center: center, radius: radius, startAngle: .degrees(-35), endAngle: .degrees(250), clockwise: false)
            stroke(arc, width: 2.0)
            let endAngle: CGFloat = 250 * .pi / 180
            let endPoint = CGPoint(x: center.x + cos(endAngle) * radius, y: center.y + sin(endAngle) * radius)
            let direction = CGPoint(x: -sin(endAngle), y: cos(endAngle))
            let perpendicular = CGPoint(x: -direction.y, y: direction.x)
            let tip = CGPoint(x: endPoint.x + direction.x * 2.8, y: endPoint.y + direction.y * 2.8)
            let wingA = CGPoint(x: endPoint.x + perpendicular.x * 2.5, y: endPoint.y + perpendicular.y * 2.5)
            let wingB = CGPoint(x: endPoint.x - perpendicular.x * 2.5, y: endPoint.y - perpendicular.y * 2.5)
            var head = Path()
            head.move(to: tip)
            head.addLine(to: wingA)
            head.addLine(to: wingB)
            head.closeSubpath()
            fill(head)

        case .shield:
            var shield = Path()
            shield.move(to: CGPoint(x: 12, y: 3.0))
            shield.addLine(to: CGPoint(x: 19.4, y: 6.0))
            shield.addLine(to: CGPoint(x: 19.4, y: 12.2))
            shield.addCurve(to: CGPoint(x: 12, y: 21.0), control1: CGPoint(x: 19.4, y: 16.4), control2: CGPoint(x: 15.8, y: 19.6))
            shield.addCurve(to: CGPoint(x: 4.6, y: 12.2), control1: CGPoint(x: 8.2, y: 19.6), control2: CGPoint(x: 4.6, y: 16.4))
            shield.addLine(to: CGPoint(x: 4.6, y: 6.0))
            shield.closeSubpath()
            stroke(shield)
            stroke(poly([(8.6, 12.0), (11.0, 14.5), (15.6, 9.4)]), width: 1.7)

        case .folder:
            var folder = Path()
            folder.move(to: CGPoint(x: 3.2, y: 7.0))
            folder.addLine(to: CGPoint(x: 9.0, y: 7.0))
            folder.addLine(to: CGPoint(x: 11.0, y: 9.4))
            folder.addLine(to: CGPoint(x: 20.8, y: 9.4))
            folder.addLine(to: CGPoint(x: 20.8, y: 19.0))
            folder.addLine(to: CGPoint(x: 3.2, y: 19.0))
            folder.closeSubpath()
            stroke(folder)

        case .signature:
            var wave = Path()
            wave.move(to: CGPoint(x: 3.6, y: 15.8))
            wave.addCurve(to: CGPoint(x: 9.0, y: 8.6), control1: CGPoint(x: 5.6, y: 12.0), control2: CGPoint(x: 7.4, y: 8.6))
            wave.addCurve(to: CGPoint(x: 12.4, y: 15.4), control1: CGPoint(x: 10.6, y: 8.6), control2: CGPoint(x: 11.0, y: 15.4))
            wave.addCurve(to: CGPoint(x: 17.4, y: 10.4), control1: CGPoint(x: 13.8, y: 15.4), control2: CGPoint(x: 15.8, y: 10.4))
            wave.addCurve(to: CGPoint(x: 20.6, y: 13.2), control1: CGPoint(x: 18.8, y: 10.4), control2: CGPoint(x: 19.6, y: 11.2))
            stroke(wave)
            stroke(poly([(5.4, 19.6), (18.6, 19.6)]), width: 1.6)

        case .close:
            stroke(poly([(6.0, 6.0), (18.0, 18.0)]), width: 2.1)
            stroke(poly([(18.0, 6.0), (6.0, 18.0)]), width: 2.1)

        case .check:
            stroke(poly([(4.8, 12.6), (9.8, 17.6), (19.2, 6.8)]), width: 2.2)

        case .unknown:
            break
        }
    }
}

/// Small helper for tinted glyph frames used across the app. Animates on the
/// display refresh rate (60/120 fps) with GPU transforms only.
struct JellyAnimatedGlyph: View {
    let symbol: String
    var size: CGFloat = 24
    var color: Color = .white
    var animates: Bool = true

    @State private var active = false

    private var kind: JellyGlyphKind { JellyGlyphKind(symbol: symbol) }

    var body: some View {
        JellyGlyph(symbol: symbol, color: color)
            .frame(width: size, height: size)
            .rotationEffect(rotation)
            .scaleEffect(scale)
            .offset(y: offsetY)
            .animation(animations ? animation : nil, value: active)
            .onAppear {
                guard animates, JellyGlassSupport.ambientMotionAllowed, !active else { return }
                active = true
            }
    }

    private var animations: Bool {
        animates && JellyGlassSupport.ambientMotionAllowed
    }

    private var rotation: Angle {
        guard animations, active else { return .zero }
        switch kind.motion {
        case .spin: return .degrees(360)
        case .sway: return .degrees(7)
        default: return .degrees(0)
        }
    }

    private var scale: CGFloat {
        guard animations, active else { return 1 }
        switch kind.motion {
        case .pulse: return 1.07
        case .float, .sway, .spin: return 1.03
        case .none: return 1
        }
    }

    private var offsetY: CGFloat {
        guard animations, active else { return 0 }
        switch kind.motion {
        case .float: return -1.2
        case .sway: return -0.6
        default: return 0
        }
    }

    private var animation: Animation? {
        switch kind.motion {
        case .spin:
            return .linear(duration: 10).repeatForever(autoreverses: false)
        case .sway:
            return .easeInOut(duration: 2.8).repeatForever(autoreverses: true)
        case .float:
            return .easeInOut(duration: 3.4).repeatForever(autoreverses: true)
        case .pulse:
            return .easeInOut(duration: 2.6).repeatForever(autoreverses: true)
        case .none:
            return nil
        }
    }
}
