//
//  PasscodeHubView.swift
//  Jelly
//
//  Passcode theme area: own dashboard with catalog, library, .passthm import,
//  an interactive keypad preview and apply / restore actions.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct PasscodeHubView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    let onClose: () -> Void

    @StateObject private var passcode = PasscodeStore()
    @State private var screen: Screen = .hub
    @State private var showImporter = false
    @State private var showEditor = false
    @State private var importing = false
    @State private var entered = false
    @State private var enteredDigits: String = ""

    private enum Screen {
        case hub
        case catalog
        case library
    }

    private var tendiesType: UTType {
        UTType(filenameExtension: "passthm") ?? .data
    }

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            switch screen {
            case .hub:
                hubScreen
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            case .catalog:
                PasscodeCatalogView(
                    passcode: passcode,
                    onBack: { go(.hub) }
                )
                .transition(.opacity.combined(with: .scale(scale: 1.012)))
            case .library:
                libraryScreen
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showImporter) {
            DocumentPicker(
                contentTypes: [tendiesType, .zip],
                onPick: { urls in
                    showImporter = false
                    if let url = urls.first { importFile(url) }
                },
                onCancel: { showImporter = false }
            )
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showEditor) {
            PasscodeEditorView(passcode: passcode, onClose: { showEditor = false })
                .environmentObject(loc)
        }
        .alert(item: $passcode.alert) { alert in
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

    private func go(_ target: Screen) {
        JellyHaptics.selection()
        withAnimation(.easeInOut(duration: 0.22)) {
            screen = target
        }
    }

    // MARK: - Hub

    private var hubScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 10)
                    .animation(.easeOut(duration: 0.32), value: entered)
                catalogHero
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 14)
                    .animation(.easeOut(duration: 0.36).delay(0.04), value: entered)
                ToolRowCard(
                    icon: "paintbrush.pointed.fill",
                    colors: JellyAccent.pair(.plum),
                    title: loc.t("passcode_editor_tile"),
                    subtitle: loc.t("passcode_editor_tile_sub")
                ) {
                    JellyHaptics.soft()
                    showEditor = true
                }
                .opacity(entered ? 1 : 0)
                .offset(y: entered ? 0 : 14)
                .animation(.easeOut(duration: 0.36).delay(0.06), value: entered)
                HStack(spacing: 12) {
                    tile(
                        icon: "square.stack.3d.up.fill",
                        colors: JellyAccent.pair(.indigo),
                        title: loc.t("passcode_library_title"),
                        subtitle: passcode.themes.isEmpty
                            ? loc.t("passcode_library_empty")
                            : loc.f("wallpapers_library_sub_fmt", passcode.themes.count)
                    ) {
                        go(.library)
                    }
                    tile(
                        icon: "tray.and.arrow.down.fill",
                        colors: JellyAccent.pair(.teal),
                        title: loc.t("passcode_import"),
                        subtitle: importing ? loc.t("catalog_downloading") : loc.t("passcode_import_sub")
                    ) {
                        guard !importing else { return }
                        JellyHaptics.soft()
                        showImporter = true
                    }
                }
                previewSection
                actionsSection
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .onAppear { entered = true }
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
                Text(loc.t("passcode_hub_title"))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(loc.t("passcode_hub_subtitle"))
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.55))
            }
            Spacer(minLength: 0)
        }
    }

    private var catalogHero: some View {
        Button {
            go(.catalog)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    ToolIconTile(icon: "square.grid.2x2.fill", colors: JellyAccent.pair(.blue), size: 46)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.55))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.07), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(loc.t("passcode_catalog_title"))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.white)
                    Text(loc.t("passcode_catalog_sub"))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(.white.opacity(0.58))
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 10, weight: .semibold))
                    Text(loc.t("passcode_catalog_badge"))
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(.white.opacity(0.72))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.07), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .jellyGlass(cornerRadius: 26, tint: JellyAccent.blue.opacity(0.10))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.98))
    }

    private func tile(
        icon: String,
        colors: [Color],
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                ToolIconTile(icon: icon, colors: colors, size: 42)
                Spacer(minLength: 14)
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.52))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 136, alignment: .leading)
            .jellyGlass(cornerRadius: 22, tint: Color.white.opacity(0.035))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.975))
    }

    // MARK: - Preview

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(loc.t("passcode_preview_section").uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .kerning(1.2)
                    .foregroundColor(.white.opacity(0.42))
                    .padding(.leading, 4)
                Spacer()
                if let theme = passcode.selectedTheme {
                    Text(theme.name)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.65))
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.07), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                }
            }
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    ForEach(0..<4, id: \.self) { index in
                        Circle()
                            .fill(index < enteredDigits.count ? Color.white : Color.white.opacity(0.18))
                            .frame(width: 12, height: 12)
                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: enteredDigits.count)
                    }
                }
                .padding(.top, 4)
                VStack(spacing: 12) {
                    ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { row in
                        HStack(spacing: 14) {
                            ForEach(row, id: \.self) { digit in
                                keyButton("\(digit)")
                            }
                        }
                    }
                    HStack(spacing: 14) {
                        Color.clear.frame(width: 70, height: 70)
                        keyButton("0")
                        deleteKey
                    }
                }
                Text(loc.t("passcode_preview_hint"))
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.42))
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity)
            .jellyGlass(cornerRadius: 26, tint: Color.white.opacity(0.03))
        }
    }

    private func keyButton(_ digit: String) -> some View {
        Button {
            JellyHaptics.tap()
            if enteredDigits.count < 4 {
                enteredDigits.append(digit)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    if enteredDigits.count == 4 {
                        withAnimation(.easeOut(duration: 0.25)) { enteredDigits = "" }
                    }
                }
            }
        } label: {
            KeypadKeyView(digit: digit, image: passcode.selectedKeys[digit])
                .frame(width: 70, height: 70)
        }
        .buttonStyle(JellyPressableStyle(scale: 0.9))
    }

    private var deleteKey: some View {
        Button {
            JellyHaptics.soft()
            if !enteredDigits.isEmpty { enteredDigits.removeLast() }
        } label: {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 70, height: 70)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                Image(systemName: "delete.left")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
            }
        }
        .buttonStyle(JellyPressableStyle(scale: 0.9))
    }

    // MARK: - Actions

    private var actionsSection: some View {
        VStack(spacing: 10) {
            if let theme = passcode.selectedTheme {
                HStack(spacing: 8) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.5))
                    Text(loc.f("passcode_selected_fmt", theme.name))
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.white.opacity(0.6))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 4)
            }
            Button {
                if !enteredDigits.isEmpty { enteredDigits = "" }
                passcode.applySelected(engine: engine)
            } label: {
                HStack(spacing: 8) {
                    if passcode.applying {
                        ProgressView().tint(.black)
                        Text(loc.t("passcode_applying"))
                    } else {
                        Image(systemName: "lock.open.fill")
                        Text(loc.t("passcode_apply"))
                    }
                }
            }
            .buttonStyle(JellyPrimaryButtonStyle())
            .disabled(passcode.applying || passcode.selectedTheme == nil)

            Button {
                passcode.restoreOriginal(engine: engine)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.counterclockwise")
                    Text(loc.t("passcode_restore"))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellySecondaryButtonStyle())
            .disabled(passcode.applying)
        }
    }

    // MARK: - Library

    private var libraryScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Button {
                        JellyHaptics.soft()
                        go(.hub)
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
                        Text(loc.t("passcode_library_title"))
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.white)
                        Text(loc.t("passcode_library_empty"))
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    Spacer(minLength: 0)
                }
                if passcode.themes.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "lock.rectangle.stack")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundColor(.white.opacity(0.3))
                        Text(loc.t("passcode_library_empty"))
                            .font(.system(size: 14, weight: .regular))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
                        ForEach(passcode.themes) { theme in
                            libraryTile(theme)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
    }

    private func libraryTile(_ theme: PasscodeTheme) -> some View {
        let selected = passcode.selectedID == theme.id
        return Button {
            passcode.select(theme)
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white.opacity(0.05))
                    if let preview = passcode.previewImage(for: theme) {
                        Image(uiImage: preview)
                            .resizable()
                            .scaledToFit()
                            .padding(6)
                    } else {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(.white.opacity(0.3))
                    }
                }
                .frame(height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(selected ? Color.white.opacity(0.7) : Color.white.opacity(0.12), lineWidth: selected ? 1.5 : 1)
                )
                .overlay(alignment: .topTrailing) {
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.6), radius: 3, x: 0, y: 1)
                            .padding(6)
                    }
                }
                Text(theme.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(height: 30, alignment: .top)
            }
        }
        .buttonStyle(JellyPressableStyle(scale: 0.96, hapticOnPress: false))
        .overlay(alignment: .topLeading) {
            Button {
                JellyHaptics.medium()
                passcode.delete(theme)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: 26, height: 26)
                    .background(Color.black.opacity(0.5), in: Circle())
            }
            .buttonStyle(JellyPressableStyle(scale: 0.88, hapticOnPress: false))
            .padding(6)
        }
    }

    private func importFile(_ url: URL) {
        importing = true
        Task {
            let result = await passcode.importTheme(
                from: url,
                preferredName: url.deletingPathExtension().lastPathComponent,
                author: nil,
                summary: nil,
                previewData: nil,
                isImported: true
            )
            importing = false
            switch result {
            case .success:
                JellyHaptics.success()
                go(.library)
            case .failure(let error):
                JellyHaptics.error()
                passcode.alert = StoreAlert(titleKey: "passcode_apply_failed", messageKey: nil, detail: error.localizedDescription)
            }
        }
    }
}

struct KeypadKeyView: View {
    let digit: String
    let image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Circle()
                    .fill(Color.white.opacity(0.10))
                Circle()
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                Text(digit)
                    .font(.system(size: 26, weight: .regular))
                    .foregroundColor(.white)
            }
        }
    }
}
