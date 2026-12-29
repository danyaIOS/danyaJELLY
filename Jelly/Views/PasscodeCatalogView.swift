//
//  PasscodeCatalogView.swift
//  Jelly
//
//  Passcode theme catalog from the Cowabunga explore repository. Previews
//  fade in smoothly, the grid stays fluid and every theme can be downloaded
//  and selected right from its detail sheet.
//

import SwiftUI
import UIKit

struct PasscodeCatalogView: View {
    @EnvironmentObject private var loc: Localizer
    @ObservedObject var passcode: PasscodeStore
    let onBack: () -> Void

    @StateObject private var catalog = PasscodeCatalogStore()
    @State private var detailItem: PasscodeCatalogItem?

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            if catalog.isOfflineCopy {
                HStack(spacing: 6) {
                    Image(systemName: "wifi.slash")
                        .font(.system(size: 10, weight: .semibold))
                    Text(loc.t("catalog_offline_badge"))
                        .font(.system(size: 11.5, weight: .medium))
                }
                .foregroundColor(JellyPalette.brightGray)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.bottom, 4)
            }
            if catalog.items.isEmpty {
                VStack(spacing: 12) {
                    Spacer(minLength: 0)
                    ProgressView().tint(.white)
                    Text(loc.t("catalog_loading"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(catalog.items) { item in
                            PasscodeCatalogCell(
                                item: item,
                                inLibrary: passcode.themes.contains { $0.name == item.name && !$0.isImported }
                            ) {
                                JellyHaptics.soft()
                                detailItem = item
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 4)
                    .padding(.bottom, 18)
                }
            }
        }
        .onAppear { catalog.loadIfNeeded() }
        .sheet(item: $detailItem) { item in
            PasscodeThemeDetailSheet(item: item, passcode: passcode)
                .environmentObject(loc)
                .jellySheetLarge()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                JellyHaptics.soft()
                onBack()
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
            Text(loc.t("passcode_catalog_title"))
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if catalog.isRefreshing {
                ProgressView().tint(.white).scaleEffect(0.8)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }
}

private struct PasscodeCatalogCell: View {
    let item: PasscodeCatalogItem
    let inLibrary: Bool
    let onTap: () -> Void
    @State private var image: UIImage?

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.12, green: 0.12, blue: 0.14),
                            Color(red: 0.05, green: 0.05, blue: 0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .padding(6)
                            .transition(.opacity)
                    } else {
                        ProgressView()
                            .tint(.white.opacity(0.45))
                            .scaleEffect(0.65)
                    }
                }
                .frame(height: 200)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )
                .overlay(alignment: .topTrailing) {
                    if inLibrary {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.6), radius: 3, x: 0, y: 1)
                            .padding(5)
                    }
                }
                .animation(.easeInOut(duration: 0.22), value: image != nil)
                Text(item.name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(height: 32, alignment: .top)
            }
        }
        .buttonStyle(JellyPressableStyle(scale: 0.96, hapticOnPress: false))
        .task(id: item.previewURL?.absoluteString ?? item.id) {
            guard let url = item.previewURL else { return }
            if let cached = PasscodeImageLoader.shared.cached(for: url, maxPixel: 520) {
                image = cached
                return
            }
            image = await PasscodeImageLoader.shared.image(for: url, maxPixel: 520)
        }
    }
}

private struct PasscodeThemeDetailSheet: View {
    @EnvironmentObject private var loc: Localizer
    let item: PasscodeCatalogItem
    @ObservedObject var passcode: PasscodeStore
    @Environment(\.dismiss) private var dismiss

    @State private var preview: UIImage?
    @State private var previewLoading = true
    @State private var remoteSize: Int64?
    @State private var sizeLoading = true
    @State private var isDownloading = false
    @State private var errorText: String?
    @State private var showFullPreview = false

    private var existingTheme: PasscodeTheme? {
        passcode.themes.first { $0.name == item.name && !$0.isImported }
    }

    private var previewAspect: CGFloat {
        if let preview, preview.size.height > 0 { return max(0.4, min(1.5, preview.size.width / preview.size.height)) }
        return 9.0 / 19.5
    }

    private var previewSize: CGSize {
        let screen = UIScreen.main.bounds.size
        let maxWidth = min(screen.width * 0.58, 230)
        let maxHeight = min(screen.height * 0.48, 420)
        let aspect = previewAspect
        let width = min(maxWidth, maxHeight * aspect)
        return CGSize(width: max(120, width), height: max(120, width) / aspect)
    }

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 10) {
                    previewCard
                        .padding(.bottom, 8)
                    Text(item.name)
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                    if !item.creator.isEmpty {
                        Text(item.creator)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(.white.opacity(0.55))
                            .multilineTextAlignment(.center)
                    }
                    if !item.summary.isEmpty {
                        Text(item.summary)
                            .font(.system(size: 13, weight: .regular))
                            .foregroundColor(.white.opacity(0.7))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 6)
                    }
                    HStack(spacing: 9) {
                        Image(systemName: "internaldrive")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white.opacity(0.55))
                        Text(loc.t("catalog_size_label"))
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.65))
                        Spacer(minLength: 8)
                        Text(sizeText)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                    )
                    if let errorText {
                        Text(errorText)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(JellyPalette.error)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 12)
            }
        }
        .safeAreaInset(edge: .bottom) { actionArea }
        .preferredColorScheme(.dark)
        .task { prepare() }
        .fullScreenCover(isPresented: $showFullPreview) {
            if let preview {
                PasscodePreviewViewer(image: preview, title: item.name)
                    .environmentObject(loc)
            }
        }
    }

    private var sizeText: String {
        if existingTheme != nil { return loc.t("passcode_downloaded") }
        if let remoteSize { return TendiesStore.formattedSize(remoteSize) }
        return sizeLoading ? "…" : "—"
    }

    private var previewCard: some View {
        let size = previewSize
        return ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.12, green: 0.12, blue: 0.14),
                            Color(red: 0.05, green: 0.05, blue: 0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            if let preview {
                Image(uiImage: preview)
                    .resizable()
                    .scaledToFit()
                    .transition(.opacity)
            } else if previewLoading {
                ProgressView().tint(.white)
            } else {
                Image(systemName: "lock")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(.white.opacity(0.3))
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
        .overlay(alignment: .bottomTrailing) {
            if preview != nil {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: 28, height: 28)
                    .background(Color.black.opacity(0.45), in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
                    .padding(8)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture {
            guard preview != nil else { return }
            JellyHaptics.soft()
            showFullPreview = true
        }
        .shadow(color: Color.black.opacity(0.45), radius: 16, x: 0, y: 10)
        .animation(.easeInOut(duration: 0.22), value: preview != nil)
    }

    private var actionArea: some View {
        VStack(spacing: 8) {
            if let theme = existingTheme {
                let selected = passcode.selectedID == theme.id
                Button {
                    JellyHaptics.success()
                    passcode.select(theme)
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "checkmark.circle")
                        Text(loc.t(selected ? "passcode_selected_badge" : "passcode_select"))
                    }
                }
                .buttonStyle(JellyPrimaryButtonStyle(
                    colors: selected
                        ? [JellyPalette.lightGray, JellyPalette.brightGray]
                        : [JellyPalette.white, JellyPalette.lightGray]
                ))
            } else {
                Button {
                    download()
                } label: {
                    HStack(spacing: 8) {
                        if isDownloading {
                            ProgressView().tint(.black)
                            Text(loc.t("catalog_downloading"))
                        } else {
                            Image(systemName: "arrow.down.circle")
                            Text(loc.t("catalog_download"))
                        }
                    }
                }
                .buttonStyle(JellyPrimaryButtonStyle())
                .disabled(isDownloading)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(
            LinearGradient(
                colors: [Color.clear, JellyPalette.black.opacity(0.75)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private func prepare() {
        Task {
            if let url = item.previewURL {
                if let cached = PasscodeImageLoader.shared.cached(for: url, maxPixel: 1400) {
                    preview = cached
                } else {
                    preview = await PasscodeImageLoader.shared.image(for: url, maxPixel: 1400)
                }
            }
            previewLoading = false
        }
        Task {
            if existingTheme == nil {
                let size = await CatalogSizeLookup.size(for: item.fileURL)
                if remoteSize == nil { remoteSize = size }
            }
            sizeLoading = false
        }
    }

    private func download() {
        guard !isDownloading else { return }
        JellyHaptics.soft()
        isDownloading = true
        errorText = nil
        Task {
            let result = await passcode.downloadCatalogItem(item)
            isDownloading = false
            switch result {
            case .success:
                JellyHaptics.success()
                dismiss()
            case .failure:
                JellyHaptics.error()
                errorText = loc.t("catalog_download_failed")
            }
        }
    }
}



// MARK: - Full screen preview

private struct PasscodePreviewViewer: View {
    @EnvironmentObject private var loc: Localizer
    let image: UIImage
    let title: String
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1
    @State private var baseScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geo in
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                scale = min(max(baseScale * value, 1), 5)
                            }
                            .onEnded { _ in
                                baseScale = scale
                                if scale <= 1.01 { reset() }
                            }
                    )
                    .simultaneousGesture(
                        DragGesture()
                            .onChanged { value in
                                guard scale > 1 else { return }
                                offset = CGSize(
                                    width: baseOffset.width + value.translation.width,
                                    height: baseOffset.height + value.translation.height
                                )
                            }
                            .onEnded { _ in
                                baseOffset = offset
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            if scale > 1 {
                                reset()
                            } else {
                                scale = 2.4
                                baseScale = 2.4
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button {
                        JellyHaptics.soft()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 40, height: 40)
                            .background(JellyPalette.darkGray.opacity(0.85), in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
                    .accessibilityLabel(loc.t("common_close"))
                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                Spacer()
                if scale <= 1.01 {
                    Text(loc.t("passcode_catalog_zoom_hint"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.07), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                        .padding(.bottom, 20)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func reset() {
        scale = 1
        baseScale = 1
        offset = .zero
        baseOffset = .zero
    }
}
