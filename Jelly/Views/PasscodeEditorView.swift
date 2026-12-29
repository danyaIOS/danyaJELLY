//
//  PasscodeEditorView.swift
//  Jelly
//
//  Custom passcode theme editor: pick a picture from Photos, optionally remove
//  its background, choose circular slices or the whole picture on each key,
//  preview the keypad live and save the result as a theme.
//

import SwiftUI
import UIKit

struct PasscodeEditorView: View {
    @EnvironmentObject private var loc: Localizer
    @ObservedObject var passcode: PasscodeStore
    let onClose: () -> Void

    @State private var image: UIImage?
    @State private var sliced = true
    @State private var name = ""
    @State private var previewKeys: [String: UIImage] = [:]
    @State private var renderingPreview = false
    @State private var renderToken = 0
    @State private var showPicker = false
    @State private var removingBackground = false
    @State private var bgNotice = false
    @State private var saving = false
    @State private var alert: StoreAlert?

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    imageCard
                    if image != nil {
                        photoActions
                    }
                    modeSection
                    nameSection
                    previewSection
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 12)
            }
        }
        .safeAreaInset(edge: .bottom) { saveBar }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showPicker) {
            PhotoPicker { picked in
                showPicker = false
                guard let picked else { return }
                image = picked
                removingBackground = false
                bgNotice = false
                renderToken &+= 1
            }
            .ignoresSafeArea()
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
        .task(id: renderToken) {
            await renderPreview()
        }
    }

    // MARK: - Header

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
                Text(loc.t("passcode_editor_title"))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(loc.t("passcode_editor_sub"))
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Picture

    private var imageCard: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .frame(height: 276)
                    .overlay {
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
            } else {
                Button {
                    JellyHaptics.soft()
                    showPicker = true
                } label: {
                    VStack(spacing: 10) {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundColor(.white.opacity(0.7))
                        Text(loc.t("passcode_editor_pick"))
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundColor(.white)
                        Text(loc.t("passcode_editor_pick_sub"))
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(.white.opacity(0.52))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 30)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 276)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.985, hapticOnPress: false))
            }
        }
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.12, green: 0.12, blue: 0.14),
                    Color(red: 0.05, green: 0.05, blue: 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.22), value: image != nil)
    }

    private var photoActions: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    JellyHaptics.soft()
                    showPicker = true
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "photo.on.rectangle")
                        Text(loc.t("passcode_editor_change"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellySecondaryButtonStyle())
                .disabled(removingBackground)

                Button {
                    removeBackground()
                } label: {
                    HStack(spacing: 7) {
                        if removingBackground {
                            ProgressView().tint(.white).scaleEffect(0.75)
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
            if bgNotice {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(loc.t("passcode_editor_bg_removed"))
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundColor(JellyPalette.ok)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: bgNotice)
    }

    // MARK: - Key style

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(loc.t("passcode_editor_mode_title").uppercased())
                .font(.system(size: 11, weight: .bold))
                .kerning(1.2)
                .foregroundColor(.white.opacity(0.42))
                .padding(.leading, 4)
            VStack(spacing: 10) {
                modeCard(
                    target: true,
                    icon: "circle.grid.3x3.fill",
                    titleKey: "passcode_editor_mode_circles",
                    subtitleKey: "passcode_editor_mode_circles_sub"
                )
                modeCard(
                    target: false,
                    icon: "photo.fill",
                    titleKey: "passcode_editor_mode_full",
                    subtitleKey: "passcode_editor_mode_full_sub"
                )
            }
        }
    }

    private func modeCard(target: Bool, icon: String, titleKey: String, subtitleKey: String) -> some View {
        let selected = sliced == target
        return Button {
            guard sliced != target else { return }
            JellyHaptics.selection()
            sliced = target
            renderToken &+= 1
        } label: {
            HStack(spacing: 12) {
                ToolIconTile(
                    icon: icon,
                    colors: selected
                        ? JellyAccent.pair(.plum)
                        : [JellyPalette.gray.opacity(0.8), JellyPalette.gray.opacity(0.55)],
                    size: 40
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t(titleKey))
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text(loc.t(subtitleKey))
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(.white.opacity(0.55))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                ZStack {
                    Circle()
                        .strokeBorder(selected ? Color.white : Color.white.opacity(0.28), lineWidth: 1.5)
                        .frame(width: 22, height: 22)
                    if selected {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 12, height: 12)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(selected ? 0.09 : 0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(selected ? 0.55 : 0.10), lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(JellyPressableStyle(scale: 0.98, hapticOnPress: false))
        .animation(.easeInOut(duration: 0.18), value: selected)
    }

    // MARK: - Name

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(loc.t("passcode_editor_name_title").uppercased())
                .font(.system(size: 11, weight: .bold))
                .kerning(1.2)
                .foregroundColor(.white.opacity(0.42))
                .padding(.leading, 4)
            HStack(spacing: 10) {
                Image(systemName: "tag")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white.opacity(0.45))
                TextField(
                    "",
                    text: $name,
                    prompt: Text(loc.t("passcode_editor_name_placeholder")).foregroundColor(.white.opacity(0.42))
                )
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.white)
                .submitLabel(.done)
                if !name.isEmpty {
                    Button {
                        name = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 15)
            .frame(height: 48)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
        }
    }

    // MARK: - Preview

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(loc.t("passcode_editor_preview_section").uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .kerning(1.2)
                    .foregroundColor(.white.opacity(0.42))
                    .padding(.leading, 4)
                Spacer(minLength: 0)
                if renderingPreview && image != nil {
                    ProgressView()
                        .tint(.white.opacity(0.6))
                        .scaleEffect(0.7)
                }
            }
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    ForEach(0..<4, id: \.self) { _ in
                        Circle()
                            .fill(Color.white.opacity(0.22))
                            .frame(width: 11, height: 11)
                    }
                }
                .padding(.top, 2)
                if image == nil {
                    VStack(spacing: 8) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(.white.opacity(0.28))
                        Text(loc.t("passcode_editor_preview_empty"))
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(.white.opacity(0.5))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 20)
                    }
                    .padding(.vertical, 26)
                } else {
                    VStack(spacing: 10) {
                        ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { row in
                            HStack(spacing: 10) {
                                ForEach(row, id: \.self) { digit in
                                    previewKey("\(digit)")
                                }
                            }
                        }
                        HStack(spacing: 10) {
                            Color.clear.frame(width: 58, height: 58)
                            previewKey("0")
                            Color.clear.frame(width: 58, height: 58)
                        }
                    }
                    .opacity(renderingPreview && previewKeys.isEmpty ? 0.35 : 1)
                    .animation(.easeInOut(duration: 0.18), value: previewKeys.isEmpty)
                }
            }
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .jellyGlass(cornerRadius: 24, tint: Color.white.opacity(0.03))
        }
    }

    private func previewKey(_ digit: String) -> some View {
        KeypadKeyView(digit: digit, image: previewKeys[digit])
            .frame(width: 58, height: 58)
    }

    // MARK: - Save

    private var saveBar: some View {
        VStack(spacing: 8) {
            if image == nil {
                Text(loc.t("passcode_editor_no_image"))
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.5))
            }
            Button {
                save()
            } label: {
                HStack(spacing: 8) {
                    if saving {
                        ProgressView().tint(.black)
                        Text(loc.t("passcode_editor_saving"))
                    } else {
                        Image(systemName: "square.and.arrow.down")
                        Text(loc.t("passcode_editor_save"))
                    }
                }
            }
            .buttonStyle(JellyPrimaryButtonStyle())
            .disabled(saving || removingBackground || image == nil)
            .opacity(image == nil ? 0.55 : 1)
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(
            LinearGradient(
                colors: [Color.clear, JellyPalette.black.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - Actions

    private func renderPreview() async {
        guard let image else {
            previewKeys = [:]
            renderingPreview = false
            return
        }
        renderingPreview = true
        let mode = sliced
        let keysData = await Task.detached(priority: .userInitiated) {
            PasscodeThemeRenderer.keyImages(from: image, sliced: mode)
        }.value
        guard !Task.isCancelled else { return }
        var keys: [String: UIImage] = [:]
        for (digit, data) in keysData {
            if let rendered = UIImage(data: data) {
                keys[digit] = rendered
            }
        }
        previewKeys = keys
        renderingPreview = false
    }

    private func removeBackground() {
        guard let image, !removingBackground else { return }
        guard PasscodeBackgroundRemover.isAvailable else {
            alert = StoreAlert(titleKey: "passcode_editor_bg_unavailable", messageKey: nil, detail: nil)
            return
        }
        JellyHaptics.soft()
        removingBackground = true
        bgNotice = false
        Task {
            let result = await PasscodeBackgroundRemover.removeBackground(from: image)
            removingBackground = false
            if let result {
                self.image = result
                renderToken &+= 1
                JellyHaptics.success()
                withAnimation(.easeInOut(duration: 0.2)) { bgNotice = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                    withAnimation(.easeInOut(duration: 0.25)) { bgNotice = false }
                }
            } else {
                JellyHaptics.error()
                alert = StoreAlert(titleKey: "passcode_editor_bg_failed", messageKey: nil, detail: nil)
            }
        }
    }

    private func save() {
        guard let image, !saving else { return }
        JellyHaptics.soft()
        saving = true
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let themeName = trimmed.isEmpty ? loc.t("passcode_editor_name_default") : trimmed
        let mode = sliced
        let store = passcode
        Task {
            let result = await store.createCustomTheme(name: themeName, image: image, sliced: mode)
            saving = false
            switch result {
            case .success:
                JellyHaptics.success()
                onClose()
            case .failure(let error):
                JellyHaptics.error()
                alert = StoreAlert(titleKey: "passcode_editor_save_failed", messageKey: nil, detail: error.localizedDescription)
            }
        }
    }
}
