//
//  ToolRowCard.swift
//  Jelly
//
//  Shared cards for the redesigned Home, Settings and Wallpapers screens:
//  ToolRowCard is a single standalone card, ToolMenuCard groups rows in one
//  card with separators, the way system settings lists look.
//

import SwiftUI

struct ToolIconTile: View {
    let icon: String
    let colors: [Color]
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: colors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.28), Color.clear],
                                startPoint: .topLeading,
                                endPoint: .center
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.26), lineWidth: 1)
                )
                .shadow(color: (colors.first ?? .clear).opacity(0.45), radius: size * 0.2, x: 0, y: size * 0.1)
            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundColor(.white)
                .shadow(color: Color.black.opacity(0.25), radius: 2, x: 0, y: 1)
        }
    }
}

struct ToolRowCard: View {
    let icon: String
    let colors: [Color]
    let title: String
    var subtitle: String? = nil
    var statusColor: Color? = nil
    var trailingText: String? = nil
    var showsChevron: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ToolIconTile(icon: icon, colors: colors)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.62))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 7) {
                    if let statusColor {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 9, height: 9)
                            .shadow(color: statusColor.opacity(0.9), radius: 5)
                    }
                    if let trailingText {
                        Text(trailingText)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    if showsChevron {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .jellyGlass(cornerRadius: 24, tint: (colors.first ?? JellyPalette.darkGray).opacity(0.09))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.975))
    }
}

struct ToolMenuEntry: Identifiable {
    let id = UUID()
    let icon: String
    let colors: [Color]
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var titleColor: Color? = nil
    var destructive: Bool = false
    var showsChevron: Bool = true
    let action: () -> Void
}

/// One card holding several rows separated by hairlines, like a system list.
struct ToolMenuCard: View {
    let entries: [ToolMenuEntry]
    var tint: Color = JellyPalette.darkGray.opacity(0.5)

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                Button(action: entry.action) {
                    HStack(spacing: 14) {
                        ToolIconTile(icon: entry.icon, colors: entry.colors, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(entry.titleColor ?? (entry.destructive ? JellyPalette.error : .white))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            if let subtitle = entry.subtitle, !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                                    .foregroundColor(.white.opacity(0.58))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        Spacer(minLength: 6)
                        if let value = entry.value, !value.isEmpty {
                            Text(value)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.55))
                                .lineLimit(1)
                        }
                        if entry.showsChevron {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundColor(.white.opacity(0.45))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(JellyPressableStyle(scale: 0.98))
                .accessibilityAddTraits(entry.destructive ? .isButton : [])

                if index < entries.count - 1 {
                    Rectangle()
                        .fill(Color.white.opacity(0.09))
                        .frame(height: 1)
                        .padding(.leading, 68)
                        .padding(.trailing, 14)
                }
            }
        }
        .padding(.vertical, 4)
        .jellyGlass(cornerRadius: 26, tint: tint)
    }
}
