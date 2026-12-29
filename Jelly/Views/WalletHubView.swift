//
//  WalletHubView.swift
//  Jelly
//
//  Wallet card artwork: the list of cards from the system Passes store with
//  their current artwork, a card detail screen with pass information, restore
//  and a photo editor with one-finger pan and pinch zoom.
//

import SwiftUI
import UIKit

struct WalletHubView: View {
    @EnvironmentObject private var loc: Localizer
    @EnvironmentObject private var engine: Hotd0gEngine
    let onClose: () -> Void

    @StateObject private var store = WalletStore()
    @State private var screen: Screen = .list
    @State private var entered = false

    @State private var selectedCardID: String?
    @State private var showPhotoPicker = false
    @State private var loadingPhoto = false
    @State private var editorImage: UIImage?
    @State private var editorZoom: CGFloat = 1
    @State private var editorOffset: CGSize = .zero
    @State private var pinchStartZoom: CGFloat?
    @State private var dragStartOffset: CGSize?
    @State private var restoringID: String?

    private enum Screen {
        case list
        case detail
        case editor
    }

    private var selectedCard: WalletCard? {
        guard let selectedCardID else { return nil }
        return store.cards.first { $0.id == selectedCardID }
    }

    var body: some View {
        ZStack {
            JellyBackground()
            switch screen {
            case .list:
                listScreen
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            case .detail:
                detailScreen
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            case .editor:
                editorScreen
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if !entered {
                entered = true
                store.reload(engine: engine)
            }
        }
        .sheet(item: $store.guide) { guide in
            WalletGuideSheet(guide: guide)
                .environmentObject(loc)
        }
        .alert(item: $store.alert) { alert in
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

    // MARK: - Card list

    private var listScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                listHeader
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered ? 0 : 10)
                    .animation(.easeOut(duration: 0.32), value: entered)
                HStack(spacing: 6) {
                    Image(systemName: "creditcard.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text(loc.t("wallet_section_cards").uppercased())
                        .font(.system(size: 11.5, weight: .bold))
                        .kerning(1.1)
                }
                .foregroundColor(.white.opacity(0.45))
                .padding(.leading, 4)

                if !engine.isActive {
                    engineNoticeCard
                } else if store.isLoading {
                    VStack(spacing: 10) {
                        ProgressView().tint(.white)
                        Text(loc.t("catalog_loading"))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 44)
                } else if store.cards.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: 10) {
                        ForEach(store.cards) { card in
                            cardRow(card)
                        }
                    }
                }

                Text(loc.t("wallet_hint_list"))
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)

                Button {
                    store.reload(engine: engine, showAlert: true)
                } label: {
                    HStack(spacing: 8) {
                        if store.isLoading {
                            ProgressView().tint(.white).scaleEffect(0.8)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(loc.t("wallet_refresh"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellySecondaryButtonStyle())
                .disabled(store.isLoading)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
    }

    private var listHeader: some View {
        HStack(spacing: 12) {
            circleButton(icon: "chevron.left") {
                JellyHaptics.soft()
                onClose()
            }
            .accessibilityLabel(loc.t("common_back"))
            Text(loc.t("wallet_hub_title"))
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 0)
            Button {
                JellyHaptics.soft()
                store.reload(engine: engine, showAlert: true)
            } label: {
                Group {
                    if store.isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                    }
                }
                .frame(width: 40, height: 40)
                .background(JellyPalette.darkGray.opacity(0.85), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
            }
            .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
            .accessibilityLabel(loc.t("wallet_refresh"))
        }
    }

    private var engineNoticeCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 34, height: 34)
                .background(
                    LinearGradient(colors: JellyAccent.pair(.amber), startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            VStack(alignment: .leading, spacing: 3) {
                Text(loc.t("wallet_engine_title"))
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(.white)
                Text(loc.t("wallet_engine_needed"))
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 22, tint: Color.white.opacity(0.035))
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "creditcard")
                .font(.system(size: 30, weight: .semibold))
                .foregroundColor(.white.opacity(0.3))
            Text(loc.t("wallet_empty"))
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white.opacity(0.75))
            Text(loc.t("wallet_empty_sub"))
                .font(.system(size: 12.5, weight: .regular))
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }

    private func cardRow(_ card: WalletCard) -> some View {
        Button {
            JellyHaptics.soft()
            selectedCardID = card.id
            go(.detail)
        } label: {
            HStack(spacing: 14) {
                cardThumbnail(card.artwork)
                VStack(alignment: .leading, spacing: 3) {
                    Text(card.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if !card.subtitle.isEmpty {
                        Text(card.subtitle)
                            .font(.system(size: 13, weight: .regular))
                            .foregroundColor(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    if card.isCustomized {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(loc.t("wallet_custom_badge"))
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .foregroundColor(JellyPalette.ok)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(JellyPalette.ok.opacity(0.12), in: Capsule())
                        .padding(.top, 2)
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.35))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .jellyGlass(cornerRadius: 22, tint: Color.white.opacity(0.035))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.98, hapticOnPress: false))
    }

    private func cardThumbnail(_ image: UIImage?) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.15, green: 0.15, blue: 0.17),
                    Color(red: 0.07, green: 0.07, blue: 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white.opacity(0.3))
            }
        }
        .frame(width: 84, height: 53)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    // MARK: - Card detail

    @ViewBuilder
    private var detailScreen: some View {
        if let card = selectedCard {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    detailHeader(title: card.name)
                    artworkPreview(card)
                    ToolRowCard(
                        icon: "photo.badge.plus",
                        colors: JellyAccent.pair(.blue),
                        title: loc.t("wallet_change_image"),
                        subtitle: loadingPhoto ? loc.t("passcode_editor_photo_loading") : loc.t("wallet_change_image_sub")
                    ) {
                        openPhotoPicker()
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle")
                                .font(.system(size: 11, weight: .semibold))
                            Text(loc.t("wallet_info_section").uppercased())
                                .font(.system(size: 11.5, weight: .bold))
                                .kerning(1.1)
                        }
                        .foregroundColor(.white.opacity(0.45))
                        .padding(.leading, 4)
                        infoCard(card)
                    }
                    Button {
                        restore(card)
                    } label: {
                        HStack(spacing: 8) {
                            if restoringID == card.id || store.applying {
                                ProgressView().tint(.white).scaleEffect(0.8)
                                Text(loc.t("wallet_restoring"))
                            } else {
                                Image(systemName: "arrow.counterclockwise")
                                Text(loc.t("wallet_restore"))
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellySecondaryButtonStyle())
                    .disabled(store.applying || restoringID != nil)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .sheet(isPresented: $showPhotoPicker) {
                PhotoPicker(
                    onPick: { image in handlePicked(image) },
                    onDismiss: { showPhotoPicker = false }
                )
                .ignoresSafeArea()
                .interactiveDismissDisabled(true)
            }
        } else {
            listScreen
        }
    }

    private func detailHeader(title: String) -> some View {
        HStack(spacing: 12) {
            circleButton(icon: "chevron.left") {
                JellyHaptics.soft()
                go(.list)
            }
            .accessibilityLabel(loc.t("common_back"))
            Text(title)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 0)
        }
    }

    private func artworkPreview(_ card: WalletCard) -> some View {
        Color.clear
            .aspectRatio(WalletArtworkRenderer.cardAspect, contentMode: .fit)
            .overlay {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.15, green: 0.15, blue: 0.17),
                            Color(red: 0.07, green: 0.07, blue: 0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if let artwork = card.artwork {
                        Image(uiImage: artwork)
                            .resizable()
                            .scaledToFill()
                            .transition(.opacity)
                    } else {
                        Image(systemName: "creditcard.fill")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundColor(.white.opacity(0.25))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            )
            .overlay(alignment: .topTrailing) {
                if card.isCustomized {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text(loc.t("wallet_custom_badge"))
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.55), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                    .padding(10)
                }
            }
            .shadow(color: Color.black.opacity(0.45), radius: 14, x: 0, y: 8)
            .animation(.easeInOut(duration: 0.22), value: card.artwork?.hashValue)
    }

    private func infoCard(_ card: WalletCard) -> some View {
        VStack(spacing: 0) {
            infoRow(label: loc.t("wallet_info_name"), value: card.name)
            infoDivider
            infoRow(label: loc.t("wallet_info_subtitle"), value: card.subtitle.isEmpty ? "—" : card.subtitle)
            infoDivider
            infoRow(label: loc.t("wallet_info_type"), value: card.passType.isEmpty ? "—" : card.passType)
            infoDivider
            infoRow(label: loc.t("wallet_info_backups"), value: "\(card.backupCount)")
        }
        .padding(.vertical, 4)
        .jellyGlass(cornerRadius: 22, tint: Color.white.opacity(0.035))
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundColor(.white)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.white.opacity(0.55))
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private var infoDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 1)
            .padding(.leading, 16)
            .padding(.trailing, 12)
    }

    // MARK: - Editor

    private var editorScreen: some View {
        VStack(spacing: 10) {
            editorTopBar
                .padding(.horizontal, 18)
                .padding(.top, 10)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    editorPreview
                    Text(loc.t("wallet_editor_hint"))
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundColor(.white.opacity(0.55))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                    editorControls
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            }
        }
    }

    private var editorTopBar: some View {
        ZStack {
            HStack(spacing: 10) {
                Button {
                    JellyHaptics.soft()
                    editorImage = nil
                    go(.detail)
                } label: {
                    Text(loc.t("common_cancel"))
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(JellyPalette.darkGray.opacity(0.85), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                }
                .buttonStyle(JellyPressableStyle(scale: 0.94, hapticOnPress: false))
                .disabled(store.applying)

                Spacer(minLength: 0)

                Button {
                    applyEditor()
                } label: {
                    HStack(spacing: 6) {
                        if store.applying {
                            ProgressView().tint(.white).scaleEffect(0.75)
                        } else {
                            Text(loc.t("wallet_editor_apply"))
                        }
                    }
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(
                        LinearGradient(
                            colors: [JellyAccent.blue, JellyAccent.indigo],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Capsule()
                    )
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.4), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(JellyPressableStyle(scale: 0.94, hapticOnPress: false))
                .disabled(store.applying || editorImage == nil)
            }
            Text(loc.t("wallet_editor_title"))
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var editorPreview: some View {
        Color.clear
            .aspectRatio(WalletArtworkRenderer.cardAspect, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    ZStack {
                        Color.black
                        if let editorImage {
                            Image(uiImage: editorImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: w, height: h)
                                .scaleEffect(editorZoom)
                                .offset(x: editorOffset.width * w, y: editorOffset.height * h)
                                .frame(width: w, height: h)
                                .clipped()
                        }
                        gridOverlay
                    }
                    .frame(width: w, height: h)
                    .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .simultaneousGesture(editorMagnifyGesture)
                    .simultaneousGesture(editorDragGesture(w: w, h: h))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.45), radius: 14, x: 0, y: 8)
                }
            }
    }

    private var gridOverlay: some View {
        GeometryReader { geo in
            Path { path in
                let w = geo.size.width
                let h = geo.size.height
                for index in 1...2 {
                    let x = w * CGFloat(index) / 3
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: h))
                    let y = h * CGFloat(index) / 3
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: w, y: y))
                }
            }
            .stroke(Color.white.opacity(0.32), lineWidth: 0.6)
        }
        .allowsHitTesting(false)
    }

    private var editorControls: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(loc.t("wallet_editor_scale"))
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundColor(.white)
                Slider(value: $editorZoom, in: 0.4...3.0)
                    .accentColor(.white)
                Text(String(format: "%.1f×", editorZoom))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.6))
                    .monospacedDigit()
                    .frame(width: 42, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            editorDivider
            Button {
                JellyHaptics.soft()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    editorZoom = 1
                    editorOffset = .zero
                }
            } label: {
                HStack(spacing: 12) {
                    ToolIconTile(icon: "arrow.counterclockwise", colors: JellyAccent.pair(.amber), size: 32)
                    Text(loc.t("wallet_editor_reset"))
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.white)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(JellyPressableStyle(scale: 0.98))
            editorDivider
            infoRow(label: loc.t("wallet_editor_card"), value: selectedCard?.name ?? "—")
            editorDivider
            infoRow(label: loc.t("wallet_editor_result"), value: "1536×969 · PNG")
        }
        .padding(.vertical, 4)
        .jellyGlass(cornerRadius: 22, tint: Color.white.opacity(0.035))
    }

    private var editorDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 1)
            .padding(.leading, 16)
            .padding(.trailing, 12)
    }

    private var editorMagnifyGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                if pinchStartZoom == nil { pinchStartZoom = editorZoom }
                let base = pinchStartZoom ?? editorZoom
                editorZoom = min(max(base * value, 0.4), 3.0)
            }
            .onEnded { _ in
                pinchStartZoom = nil
                JellyHaptics.soft()
            }
    }

    private func editorDragGesture(w: CGFloat, h: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { value in
                if dragStartOffset == nil { dragStartOffset = editorOffset }
                let base = dragStartOffset ?? editorOffset
                let nx = base.width + value.translation.width / max(w, 1)
                let ny = base.height + value.translation.height / max(h, 1)
                editorOffset = CGSize(
                    width: min(max(nx, -0.9), 0.9),
                    height: min(max(ny, -0.9), 0.9)
                )
            }
            .onEnded { _ in dragStartOffset = nil }
    }

    // MARK: - Actions

    private func openPhotoPicker() {
        guard !loadingPhoto, !store.applying else { return }
        JellyHaptics.soft()
        loadingPhoto = true
        showPhotoPicker = true
    }

    private func handlePicked(_ image: UIImage?) {
        loadingPhoto = false
        guard let image else { return }
        editorImage = PasscodeImageTools.prepare(image, maxDimension: 1600)
        editorZoom = 1
        editorOffset = .zero
        go(.editor)
    }

    private func applyEditor() {
        guard let card = selectedCard, let image = editorImage, !store.applying else { return }
        JellyHaptics.soft()
        guard let png = WalletArtworkRenderer.renderPNG(image: image, zoom: editorZoom, offset: editorOffset) else {
            store.alert = StoreAlert(titleKey: "wallet_apply_failed", messageKey: nil, detail: nil)
            return
        }
        Task {
            let applied = await store.apply(png: png, to: card, engine: engine)
            if applied {
                editorImage = nil
                go(.detail)
            }
        }
    }

    private func restore(_ card: WalletCard) {
        guard restoringID == nil, !store.applying else { return }
        JellyHaptics.soft()
        restoringID = card.id
        Task {
            _ = await store.restore(card: card, engine: engine)
            restoringID = nil
        }
    }

    private func circleButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 40, height: 40)
                .background(JellyPalette.darkGray.opacity(0.85), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        }
        .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
    }
}
