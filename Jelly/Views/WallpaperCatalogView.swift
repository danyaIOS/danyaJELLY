//
//  WallpaperCatalogView.swift
//  Jelly
//
//  Animated .tendies catalog: a three-column poster grid with search,
//  source filters and a detail sheet that shows an animated preview, the
//  file size, download and install.
//

import SwiftUI
import UIKit

struct WallpaperCatalogView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    let onBack: () -> Void

    @StateObject private var catalog = WallpaperCatalogStore()
    @State private var selectedSource: WallpaperCatalogSource?
    @State private var query = ""
    @State private var detailItem: WallpaperCatalogItem?

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            filterRow
            if catalog.isOfflineCopy {
                HStack(spacing: 6) {
                    Image(systemName: "wifi.slash")
                        .font(.system(size: 10, weight: .bold))
                    Text(loc.t("catalog_offline_badge"))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                }
                .foregroundColor(JellyPalette.brightGray)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.bottom, 4)
            }
            content
            searchBar
        }
        .onAppear {
            catalog.loadIfNeeded()
        }
        .sheet(item: $detailItem) { item in
            CatalogDetailSheet(item: item)
                .environmentObject(loc)
                .environmentObject(engine)
                .environmentObject(store)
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
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(JellyPalette.darkGray.opacity(0.85), in: Circle())
                    .overlay(Circle().strokeBorder(JellyPalette.gray.opacity(0.5), lineWidth: 1))
            }
            .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
            .accessibilityLabel(loc.t("common_back"))
            Text(loc.t("wallpapers_catalog_title"))
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if catalog.isRefreshing {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(0.85)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                sourceChip(title: loc.t("catalog_filter_all"), count: catalog.items.count, source: nil)
                ForEach(WallpaperCatalogSource.allCases) { source in
                    sourceChip(
                        title: source.title,
                        count: catalog.items.filter { $0.source == source }.count,
                        source: source
                    )
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
        }
    }

    private func sourceChip(title: String, count: Int, source: WallpaperCatalogSource?) -> some View {
        let selected = selectedSource == source
        return Button {
            guard selectedSource != source else { return }
            JellyHaptics.selection()
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedSource = source
            }
        } label: {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                Text("\(count)")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .opacity(0.75)
            }
            .foregroundColor(selected ? .black : .white.opacity(0.82))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                LinearGradient(
                    colors: selected
                        ? [JellyPalette.white, JellyPalette.lightGray]
                        : [Color.white.opacity(0.10), Color.white.opacity(0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    selected ? Color.white.opacity(0.4) : Color.white.opacity(0.14),
                    lineWidth: 1
                )
            )
        }
        .buttonStyle(JellyPressableStyle(scale: 0.94, hapticOnPress: false))
    }

    private var filteredItems: [WallpaperCatalogItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return catalog.items.filter { item in
            if let selectedSource, item.source != selectedSource { return false }
            if q.isEmpty { return true }
            return item.name.lowercased().contains(q)
                || item.creator.lowercased().contains(q)
                || item.summary.lowercased().contains(q)
        }
    }

    @ViewBuilder
    private var content: some View {
        if catalog.items.isEmpty {
            VStack(spacing: 12) {
                Spacer(minLength: 0)
                ProgressView().tint(.white)
                Text(loc.t("catalog_loading"))
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if filteredItems.isEmpty {
            VStack(spacing: 10) {
                Spacer(minLength: 0)
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white.opacity(0.35))
                Text(loc.t("catalog_empty"))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(filteredItems) { item in
                        CatalogCell(
                            item: item,
                            inLibrary: store.pack(for: item) != nil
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

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white.opacity(0.6))
            TextField(
                "",
                text: $query,
                prompt: Text(loc.t("catalog_search_placeholder")).foregroundColor(.white.opacity(0.5))
            )
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .background(Color.white.opacity(0.08), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }
}

// MARK: - Grid cell

private struct CatalogCell: View {
    let item: WallpaperCatalogItem
    let inLibrary: Bool
    let onTap: () -> Void
    @State private var image: UIImage?

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                Color.clear
                    .aspectRatio(9.0 / 19.5, contentMode: .fit)
                    .overlay {
                        GeometryReader { geo in
                            ZStack {
                                LinearGradient(
                                    colors: [JellyPalette.darkGray, JellyPalette.black],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                if let image {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                } else {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.25))
                                }
                            }
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                    )
                    .overlay(alignment: .topTrailing) {
                        if inLibrary {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                                .shadow(color: .black.opacity(0.6), radius: 3, x: 0, y: 1)
                                .padding(5)
                        }
                    }
                    .shadow(color: Color.black.opacity(0.35), radius: 8, x: 0, y: 5)

                Text(item.name)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
                    .frame(height: 30, alignment: .top)
            }
        }
        .buttonStyle(JellyPressableStyle(scale: 0.96, hapticOnPress: false))
        .task(id: item.previewURL?.absoluteString ?? item.id) {
            guard let url = item.previewURL else { return }
            if let cached = CatalogImageLoader.shared.cachedThumbnail(for: url) {
                image = cached
                return
            }
            if let loaded = await CatalogImageLoader.shared.thumbnail(for: url) {
                image = loaded
            }
        }
    }
}

// MARK: - Detail sheet

private struct CatalogDetailSheet: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    @EnvironmentObject private var store: TendiesStore
    let item: WallpaperCatalogItem
    @Environment(\.dismiss) private var dismiss

    @State private var preview: UIImage?
    @State private var previewLoading = true
    @State private var remoteSize: Int64?
    @State private var sizeLoading = true
    @State private var pack: WallpaperPack?
    @State private var isDownloading = false
    @State private var errorText: String?
    @State private var showEngineNeeded = false

    private var installing: Bool {
        guard let pack else { return false }
        return store.installingPackID == pack.id
    }

    private var sizeText: String {
        if let pack, let local = store.localFileSize(for: pack) {
            return TendiesStore.formattedSize(local)
        }
        if let remoteSize {
            return TendiesStore.formattedSize(remoteSize)
        }
        return sizeLoading ? "…" : "—"
    }

    var body: some View {
        ZStack {
            JellyBackground(animated: false)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    previewCard
                        .padding(.bottom, 4)
                    Text(item.name)
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                    Text(loc.f("catalog_by_fmt", item.creator))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                    if !item.summary.isEmpty {
                        Text(item.summary)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.75))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 6)
                    }
                    HStack(spacing: 9) {
                        Image(systemName: "internaldrive.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white.opacity(0.6))
                        Text(loc.t("catalog_size_label"))
                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                        Spacer(minLength: 8)
                        Text(sizeText)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                    )
                    if let errorText {
                        Text(errorText)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(JellyPalette.error)
                            .multilineTextAlignment(.center)
                    }
                    if let pack, pack.isInstalled {
                        Text(loc.t("catalog_in_library"))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(JellyPalette.ok)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 12)
            }
        }
        .safeAreaInset(edge: .bottom) {
            actionArea
        }
        .preferredColorScheme(.dark)
        .onAppear {
            prepare()
        }
        .alert(isPresented: $showEngineNeeded) {
            Alert(
                title: Text(loc.t("wallpaper_engine_needed")),
                message: nil,
                dismissButton: .default(Text(loc.t("common_ok")))
            )
        }
        .sheet(item: $store.installGuide) { guide in
            InstallGuideSheet(guide: guide)
                .environmentObject(loc)
        }
    }

    private var previewCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(JellyPalette.darkGray.opacity(0.55))
            if let preview {
                CatalogAnimatedImageView(image: preview, contentMode: .scaleAspectFit)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            } else if previewLoading {
                ProgressView().tint(.white)
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(.white.opacity(0.3))
            }
        }
        .frame(width: 190, height: 340)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.5), radius: 18, x: 0, y: 10)
    }

    private var actionArea: some View {
        VStack(spacing: 8) {
            if let pack {
                Button {
                    install(pack)
                } label: {
                    HStack(spacing: 8) {
                        if installing {
                            ProgressView().tint(.black)
                            Text(loc.t("wallpaper_applying"))
                        } else {
                            Image(systemName: pack.isInstalled ? "checkmark.circle.fill" : "square.and.arrow.down.fill")
                            Text(loc.t(pack.isInstalled ? "catalog_installed" : "catalog_install"))
                        }
                    }
                }
                .buttonStyle(JellyPrimaryButtonStyle(
                    colors: pack.isInstalled
                        ? [JellyPalette.lightGray, JellyPalette.brightGray]
                        : [JellyPalette.white, JellyPalette.lightGray]
                ))
                .disabled(installing || store.installingPackID != nil)
            } else {
                Button {
                    download()
                } label: {
                    HStack(spacing: 8) {
                        if isDownloading {
                            ProgressView().tint(.black)
                            Text(loc.t("catalog_downloading"))
                        } else {
                            Image(systemName: "arrow.down.circle.fill")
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
        pack = store.pack(for: item)
        if let existing = pack, let local = store.localFileSize(for: existing), local > 0 {
            remoteSize = local
            sizeLoading = false
        }
        Task {
            var loaded: UIImage?
            if let url = item.previewURL {
                loaded = await CatalogImageLoader.shared.animatedImage(for: url)
            }
            preview = loaded
            previewLoading = false
        }
        Task {
            if remoteSize == nil {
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
            let result = await store.downloadCatalogItem(item)
            isDownloading = false
            switch result {
            case .success(let downloaded):
                pack = downloaded
                JellyHaptics.success()
            case .failure:
                JellyHaptics.error()
                errorText = loc.t("catalog_download_failed")
            }
        }
    }

    private func install(_ pack: WallpaperPack) {
        guard engine.isActive else {
            JellyHaptics.warning()
            showEngineNeeded = true
            return
        }
        store.install(pack, engine: engine)
    }
}

// MARK: - Animated GIF view

private struct CatalogAnimatedImageView: UIViewRepresentable {
    let image: UIImage?
    let contentMode: UIView.ContentMode

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = contentMode
        view.clipsToBounds = true
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        if uiView.image !== image {
            uiView.image = image
        }
    }
}
