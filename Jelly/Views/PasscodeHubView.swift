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
    @State private var showPhotoPicker = false
    @State private var importing = false
    @State private var entered = false
    @State private var enteredDigits: String = ""

    @State private var draftImage: UIImage?
    @State private var draftSliced = true
    @State private var draftName = ""
    @State private var draftKeyData: [String: Data] = [:]
    @State private var draftKeys: [String: UIImage] = [:]
    @State private var draftRendering = false
    @State private var removingBackground = false
    @State private var savingTheme = false
    @State private var loadingPhoto = false
    @State private var renderTask: Task<Void, Never>?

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
        .sheet(isPresented: $showPhotoPicker) {
            PhotoPicker(
                onPick: { image in handlePicked(image) },
                onDismiss: { showPhotoPicker = false }
            )
            .ignoresSafeArea()
            .interactiveDismissDisabled(true)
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
                customThemeCard
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 14)
                    .animation(.easeOut(duration: 0.36).delay(0.06), value: entered)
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

    // MARK: - Custom theme from photo

    private var customThemeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ToolIconTile(icon: "paintbrush.pointed.fill", colors: JellyAccent.pair(.plum), size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t("passcode_editor_title"))
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text(loc.t("passcode_editor_sub"))
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.white.opacity(0.55))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                if draftImage != nil {
                    Button {
                        JellyHaptics.soft()
                        clearDraft()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.08), in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(JellyPressableStyle(scale: 0.88, hapticOnPress: false))
                    .accessibilityLabel(loc.t("common_cancel"))
                }
            }
            if let draftImage {
                draftImageCard(draftImage)
                draftActions
                draftModeSelector
                draftNameField
                draftSaveButton
            } else {
                photoPickButton
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 24, tint: Color.white.opacity(0.035))
    }

    private var photoPickButton: some View {
        Button {
            guard !loadingPhoto else { return }
            JellyHaptics.soft()
            loadingPhoto = true
            showPhotoPicker = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 42, height: 42)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                    if loadingPhoto {
                        ProgressView().tint(.white).scaleEffect(0.75)
                    } else {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white.opacity(0.85))
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t(loadingPhoto ? "passcode_editor_photo_loading" : "passcode_editor_pick"))
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text(loc.t("passcode_editor_pick_sub"))
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(.white.opacity(0.52))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.35))
            }
            .padding(12)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
            )
        }
        .buttonStyle(JellyPressableStyle(scale: 0.98, hapticOnPress: false))
    }

    private func draftImageCard(_ image: UIImage) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.12, green: 0.12, blue: 0.14),
                    Color(red: 0.05, green: 0.05, blue: 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .padding(8)
            if removingBackground {
                ZStack {
                    Color.black.opacity(0.5)
                    VStack(spacing: 8) {
                        ProgressView().tint(.white)
                        Text(loc.t("passcode_editor_removing_bg"))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.85))
                    }
                }
            }
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private var draftActions: some View {
        HStack(spacing: 10) {
            Button {
                guard !removingBackground else { return }
                JellyHaptics.soft()
                loadingPhoto = true
                showPhotoPicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "photo.on.rectangle")
                    Text(loc.t("passcode_editor_change"))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellySecondaryButtonStyle())
            .disabled(removingBackground)

            Button {
                removeDraftBackground()
            } label: {
                HStack(spacing: 6) {
                    if removingBackground {
                        ProgressView().tint(.white).scaleEffect(0.72)
                    } else {
                        Image(systemName: "wand.and.stars")
                    }
                    Text(loc.t(removingBackground ? "passcode_editor_removing_bg" : "passcode_editor_remove_bg"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellySecondaryButtonStyle())
            .disabled(removingBackground)
        }
    }

    private var draftModeSelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                modePill(sliced: true, icon: "circle.grid.3x3.fill", titleKey: "passcode_editor_mode_circles")
                modePill(sliced: false, icon: "photo.fill", titleKey: "passcode_editor_mode_full")
            }
            Text(loc.t(draftSliced ? "passcode_editor_mode_circles_sub" : "passcode_editor_mode_full_sub"))
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(.white.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func modePill(sliced target: Bool, icon: String, titleKey: String) -> some View {
        let selected = draftSliced == target
        return Button {
            setDraftSliced(target)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(loc.t(titleKey))
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundColor(selected ? .black : .white.opacity(0.85))
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(selected ? Color.white : Color.white.opacity(0.06), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(selected ? 0.0 : 0.14), lineWidth: 1))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.96, hapticOnPress: false))
        .animation(.easeInOut(duration: 0.18), value: selected)
    }

    private var draftNameField: some View {
        HStack(spacing: 10) {
            Image(systemName: "tag")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.45))
            TextField(
                "",
                text: $draftName,
                prompt: Text(loc.t("passcode_editor_name_placeholder")).foregroundColor(.white.opacity(0.42))
            )
            .font(.system(size: 14.5, weight: .medium))
            .foregroundColor(.white)
            .submitLabel(.done)
            if !draftName.isEmpty {
                Button {
                    draftName = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private var draftSaveButton: some View {
        Button {
            saveDraft()
        } label: {
            HStack(spacing: 8) {
                if savingTheme {
                    ProgressView().tint(.black)
                    Text(loc.t("passcode_editor_saving"))
                } else {
                    Image(systemName: "square.and.arrow.down")
                    Text(loc.t("passcode_editor_save"))
                }
            }
        }
        .buttonStyle(JellyPrimaryButtonStyle())
        .disabled(savingTheme || removingBackground)
    }

    // MARK: - Preview

    private var displayedKeys: [String: UIImage] {
        draftImage != nil ? draftKeys : passcode.selectedKeys
    }

    private var displayedThemeName: String? {
        if draftImage != nil {
            let trimmed = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? loc.t("passcode_editor_draft_badge") : trimmed
        }
        return passcode.selectedTheme?.name
    }

    private func handlePicked(_ image: UIImage?) {
        loadingPhoto = false
        guard let image else { return }
        draftImage = PasscodeImageTools.prepare(image)
        removingBackground = false
        renderDraft()
    }

    private func clearDraft() {
        renderTask?.cancel()
        renderTask = nil
        draftImage = nil
        draftName = ""
        draftSliced = true
        draftKeyData = [:]
        draftKeys = [:]
        draftRendering = false
        removingBackground = false
        loadingPhoto = false
    }

    private func setDraftSliced(_ value: Bool) {
        guard draftSliced != value else { return }
        JellyHaptics.selection()
        draftSliced = value
        renderDraft()
    }

    private func renderDraft() {
        renderTask?.cancel()
        guard let draftImage else {
            draftKeyData = [:]
            draftKeys = [:]
            draftRendering = false
            return
        }
        draftRendering = true
        let sliced = draftSliced
        renderTask = Task { @MainActor in
            let data = PasscodeThemeRenderer.keyImages(from: draftImage, sliced: sliced)
            guard !Task.isCancelled else { return }
            var images: [String: UIImage] = [:]
            for (digit, keyData) in data {
                if let image = PasscodeImageTools.previewKeyImage(data: keyData, digit: digit) {
                    images[digit] = image
                }
            }
            draftKeyData = data
            draftKeys = images
            draftRendering = false
        }
    }

    private func removeDraftBackground() {
        guard let draftImage, !removingBackground else { return }
        guard PasscodeBackgroundRemover.isAvailable else {
            passcode.alert = StoreAlert(titleKey: "passcode_editor_bg_unavailable", messageKey: nil, detail: nil)
            return
        }
        JellyHaptics.soft()
        removingBackground = true
        Task {
            let result = await PasscodeBackgroundRemover.removeBackground(from: draftImage)
            removingBackground = false
            if let result {
                self.draftImage = result
                renderDraft()
                JellyHaptics.success()
            } else {
                JellyHaptics.error()
                passcode.alert = StoreAlert(titleKey: "passcode_editor_bg_failed", messageKey: nil, detail: nil)
            }
        }
    }

    private func saveDraft() {
        guard let draftImage, !savingTheme, !removingBackground else { return }
        JellyHaptics.soft()
        let sliced = draftSliced
        let data = PasscodeThemeRenderer.keyImages(from: draftImage, sliced: sliced)
        guard !data.isEmpty else {
            passcode.alert = StoreAlert(titleKey: "passcode_editor_save_failed", messageKey: nil, detail: nil)
            return
        }
        let preview = PasscodeThemeRenderer.previewImage(keys: data)
        let trimmed = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        let themeName = trimmed.isEmpty ? loc.t("passcode_editor_name_default") : trimmed
        savingTheme = true
        Task {
            let result = await passcode.createCustomTheme(name: themeName, keys: data, previewData: preview)
            savingTheme = false
            switch result {
            case .success:
                JellyHaptics.success()
                clearDraft()
            case .failure(let error):
                JellyHaptics.error()
                passcode.alert = StoreAlert(
                    titleKey: "passcode_editor_save_failed",
                    messageKey: nil,
                    detail: error.localizedDescription
                )
            }
        }
    }

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(loc.t("passcode_preview_section").uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .kerning(1.2)
                    .foregroundColor(.white.opacity(0.42))
                    .padding(.leading, 4)
                if draftRendering && draftImage != nil {
                    ProgressView()
                        .tint(.white.opacity(0.6))
                        .scaleEffect(0.7)
                }
                Spacer()
                if let name = displayedThemeName {
                    Text(name)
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
            KeypadKeyView(digit: digit, image: displayedKeys[digit])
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
            if draftImage != nil {
                HStack(spacing: 7) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.5))
                    Text(loc.t("passcode_editor_apply_hint"))
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.white.opacity(0.6))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 4)
            } else if let theme = passcode.selectedTheme {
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
            .disabled(passcode.applying || passcode.selectedTheme == nil || draftImage != nil)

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
                    .scaledToFill()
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
        .clipShape(Circle())
    }
}
