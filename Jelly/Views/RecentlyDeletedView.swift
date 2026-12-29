//
//  RecentlyDeletedView.swift
//  Jelly
//
//  «Недавно удалённые»: everything removed from wallpapers, passcode themes
//  and Wallet backups is kept here with its preview and source, so it can be
//  restored or deleted forever — one by one or all at once. Tapping a tile
//  shows the restore / delete buttons right over the chosen item.
//

import SwiftUI
import UIKit

struct RecentlyDeletedView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var tendies: TendiesStore
    let onClose: () -> Void

    @State private var items: [TrashItem] = []
    @State private var previews: [String: UIImage] = [:]
    @State private var busy = false
    @State private var actionItemID: String?
    @State private var showDeleteAllConfirm = false
    @State private var alert: StoreAlert?
    @State private var entered = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ZStack {
            JellyBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                        .opacity(entered ? 1 : 0)
                        .offset(y: entered ? 0 : 10)
                        .animation(.easeOut(duration: 0.32), value: entered)
                    if items.isEmpty {
                        emptyState
                    } else {
                        actionRow
                            .opacity(entered ? 1 : 0)
                            .offset(y: entered ? 0 : 14)
                            .animation(.easeOut(duration: 0.36).delay(0.04), value: entered)
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(items) { item in
                                trashTile(item)
                            }
                        }
                        .animation(.easeInOut(duration: 0.25), value: items.map { $0.id })
                        Text(loc.t("trash_hint"))
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(.white.opacity(0.45))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            entered = true
            reload()
        }
        .confirmationDialog(
            loc.t("trash_delete_all_title"),
            isPresented: $showDeleteAllConfirm,
            titleVisibility: .visible
        ) {
            Button(loc.t("trash_delete_all"), role: .destructive) {
                deleteAll()
            }
            Button(loc.t("common_cancel"), role: .cancel) {}
        } message: {
            Text(loc.t("trash_delete_all_message"))
        }
        .alert(item: $alert) { alert in
            var messageText: String?
            if let detail = alert.detail, !detail.isEmpty {
                messageText = detail
            } else if let key = alert.messageKey {
                messageText = loc.t(key)
            }
            return Alert(
                title: Text(loc.t(alert.titleKey)),
                message: messageText.map { Text($0) },
                dismissButton: .default(Text(loc.t("common_ok")))
            )
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                JellyHaptics.soft()
                onClose()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(JellyPalette.darkGray.opacity(0.85), in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
            }
            .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
            .accessibilityLabel(loc.t("common_back"))
            VStack(alignment: .leading, spacing: 2) {
                Text(loc.t("trash_title"))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(items.isEmpty ? loc.t("trash_sub_empty") : loc.f("trash_sub_fmt", items.count))
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.55))
            }
            Spacer(minLength: 0)
        }
    }

    private var actionRow: some View {
        HStack(spacing: 10) {
            Button {
                restoreAll()
            } label: {
                HStack(spacing: 7) {
                    if busy {
                        ProgressView().tint(.white).scaleEffect(0.75)
                    } else {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    Text(loc.t("trash_restore_all"))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellyPrimaryButtonStyle(colors: JellyAccent.actionPair, textColor: .white))
            .disabled(busy)

            Button {
                JellyHaptics.soft()
                showDeleteAllConfirm = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "trash")
                    Text(loc.t("trash_delete_all"))
                }
                .foregroundColor(JellyPalette.error)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellySecondaryButtonStyle())
            .disabled(busy)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "trash.slash")
                .font(.system(size: 32, weight: .semibold))
                .foregroundColor(.white.opacity(0.28))
            Text(loc.t("trash_empty_title"))
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white.opacity(0.78))
            Text(loc.t("trash_empty_sub"))
                .font(.system(size: 12.5, weight: .regular))
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 70)
    }

    private func trashTile(_ item: TrashItem) -> some View {
        let selected = actionItemID == item.id
        return VStack(alignment: .leading, spacing: 8) {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.12, green: 0.12, blue: 0.14),
                        Color(red: 0.05, green: 0.05, blue: 0.06)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                if let image = previews[item.id] {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .padding(6)
                        .transition(.opacity)
                } else {
                    Image(systemName: item.kind.icon)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(.white.opacity(0.3))
                }
                if selected {
                    itemActionOverlay(item)
                }
            }
            .frame(height: 150)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        selected ? JellyPalette.error.opacity(0.85) : Color.white.opacity(0.14),
                        lineWidth: selected ? 2 : 1
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .onTapGesture {
                JellyHaptics.soft()
                withAnimation(.easeInOut(duration: 0.16)) {
                    actionItemID = selected ? nil : item.id
                }
            }

            HStack(spacing: 5) {
                Image(systemName: item.kind.icon)
                    .font(.system(size: 9, weight: .bold))
                Text(loc.t(item.kind.sourceKey))
                    .font(.system(size: 10.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundColor(.white.opacity(0.75))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.07), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 1))

            Text(item.title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if !item.subtitle.isEmpty {
                Text(item.subtitle)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(.white.opacity(0.52))
                    .lineLimit(1)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 20, tint: Color.white.opacity(0.035))
        .animation(.easeInOut(duration: 0.16), value: selected)
    }

    private func itemActionOverlay(_ item: TrashItem) -> some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.66)
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.16)) { actionItemID = nil }
                }
            VStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) { actionItemID = nil }
                    restore(item)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 11, weight: .bold))
                        Text(loc.t("trash_restore"))
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.vertical, 9)
                    .padding(.horizontal, 14)
                    .background(JellyAccent.actionBlue, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.4), radius: 6, x: 0, y: 3)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.94, hapticOnPress: false))

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) { actionItemID = nil }
                    deletePermanently(item)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(loc.t("trash_delete_forever"))
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.vertical, 9)
                    .padding(.horizontal, 14)
                    .background(JellyPalette.error.opacity(0.95), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.4), radius: 6, x: 0, y: 3)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.94, hapticOnPress: false))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Button {
                withAnimation(.easeInOut(duration: 0.16)) { actionItemID = nil }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: 22, height: 22)
                    .background(Color.black.opacity(0.55), in: Circle())
            }
            .buttonStyle(JellyPressableStyle(scale: 0.88, hapticOnPress: false))
            .padding(6)
        }
    }

    // MARK: - Actions

    private func reload() {
        let list = RecentlyDeletedManager.items()
        items = list
        previews = [:]
        for item in list {
            if let image = RecentlyDeletedManager.loadPreview(for: item) {
                previews[item.id] = image
            }
        }
        if let actionItemID, !list.contains(where: { $0.id == actionItemID }) {
            self.actionItemID = nil
        }
    }

    private func restore(_ item: TrashItem) {
        do {
            try RecentlyDeletedManager.restore(item)
            if item.kind == .wallpaper {
                tendies.reloadFromDisk()
            }
            JellyHaptics.success()
            reload()
        } catch {
            JellyHaptics.error()
            alert = StoreAlert(titleKey: "trash_restore_failed", messageKey: nil, detail: error.localizedDescription)
        }
    }

    private func restoreAll() {
        guard !busy else { return }
        busy = true
        actionItemID = nil
        let all = items
        var restored = 0
        var wallpaperRestored = false
        var failure: String?
        for item in all {
            do {
                try RecentlyDeletedManager.restore(item)
                restored += 1
                if item.kind == .wallpaper { wallpaperRestored = true }
            } catch {
                failure = error.localizedDescription
            }
        }
        if wallpaperRestored {
            tendies.reloadFromDisk()
        }
        busy = false
        reload()
        if let failure {
            JellyHaptics.error()
            alert = StoreAlert(titleKey: "trash_restore_failed", messageKey: nil, detail: failure)
        } else if restored > 0 {
            JellyHaptics.success()
            alert = StoreAlert(
                titleKey: "trash_restored_title",
                messageKey: nil,
                detail: loc.f("trash_restored_all_fmt", restored)
            )
        }
    }

    private func deletePermanently(_ item: TrashItem) {
        RecentlyDeletedManager.deletePermanently(id: item.id)
        JellyHaptics.medium()
        reload()
    }

    private func deleteAll() {
        RecentlyDeletedManager.deleteAll()
        JellyHaptics.medium()
        actionItemID = nil
        items = []
        previews = [:]
    }
}
