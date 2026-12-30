//
//  PasscodeHubView.swift
//  Jelly
//
//  Passcode customization: a menu of catalog, library, photo editing and key
//  style actions (reference layout in Jelly's own style), an interactive
//  lockscreen-style keypad preview, and apply / restore actions.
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
    @State private var activeSheet: ActiveSheet?
    @State private var importing = false
    @State private var entered = false
    @State private var deleteConfirmID: String?

    @State private var draftImage: UIImage?
    @State private var draftPreviewImage: UIImage?
    @State private var draftSliced = false
    @State private var draftZoom: CGFloat = 1
    @State private var draftOffset: CGSize = .zero
    @State private var draftName = ""
    @State private var removingBackground = false
    @State private var savingTheme = false
    @State private var loadingPhoto = false
    @State private var showDraftPrompt = false
    @State private var afterSaveAction: AfterSaveAction?

    private enum Screen {
        case hub
        case catalog
        case library
    }

    private enum ActiveSheet: Identifiable {
        case importer
        case photoPicker
        case save
        case export(URL)

        var id: String {
            switch self {
            case .importer: return "importer"
            case .photoPicker: return "photoPicker"
            case .save: return "save"
            case .export(let url): return "export-\(url.lastPathComponent)"
            }
        }
    }

    private enum AfterSaveAction {
        case close
        case apply
    }

    private var tendiesType: UTType {
        UTType(filenameExtension: "passthm") ?? .data
    }

    var body: some View {
        ZStack {
            JellyBackground()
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
        .sheet(item: $activeSheet, onDismiss: { afterSaveAction = nil }) { sheet in
            sheetContent(sheet)
        }
        .confirmationDialog(
            loc.t("passcode_draft_prompt_title"),
            isPresented: $showDraftPrompt,
            titleVisibility: .visible
        ) {
            Button(loc.t("passcode_draft_prompt_save")) {
                afterSaveAction = .close
                activeSheet = .save
            }
            Button(loc.t("passcode_draft_prompt_discard"), role: .destructive) {
                clearDraft()
                onClose()
            }
            Button(loc.t("common_cancel"), role: .cancel) {}
        } message: {
            Text(loc.t("passcode_draft_prompt_message"))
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

    @ViewBuilder
    private func sheetContent(_ sheet: ActiveSheet) -> some View {
        switch sheet {
        case .importer:
            DocumentPicker(
                contentTypes: [tendiesType, .zip],
                onPick: { urls in
                    activeSheet = nil
                    if let url = urls.first { importFile(url) }
                },
                onCancel: { activeSheet = nil }
            )
            .ignoresSafeArea()
        case .photoPicker:
            PhotoPicker(
                onPick: { image in handlePicked(image) },
                onDismiss: { activeSheet = nil }
            )
            .ignoresSafeArea()
            .interactiveDismissDisabled(true)
        case .save:
            PasscodeSaveSheet(initialName: draftName) { name in
                let saved = await saveDraft(name: name)
                if saved {
                    let action = afterSaveAction
                    afterSaveAction = nil
                    activeSheet = nil
                    if let action {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            switch action {
                            case .close:
                                onClose()
                            case .apply:
                                passcode.applySelected(engine: engine)
                            }
                        }
                    }
                }
                return saved
            }
            .environmentObject(loc)
            .jellySheetDetents()
        case .export(let url):
            DocumentExporter(url: url) {
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
                activeSheet = nil
            }
            .ignoresSafeArea()
            .interactiveDismissDisabled(true)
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
                    passcodeTile(
                        icon: "square.stack.3d.up.fill",
                        colors: JellyAccent.pair(.indigo),
                        title: loc.t("passcode_library_title"),
                        subtitle: passcode.themes.isEmpty
                            ? loc.t("passcode_library_empty")
                            : loc.f("passcode_library_count_fmt", passcode.themes.count)
                    ) {
                        go(.library)
                    }
                    passcodeTile(
                        icon: "tray.and.arrow.down.fill",
                        colors: JellyAccent.pair(.teal),
                        title: loc.t("passcode_import"),
                        subtitle: importing ? loc.t("catalog_downloading") : loc.t("passcode_import_sub")
                    ) {
                        guard !importing else { return }
                        JellyHaptics.soft()
                        activeSheet = .importer
                    }
                }
                .opacity(entered ? 1 : 0)
                .offset(y: entered ? 0 : 14)
                .animation(.easeOut(duration: 0.36).delay(0.08), value: entered)

                sectionLabel(loc.t("passcode_editor_title"))
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 14)
                    .animation(.easeOut(duration: 0.36).delay(0.1), value: entered)
                customTilesGrid
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 14)
                    .animation(.easeOut(duration: 0.36).delay(0.12), value: entered)

                previewHeader
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 14)
                    .animation(.easeOut(duration: 0.36).delay(0.14), value: entered)
                previewSection
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 14)
                    .animation(.easeOut(duration: 0.36).delay(0.16), value: entered)
                actionsSection
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 14)
                    .animation(.easeOut(duration: 0.36).delay(0.18), value: entered)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .onAppear { entered = true }
        .sheet(item: $passcode.guide) { guide in
            PasscodeGuideSheet(guide: guide)
                .environmentObject(loc)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                JellyHaptics.soft()
                if draftImage != nil {
                    showDraftPrompt = true
                } else {
                    onClose()
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .jellyGlassCircle(tint: Color.white.opacity(0.06), interactive: true)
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

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 11.5, weight: .bold))
            .kerning(1.1)
            .foregroundColor(.white.opacity(0.45))
            .padding(.leading, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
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
            .jellyGlass(cornerRadius: 26, tint: JellyAccent.blue.opacity(0.10), interactive: true)
        }
        .buttonStyle(JellyPressableStyle(scale: 0.98))
    }

    private var customTilesGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            passcodeTile(
                icon: draftImage == nil ? "photo.badge.plus" : "photo.on.rectangle",
                colors: JellyAccent.pair(.amber),
                title: loc.t(draftImage == nil ? "passcode_editor_add_image" : "passcode_editor_replace_image"),
                subtitle: loadingPhoto
                    ? loc.t("passcode_editor_photo_loading")
                    : loc.t(draftImage == nil ? "passcode_tile_photo_sub" : "passcode_tile_photo_change_sub")
            ) {
                openPhotoPicker()
            }
            passcodeTile(
                icon: "wand.and.stars",
                colors: JellyAccent.pair(.red),
                title: loc.t("passcode_editor_remove_bg"),
                subtitle: removingBackground
                    ? loc.t("passcode_editor_removing_bg")
                    : loc.t("passcode_tile_bg_sub")
            ) {
                removeDraftBackground()
            }
            if let theme = passcode.selectedTheme {
                passcodeTile(
                    icon: "square.and.arrow.up",
                    colors: JellyAccent.pair(.teal),
                    title: loc.t("passcode_export"),
                    subtitle: loc.t("passcode_export_sub")
                ) {
                    exportTheme(theme)
                }
            }
            if draftImage != nil {
                passcodeTile(
                    icon: "trash.fill",
                    colors: JellyAccent.pair(.slate),
                    title: loc.t("passcode_editor_discard"),
                    subtitle: loc.t("passcode_tile_remove_sub"),
                    titleColor: JellyPalette.error
                ) {
                    JellyHaptics.soft()
                    clearDraft()
                }
            }
        }
    }

    private func passcodeTile(
        icon: String,
        colors: [Color],
        title: String,
        subtitle: String,
        titleColor: Color = .white,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                ToolIconTile(icon: icon, colors: colors, size: 40)
                Spacer(minLength: 12)
                Text(title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(titleColor)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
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
            .frame(maxWidth: .infinity, minHeight: 128, alignment: .leading)
            .jellyGlass(cornerRadius: 22, tint: Color.white.opacity(0.035), interactive: true)
        }
        .buttonStyle(JellyPressableStyle(scale: 0.975))
    }

    // MARK: - Preview

    private var displayedThemeName: String? {
        if draftImage != nil {
            let trimmed = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? loc.t("passcode_editor_draft_badge") : trimmed
        }
        return passcode.selectedTheme?.name
    }

    private var previewHeader: some View {
        HStack(spacing: 8) {
            Text(loc.t("passcode_preview_section").uppercased())
                .font(.system(size: 11.5, weight: .bold))
                .kerning(1.1)
                .foregroundColor(.white.opacity(0.45))
                .padding(.leading, 4)
            Spacer(minLength: 4)
            if let name = displayedThemeName {
                Text(name)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.75))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .jellyGlassCapsule(tint: Color.white.opacity(0.04))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
            }
            HStack(spacing: 5) {
                Image(systemName: "iphone")
                    .font(.system(size: 9.5, weight: .semibold))
                Text(DeviceCatalog.current.modelName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundColor(.white.opacity(0.75))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .jellyGlassCapsule(tint: Color.white.opacity(0.04))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
            .layoutPriority(1)
        }
    }

    private var previewSection: some View {
        let style: PasscodeKeypadPreview.Style
        var background: UIImage?
        if draftImage != nil, let preview = draftPreviewImage {
            if draftSliced {
                style = .translucent
                background = preview
            } else {
                style = .wholePhoto(preview)
            }
        } else if let theme = passcode.selectedTheme {
            if let photo = passcode.backgroundImage(for: theme) {
                if theme.slicedKeys == false {
                    style = .wholePhoto(photo)
                } else {
                    style = .translucent
                    background = photo
                }
            } else if let artwork = passcode.selectedArtwork {
                // Show catalog artwork the same way the editor does: one whole
                // picture with round glass keys on top, never cut into pieces.
                style = .translucent
                background = artwork
            } else {
                style = .themeKeys(passcode.selectedKeys)
            }
        } else {
            style = .translucent
        }
        return VStack(spacing: 10) {
            PasscodeKeypadPreview(
                style: style,
                backgroundImage: background,
                editable: draftImage != nil && draftSliced,
                zoom: $draftZoom,
                offset: $draftOffset
            )
            .overlay {
                if removingBackground {
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(Color.black.opacity(0.5))
                        VStack(spacing: 8) {
                            ProgressView().tint(.white)
                            Text(loc.t("passcode_editor_removing_bg"))
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                }
            }
            if draftImage != nil {
                HStack(spacing: 8) {
                    draftModeButton(
                        icon: "circle.grid.3x3.fill",
                        title: loc.t("passcode_mode_slice"),
                        selected: draftSliced
                    ) {
                        setDraftMode(sliced: true)
                    }
                    draftModeButton(
                        icon: "photo.fill",
                        title: loc.t("passcode_mode_whole"),
                        selected: !draftSliced
                    ) {
                        setDraftMode(sliced: false)
                    }
                }
            } else if let theme = passcode.selectedTheme,
                      passcode.backgroundImage(for: theme) != nil || !passcode.selectedKeys.isEmpty {
                Button {
                    beginEditingSelectedTheme(theme)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 12, weight: .semibold))
                        Text(loc.t("passcode_edit_theme"))
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .jellyGlass(cornerRadius: 16, tint: Color.white.opacity(0.05), interactive: true)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.97))
                .accessibilityLabel(loc.t("passcode_edit_theme"))
            }
        }
        .frame(maxWidth: 270)
        .frame(maxWidth: .infinity)
    }

    private func draftModeButton(
        icon: String,
        title: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(selected ? .white : .white.opacity(0.72))
            .padding(.horizontal, 8)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 44)
            .jellyGlass(cornerRadius: 16, tint: selected ? Color.white.opacity(0.10) : Color.white.opacity(0.03), interactive: true)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(selected ? 0.45 : 0.12), lineWidth: selected ? 1.4 : 1)
            )
        }
        .buttonStyle(JellyPressableStyle(scale: 0.96))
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
                if draftImage != nil {
                    applyDraft()
                } else {
                    passcode.applySelected(engine: engine)
                }
            } label: {
                HStack(spacing: 8) {
                    if passcode.applying {
                        ProgressView().tint(.white)
                        Text(loc.t("passcode_applying"))
                    } else {
                        Image(systemName: "lock.open.fill")
                        Text(loc.t("passcode_apply"))
                    }
                }
            }
            .buttonStyle(JellyPrimaryButtonStyle(
                colors: JellyAccent.actionPair,
                textColor: .white
            ))
            .disabled(passcode.applying)
            .opacity(draftImage == nil && passcode.selectedTheme == nil ? 0.6 : 1)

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

            if draftImage != nil {
                Button {
                    JellyHaptics.soft()
                    clearDraft()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "xmark")
                        Text(loc.t("passcode_exit_editor"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellySecondaryButtonStyle())
                .disabled(passcode.applying)
            }
        }
    }

    // MARK: - Draft editing

    private func openPhotoPicker() {
        guard !loadingPhoto, !removingBackground else { return }
        JellyHaptics.soft()
        loadingPhoto = true
        activeSheet = .photoPicker
    }

    private func handlePicked(_ image: UIImage?) {
        loadingPhoto = false
        guard let image else { return }
        setDraftImage(PasscodeImageTools.prepare(image))
        draftSliced = false
        draftName = ""
        draftZoom = 1
        draftOffset = .zero
        removingBackground = false
    }

    /// Keeps the full-resolution picture for rendering and a downscaled copy
    /// for the live preview, so pinch and pan stay light on the GPU.
    private func setDraftImage(_ image: UIImage?) {
        draftImage = image
        draftPreviewImage = image.map { PasscodeImageTools.prepare($0, maxDimension: 800) }
    }

    private func clearDraft() {
        setDraftImage(nil)
        draftName = ""
        draftSliced = false
        draftZoom = 1
        draftOffset = .zero
        removingBackground = false
        loadingPhoto = false
    }

    /// Loads the selected theme's artwork into the editor so a catalog or
    /// saved theme can be cropped, re-sliced and applied/saved as a custom one.
    private func beginEditingSelectedTheme(_ theme: PasscodeTheme) {
        let source: UIImage?
        if let background = passcode.backgroundImage(for: theme) {
            source = background
        } else {
            source = PasscodeThemeRenderer.composeCanvas(keys: passcode.selectedKeys)
        }
        guard let source else {
            JellyHaptics.warning()
            passcode.alert = StoreAlert(titleKey: "passcode_editor_no_image", messageKey: nil, detail: nil)
            return
        }
        JellyHaptics.soft()
        setDraftImage(PasscodeImageTools.prepare(source))
        draftName = theme.name
        draftSliced = theme.backgroundFile != nil ? (theme.slicedKeys ?? true) : true
        draftZoom = 1
        draftOffset = .zero
        removingBackground = false
    }

    private func setDraftMode(sliced: Bool) {
        guard draftImage != nil, draftSliced != sliced else { return }
        JellyHaptics.selection()
        if !sliced {
            if let rendered = renderedDraftImage() {
                setDraftImage(rendered)
            }
            draftZoom = 1
            draftOffset = .zero
        }
        draftSliced = sliced
        if sliced {
            draftZoom = 1
            draftOffset = .zero
        }
    }

    /// The draft picture with the preview pinch/pan transform baked in.
    private func renderedDraftImage() -> UIImage? {
        guard let draftImage else { return nil }
        let transformed = abs(draftZoom - 1) > 0.002
            || abs(draftOffset.width) > 0.001
            || abs(draftOffset.height) > 0.001
        guard transformed else { return draftImage }
        return PasscodeImageTools.baked(draftImage, zoom: draftZoom, offset: draftOffset)
    }

    /// Applies the theme built from the draft picture without saving it to
    /// «Мои темы».
    private func applyDraft() {
        guard !passcode.applying, !removingBackground else { return }
        guard let source = renderedDraftImage() else { return }
        JellyHaptics.soft()
        let sliced = draftSliced
        let keys = PasscodeThemeRenderer.keyImages(from: source, sliced: sliced)
        guard !keys.isEmpty else {
            passcode.alert = StoreAlert(titleKey: "passcode_apply_failed", messageKey: nil, detail: nil)
            return
        }
        let trimmed = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        let themeName = trimmed.isEmpty ? loc.t("passcode_editor_name_default") : trimmed
        passcode.applyDraftTheme(name: themeName, keys: keys, engine: engine) {
            clearDraft()
        }
    }

    private func removeDraftBackground() {
        guard !removingBackground else { return }
        guard let draftImage else {
            JellyHaptics.warning()
            passcode.alert = StoreAlert(titleKey: "passcode_editor_no_image", messageKey: nil, detail: nil)
            return
        }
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
                self.setDraftImage(result)
                JellyHaptics.success()
            } else {
                JellyHaptics.error()
                passcode.alert = StoreAlert(titleKey: "passcode_editor_bg_failed", messageKey: nil, detail: nil)
            }
        }
    }

    private func saveDraft(name: String) async -> Bool {
        guard let source = renderedDraftImage(), !savingTheme, !removingBackground else { return false }
        let sliced = draftSliced
        let keys = PasscodeThemeRenderer.keyImages(from: source, sliced: sliced)
        guard !keys.isEmpty else { return false }
        let preview = PasscodeThemeRenderer.previewImage(keys: keys, sliced: sliced)
        // PNG keeps transparency after background removal; downscaled since
        // this copy is only used for the interactive preview background.
        let backgroundPreview = PasscodeImageTools.prepare(source, maxDimension: 900)
        let background = backgroundPreview.pngData()
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let themeName = trimmed.isEmpty ? loc.t("passcode_editor_name_default") : trimmed
        savingTheme = true
        let result = await passcode.createCustomTheme(
            name: themeName,
            keys: keys,
            previewData: preview,
            backgroundData: background,
            sliced: sliced
        )
        savingTheme = false
        if case .success = result {
            JellyHaptics.success()
            clearDraft()
            return true
        }
        JellyHaptics.error()
        return false
    }

    // MARK: - Library

    private var libraryScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Button {
                        JellyHaptics.soft()
                        deleteConfirmID = nil
                        go(.hub)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 40, height: 40)
                            .jellyGlassCircle(tint: Color.white.opacity(0.06), interactive: true)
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
                    Text(loc.t("passcode_library_hint"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.45))
                        .padding(.leading, 4)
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
        let isDeleting = deleteConfirmID == theme.id
        return VStack(spacing: 8) {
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
                if isDeleting {
                    deleteOverlay(theme)
                }
            }
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(
                        isDeleting
                            ? JellyPalette.error.opacity(0.85)
                            : Color.white.opacity(selected ? 0.7 : 0.12),
                        lineWidth: isDeleting ? 2 : (selected ? 1.5 : 1)
                    )
            )
            .overlay(alignment: .topTrailing) {
                if selected && !isDeleting {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.6), radius: 3, x: 0, y: 1)
                        .padding(6)
                }
            }
            .overlay(alignment: .topLeading) {
                if !isDeleting {
                    Button {
                        exportTheme(theme)
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white.opacity(0.9))
                            .frame(width: 27, height: 27)
                            .background(Color.black.opacity(0.5), in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(JellyPressableStyle(scale: 0.88, hapticOnPress: false))
                    .padding(6)
                    .accessibilityLabel(loc.t("passcode_export"))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .onTapGesture {
                guard !isDeleting else { return }
                passcode.select(theme)
            }
            .onLongPressGesture(minimumDuration: 0.25) {
                JellyHaptics.medium()
                withAnimation(.easeInOut(duration: 0.14)) {
                    deleteConfirmID = theme.id
                }
            }
            Text(theme.name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.9))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(height: 30, alignment: .top)
        }
        .animation(.easeInOut(duration: 0.14), value: isDeleting)
    }

    private func deleteOverlay(_ theme: PasscodeTheme) -> some View {
        ZStack {
            Color.black.opacity(0.6)
            VStack(spacing: 8) {
                Button {
                    JellyHaptics.medium()
                    passcode.delete(theme)
                    deleteConfirmID = nil
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(loc.t("common_delete"))
                    }
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 16)
                    .background(JellyPalette.error.opacity(0.95), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.94))

                Button {
                    withAnimation(.easeInOut(duration: 0.12)) {
                        deleteConfirmID = nil
                    }
                } label: {
                    Text(loc.t("common_cancel"))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.8))
                        .padding(.vertical, 4)
                        .padding(.horizontal, 10)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.92))
            }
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

    private func exportTheme(_ theme: PasscodeTheme) {
        JellyHaptics.soft()
        let source = passcode.archiveURL(for: theme)
        let fm = FileManager.default
        guard fm.fileExists(atPath: source.path) else {
            passcode.alert = StoreAlert(titleKey: "passcode_export_failed", messageKey: nil, detail: nil)
            return
        }
        let dir = fm.temporaryDirectory.appendingPathComponent("jelly-export-\(UUID().uuidString)", isDirectory: true)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let destination = dir.appendingPathComponent(sanitizedThemeName(theme.name) + ".passthm")
            try fm.copyItem(at: source, to: destination)
            activeSheet = .export(destination)
        } catch {
            JellyHaptics.error()
            passcode.alert = StoreAlert(titleKey: "passcode_export_failed", messageKey: nil, detail: error.localizedDescription)
        }
    }

    private func sanitizedThemeName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let invalid = CharacterSet(charactersIn: "/\\:*?\"<>|\n\r")
        let cleaned = trimmed.components(separatedBy: invalid).joined(separator: "_")
        return cleaned.isEmpty ? "theme" : String(cleaned.prefix(60))
    }
}

// MARK: - Interactive keypad preview

private struct PasscodeKeypadPreview: View {
    enum Style {
        /// Frosted translucent circles over the picture background.
        case translucent
        /// The whole picture inside every key.
        case wholePhoto(UIImage)
        /// Key artwork of a downloaded theme.
        case themeKeys([String: UIImage])
    }

    let style: Style
    let backgroundImage: UIImage?
    let editable: Bool
    @Binding var zoom: CGFloat
    @Binding var offset: CGSize

    @State private var pinchStartZoom: CGFloat?
    @State private var dragStartOffset: CGSize?

    var body: some View {
        Color.clear
            .aspectRatio(915.0 / 1148.0, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let cellW = w / 3
                    let cellH = h / 4
                    let side = min(cellW, cellH) * 0.80
                    let cardSize = CGSize(width: w, height: h)
                    ZStack {
                        previewBackground(w: w, h: h)
                        VStack(spacing: 0) {
                            ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { row in
                                HStack(spacing: 0) {
                                    ForEach(row, id: \.self) { digit in
                                        keyButton("\(digit)", side: side, cardSize: cardSize)
                                    }
                                }
                                .frame(height: cellH)
                            }
                            HStack(spacing: 0) {
                                Color.clear
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                keyButton("0", side: side, cardSize: cardSize)
                                Color.clear
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                            .frame(height: cellH)
                        }
                        .frame(width: w, height: h)
                    }
                    .frame(width: w, height: h)
                    .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .simultaneousGesture(magnifyGesture, including: editable ? .all : .subviews)
                    .simultaneousGesture(dragGesture(w: w, h: h), including: editable ? .all : .subviews)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.45), radius: 16, x: 0, y: 10)
                }
            }
    }

    private var magnifyGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                guard editable else { return }
                if pinchStartZoom == nil { pinchStartZoom = zoom }
                let base = pinchStartZoom ?? zoom
                zoom = min(max(base * value, 0.3), 4)
            }
            .onEnded { _ in
                guard editable else { return }
                pinchStartZoom = nil
                JellyHaptics.soft()
            }
    }

    private func dragGesture(w: CGFloat, h: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard editable else { return }
                if dragStartOffset == nil { dragStartOffset = offset }
                let base = dragStartOffset ?? offset
                let nx = base.width + value.translation.width / max(w, 1)
                let ny = base.height + value.translation.height / max(h, 1)
                offset = CGSize(
                    width: min(max(nx, -0.9), 0.9),
                    height: min(max(ny, -0.9), 0.9)
                )
            }
            .onEnded { _ in dragStartOffset = nil }
    }

    @ViewBuilder
    private func previewBackground(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.12, green: 0.12, blue: 0.14),
                    Color(red: 0.05, green: 0.05, blue: 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let backgroundImage {
                Image(uiImage: backgroundImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: w, height: h)
                    .scaleEffect(zoom)
                    .offset(x: offset.width * w, y: offset.height * h)
                    .frame(width: w, height: h)
                    .clipped()
            }
        }
    }

    private func keyButton(_ digit: String, side: CGFloat, cardSize: CGSize) -> some View {
        Button {
            // Feedback fires on touch-down in PasscodeLiquidKeyStyle, like the
            // system keypad, so the release action stays silent.
        } label: {
            keyVisual(digit, side: side, cardSize: cardSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(PasscodeLiquidKeyStyle())
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityLabel(digit)
    }

    @ViewBuilder
    private func keyVisual(_ digit: String, side: CGFloat, cardSize: CGSize) -> some View {
        let cellSize = CGSize(width: cardSize.width / 3, height: cardSize.height / 4)
        switch style {
        case .translucent:
            ZStack {
                glassCircle(side: side)
                if backgroundImage != nil {
                    photoSlice(digit, side: side, cardSize: cardSize)
                    Circle()
                        .fill(Color.white.opacity(0.10))
                }
            }
            .frame(width: side, height: side)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
            )
        case .wholePhoto(let photo):
            ZStack {
                glassCircle(side: side)
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFit()
                    .padding(side * 0.15)
                    .opacity(0.90)
            }
            .frame(width: side, height: side)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
            )
        case .themeKeys(let keys):
            // Theme keys are slices of one keypad-sized image (305×287 each);
            // the 0 row is a single wide strip. Each slice is clipped to its
            // round key at native cell scale, so the artwork stays aligned and
            // every key is a circle — picture inside glass buttons, never squares.
            ZStack {
                glassCircle(side: side)
                if digit == "0", bottomRowImage != nil {
                    if let bottomRow = bottomRowImage {
                        ZStack {
                            Image(uiImage: bottomRow)
                                .resizable()
                                .scaledToFill()
                                .frame(width: cardSize.width, height: cellSize.height)
                        }
                        .frame(width: cellSize.width, height: cellSize.height)
                        .clipped()
                        .mask(
                            ZStack { Circle().frame(width: side, height: side) }
                                .frame(width: cellSize.width, height: cellSize.height)
                        )
                    }
                } else if let image = keys[digit] {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: cellSize.width, height: cellSize.height)
                        .clipped()
                        .mask(
                            ZStack { Circle().frame(width: side, height: side) }
                                .frame(width: cellSize.width, height: cellSize.height)
                        )
                }
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.50),
                                Color.white.opacity(0.10),
                                Color.white.opacity(0.24)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                    .frame(width: side, height: side)
            }
            .frame(width: cellSize.width, height: cellSize.height)
        }
    }

    /// The wide bottom-row artwork (all three columns in one image), when the
    /// selected theme ships one.
    private var bottomRowImage: UIImage? {
        guard case .themeKeys(let keys) = style,
              let zero = keys["0"],
              zero.size.height > 0,
              zero.size.width > zero.size.height * 1.8 else { return nil }
        return zero
    }

    /// Faint liquid-glass button face over photo-based theme artwork.
    @ViewBuilder
    private func themeKeyFace(side: CGFloat) -> some View {
        if #available(iOS 26.0, *) {
            Circle()
                .fill(Color.white.opacity(0.012))
                .frame(width: side, height: side)
                .glassEffect(.regular.tint(Color.white.opacity(0.03)), in: Circle())
        } else {
            ZStack {
                Circle().fill(Color.white.opacity(0.05))
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.18), Color.clear],
                            center: .topLeading,
                            startRadius: 0,
                            endRadius: max(side * 0.5, 1)
                        )
                    )
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.42),
                                Color.white.opacity(0.08),
                                Color.white.opacity(0.20)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .frame(width: side, height: side)
        }
    }

    /// The picture slice that sits on the button at this digit's keypad
    /// position — the same crop of the lockscreen picture behind it, so the
    /// image shows on top of the button seamlessly.
    @ViewBuilder
    private func photoSlice(_ digit: String, side: CGFloat, cardSize: CGSize) -> some View {
        if let backgroundImage {
            let position = gridPosition(for: digit)
            let cellW = cardSize.width / 3
            let cellH = cardSize.height / 4
            let centerX = (CGFloat(position.col) + 0.5) * cellW
            let centerY = (CGFloat(position.row) + 0.5) * cellH
            let dx = offset.width * cardSize.width
            let dy = offset.height * cardSize.height
            ZStack {
                Image(uiImage: backgroundImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: cardSize.width, height: cardSize.height)
                    .scaleEffect(zoom)
                    .offset(
                        x: dx + cardSize.width / 2 - centerX,
                        y: dy + cardSize.height / 2 - centerY
                    )
            }
            .frame(width: side, height: side)
            .clipShape(Circle())
        }
    }

    private func gridPosition(for digit: String) -> (row: Int, col: Int) {
        if digit == "0" { return (3, 1) }
        let value = (Int(digit) ?? 1) - 1
        return (value / 3, value % 3)
    }

    /// Adaptive glass key face: real Liquid Glass on iOS 26+, light refracted
    /// gradient on older systems (no material blur per key, so the preview
    /// stays 60 fps even while pinching the photo).
    @ViewBuilder
    private func glassCircle(side: CGFloat) -> some View {
        if #available(iOS 26.0, *) {
            Circle()
                .fill(Color.white.opacity(0.015))
                .frame(width: side, height: side)
                .glassEffect(.regular.tint(Color.white.opacity(0.05)), in: Circle())
        } else {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.22),
                                Color.white.opacity(0.07),
                                Color.white.opacity(0.13)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.26), Color.clear],
                            center: .topLeading,
                            startRadius: 0,
                            endRadius: max(side * 0.55, 1)
                        )
                    )
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.55),
                                Color.white.opacity(0.12),
                                Color.white.opacity(0.26)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .frame(width: side, height: side)
        }
    }
}

/// Press response for passcode preview keys: the key sinks and bends light like
/// a glass dome, with a crisp haptic on touch-down instead of on release.
private struct PasscodeLiquidKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .scaleEffect(pressed ? 0.90 : 1)
            .brightness(pressed ? 0.07 : 0)
            .overlay {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(pressed ? 0.46 : 0),
                                Color.white.opacity(pressed ? 0.16 : 0),
                                Color.clear
                            ],
                            center: .topLeading,
                            startRadius: 0,
                            endRadius: 90
                        )
                    )
                    .blendMode(.screen)
                    .allowsHitTesting(false)
            }
            .shadow(color: Color.white.opacity(pressed ? 0.24 : 0), radius: pressed ? 12 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: pressed)
            .onChange(of: pressed) { isPressed in
                if isPressed { JellyHaptics.glass() }
            }
    }
}

// MARK: - Save theme sheet

private struct PasscodeSaveSheet: View {
    @EnvironmentObject private var loc: Localizer
    @Environment(\.dismiss) private var dismiss
    let onSave: (String) async -> Bool

    @State private var name: String
    @State private var saving = false
    @State private var errorText: String?

    init(initialName: String, onSave: @escaping (String) async -> Bool) {
        self.onSave = onSave
        _name = State(initialValue: initialName)
    }

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    ToolIconTile(icon: "square.and.arrow.down.fill", colors: JellyAccent.pair(.plum), size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc.t("passcode_editor_save"))
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(.white)
                        Text(loc.t("passcode_save_sheet_sub"))
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(.white.opacity(0.55))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                TextField(
                    "",
                    text: $name,
                    prompt: Text(loc.t("passcode_editor_name_placeholder")).foregroundColor(.white.opacity(0.42))
                )
                .font(.system(size: 15.5, weight: .medium))
                .foregroundColor(.white)
                .submitLabel(.done)
                .onSubmit { if !saving { save() } }
                .padding(.horizontal, 15)
                .frame(height: 48)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
                if let errorText {
                    Text(errorText)
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundColor(JellyPalette.error)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                HStack(spacing: 10) {
                    Button {
                        JellyHaptics.soft()
                        dismiss()
                    } label: {
                        Text(loc.t("common_cancel"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellySecondaryButtonStyle())
                    .disabled(saving)

                    Button {
                        save()
                    } label: {
                        HStack(spacing: 8) {
                            if saving {
                                ProgressView().tint(.black)
                            } else {
                                Image(systemName: "square.and.arrow.down")
                            }
                            Text(loc.t(saving ? "passcode_editor_saving" : "passcode_editor_save"))
                        }
                    }
                    .buttonStyle(JellyPrimaryButtonStyle())
                    .disabled(saving)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
        guard !saving else { return }
        JellyHaptics.soft()
        saving = true
        errorText = nil
        let value = name
        Task {
            let ok = await onSave(value)
            saving = false
            if ok {
                JellyHaptics.success()
                dismiss()
            } else {
                JellyHaptics.error()
                errorText = loc.t("passcode_editor_save_failed")
            }
        }
    }
}
