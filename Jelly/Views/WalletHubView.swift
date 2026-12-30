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
    @StateObject private var library = WalletCardLibrary()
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

    @State private var backupFiles: [WalletBackupFile] = []
    @State private var backupThumbs: [String: UIImage] = [:]
    @State private var showDeleteAllBackups = false
    @State private var deleteBackupsTarget: WalletCard?

    @State private var myCardsFromDetail = false
    @State private var myCardsReturn: Screen = .list
    @State private var pendingChoice: DesignChoice?
    @State private var applyingDesignID: String?
    @State private var savingDesignLoading = false
    @State private var showSaveDesign = false
    @State private var saveDesignData: Data?
    @State private var saveDesignPreview: UIImage?
    @State private var saveDesignDefaultName = ""

    private enum Screen {
        case list
        case detail
        case backups
        case editor
        case myCards
    }

    private enum DesignChoice: Identifiable {
        case original
        case saved(WalletSavedCard)

        var id: String {
            switch self {
            case .original: return "original"
            case .saved(let design): return design.id
            }
        }

        var displayName: String {
            switch self {
            case .original: return ""
            case .saved(let design): return design.name
            }
        }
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
            case .backups:
                backupsScreen
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            case .editor:
                editorScreen
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            case .myCards:
                myCardsScreen
                    .transition(.opacity.combined(with: .scale(scale: 1.012)))
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if !entered {
                entered = true
                store.reload(engine: engine)
                library.reload()
            }
        }
        .confirmationDialog(
            loc.t("wallet_backups_delete_all_confirm"),
            isPresented: $showDeleteAllBackups,
            titleVisibility: .visible
        ) {
            Button(loc.t("wallet_backups_delete_all"), role: .destructive) {
                if let card = deleteBackupsTarget { deleteAllBackups(card) }
            }
            Button(loc.t("common_cancel"), role: .cancel) {}
        }
        .sheet(isPresented: $showSaveDesign) {
            WalletSaveDesignSheet(
                preview: saveDesignPreview,
                initialName: saveDesignDefaultName,
                onSave: { name in saveDesign(name: name) },
                onCancel: { showSaveDesign = false }
            )
            .environmentObject(loc)
        }
        .sheet(item: $pendingChoice) { choice in
            WalletCardPickerSheet(
                cards: store.cards,
                subtitle: loc.f(
                    "wallet_pick_card_sub",
                    choice.displayName.isEmpty ? loc.t("wallet_my_cards_original") : choice.displayName
                ),
                onPick: { card in
                    pendingChoice = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        applyChoice(choice, to: card)
                    }
                },
                onCancel: { pendingChoice = nil }
            )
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

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "rectangle.stack.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(loc.t("wallet_my_cards_section").uppercased())
                            .font(.system(size: 11.5, weight: .bold))
                            .kerning(1.1)
                    }
                    .foregroundColor(.white.opacity(0.45))
                    .padding(.leading, 4)

                    ToolRowCard(
                        icon: "rectangle.stack.fill",
                        colors: JellyAccent.pair(.indigo),
                        title: loc.t("wallet_my_cards_title"),
                        subtitle: library.designs.isEmpty
                            ? loc.t("wallet_my_cards_sub")
                            : loc.f("wallet_my_cards_sub_count_fmt", library.designs.count)
                    ) {
                        openMyCards(fromDetail: false)
                    }
                }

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
                } else if store.cards.isEmpty {
                    if store.isLoading {
                        VStack(spacing: 10) {
                            ProgressView().tint(.white)
                            Text(loc.t("catalog_loading"))
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(.white.opacity(0.55))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 44)
                        .transition(.opacity)
                    } else {
                        emptyState
                            .transition(.opacity)
                    }
                } else {
                    VStack(spacing: 10) {
                        ForEach(store.cards) { card in
                            cardRow(card)
                        }
                    }
                    .animation(.easeInOut(duration: 0.28), value: store.cards.map { $0.id })
                    .transition(.opacity)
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
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .rotationEffect(.degrees(store.isLoading ? 360 : 0))
                    .animation(
                        store.isLoading
                            ? .linear(duration: 0.9).repeatForever(autoreverses: false)
                            : .easeInOut(duration: 0.2),
                        value: store.isLoading
                    )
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
                    ToolRowCard(
                        icon: "rectangle.stack.fill",
                        colors: JellyAccent.pair(.indigo),
                        title: loc.t("wallet_my_cards_title"),
                        subtitle: loc.t("wallet_my_cards_sub")
                    ) {
                        openMyCards(fromDetail: true)
                    }
                    ToolRowCard(
                        icon: "square.and.arrow.down.fill",
                        colors: JellyAccent.pair(.plum),
                        title: loc.t("wallet_save_design"),
                        subtitle: savingDesignLoading ? loc.t("wallet_saving_design") : loc.t("wallet_save_design_sub")
                    ) {
                        startSaveDesignFromCard()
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
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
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
                                .frame(width: w, height: h)
                                .clipped()
                                .transition(.opacity)
                        } else {
                            Image(systemName: "creditcard.fill")
                                .font(.system(size: 34, weight: .semibold))
                                .foregroundColor(.white.opacity(0.25))
                        }
                    }
                    .frame(width: w, height: h)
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
            }
    }

    private func infoCard(_ card: WalletCard) -> some View {
        VStack(spacing: 0) {
            infoRow(label: loc.t("wallet_info_name"), value: card.name)
            infoDivider
            infoRow(label: loc.t("wallet_info_subtitle"), value: card.subtitle.isEmpty ? "—" : card.subtitle)
            infoDivider
            infoRow(label: loc.t("wallet_info_type"), value: card.passType.isEmpty ? "—" : card.passType)
            infoDivider
            Button {
                JellyHaptics.soft()
                openBackups(card)
            } label: {
                HStack(spacing: 10) {
                    Text(loc.t("wallet_info_backups"))
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.white)
                    Spacer(minLength: 8)
                    Text("\(card.backupCount)")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                        .monospacedDigit()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.35))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(JellyPressableStyle(scale: 0.99, hapticOnPress: false))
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

    // MARK: - Backups

    private var backupsScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    circleButton(icon: "chevron.left") {
                        JellyHaptics.soft()
                        loadBackupFiles(cardID: selectedCardID ?? "")
                        go(.detail)
                    }
                    .accessibilityLabel(loc.t("common_back"))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc.t("wallet_backups_title"))
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        if let card = selectedCard {
                            Text(card.name)
                                .font(.system(size: 12.5, weight: .regular))
                                .foregroundColor(.white.opacity(0.55))
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }

                if backupFiles.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "archivebox")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(.white.opacity(0.3))
                        Text(loc.t("wallet_backups_empty"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white.opacity(0.75))
                        Text(loc.t("wallet_backups_empty_sub"))
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(.white.opacity(0.5))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 20)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 44)
                } else {
                    Text(loc.t("wallet_backups_hint"))
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundColor(.white.opacity(0.55))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)

                    VStack(spacing: 10) {
                        ForEach(backupFiles) { file in
                            backupRow(file)
                        }
                    }

                    Button {
                        guard let card = selectedCard else { return }
                        JellyHaptics.soft()
                        deleteBackupsTarget = card
                        showDeleteAllBackups = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "trash")
                            Text(loc.t("wallet_backups_delete_all"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellySecondaryButtonStyle())
                    .disabled(store.applying)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
    }

    private func backupRow(_ file: WalletBackupFile) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(0.05))
                if let thumb = backupThumbs[file.name] {
                    Image(uiImage: thumb)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white.opacity(0.3))
                }
            }
            .frame(width: 76, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(file.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(loc.t("wallet_backup_original"))
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.52))
            }
            Spacer(minLength: 4)
            Button {
                deleteBackup(file)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))
                    .frame(width: 32, height: 32)
                    .background(JellyPalette.error.opacity(0.30), in: Circle())
                    .overlay(Circle().strokeBorder(JellyPalette.error.opacity(0.55), lineWidth: 1))
            }
            .buttonStyle(JellyPressableStyle(scale: 0.88, hapticOnPress: false))
            .accessibilityLabel(loc.t("common_delete"))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 20, tint: Color.white.opacity(0.035))
    }

    private func openBackups(_ card: WalletCard) {
        loadBackupFiles(cardID: card.id)
        go(.backups)
    }

    private func loadBackupFiles(cardID: String) {
        let files = WalletInstaller.backupFiles(cardID: cardID)
        backupFiles = files
        backupThumbs = backupThumbs.filter { key, _ in files.contains(where: { $0.name == key }) }
        for file in files where backupThumbs[file.name] == nil {
            let url = file.url
            let name = file.name
            Task.detached(priority: .utility) {
                let image = WalletCardScanner.thumbnailFile(at: url, maxPixel: 360)
                await MainActor.run {
                    if let image { backupThumbs[name] = image }
                }
            }
        }
    }

    private func deleteBackup(_ file: WalletBackupFile) {
        guard let card = selectedCard else { return }
        JellyHaptics.medium()
        if WalletInstaller.moveBackupToTrash(cardID: card.id, cardName: card.name, name: file.name) {
            store.refreshBackup(cardID: card.id)
            loadBackupFiles(cardID: card.id)
        } else {
            JellyHaptics.error()
            store.alert = StoreAlert(titleKey: "wallet_backups_delete_failed", messageKey: nil, detail: nil)
        }
    }

    private func deleteAllBackups(_ card: WalletCard) {
        guard let current = selectedCard else { return }
        JellyHaptics.medium()
        let files = WalletInstaller.backupFiles(cardID: current.id)
        var moved = 0
        for file in files {
            if WalletInstaller.moveBackupToTrash(cardID: current.id, cardName: card.name, name: file.name) {
                moved += 1
            }
        }
        store.refreshBackup(cardID: current.id)
        loadBackupFiles(cardID: current.id)
        if moved == 0 && !files.isEmpty {
            store.alert = StoreAlert(titleKey: "wallet_backups_delete_failed", messageKey: nil, detail: nil)
        }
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
                            colors: JellyAccent.actionPair,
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
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 96)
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
                Slider(
                    value: Binding(
                        get: { editorZoom },
                        set: { newValue in
                            editorZoom = newValue
                            editorOffset = clampedEditorOffset(editorOffset, zoom: newValue)
                        }
                    ),
                    in: 1.0...3.0
                )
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
            Button {
                JellyHaptics.soft()
                saveEditorDesign()
            } label: {
                HStack(spacing: 12) {
                    ToolIconTile(icon: "square.and.arrow.down.fill", colors: JellyAccent.pair(.plum), size: 32)
                    Text(loc.t("wallet_save_design_editor"))
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.white)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(JellyPressableStyle(scale: 0.98))
            .disabled(store.applying || editorImage == nil)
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
                let next = min(max(base * value, 1.0), 3.0)
                editorZoom = next
                editorOffset = clampedEditorOffset(editorOffset, zoom: next)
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
                editorOffset = clampedEditorOffset(CGSize(width: nx, height: ny), zoom: editorZoom)
            }
            .onEnded { _ in dragStartOffset = nil }
    }

    /// How much wider/taller the aspect-filled picture is than the card at
    /// zoom 1: one axis is 1, the other is larger.
    private func editorFill() -> (width: CGFloat, height: CGFloat) {
        guard let image = editorImage, image.size.width > 0, image.size.height > 0 else {
            return (1, 1)
        }
        let imageAspect = image.size.width / image.size.height
        let cardAspect = WalletArtworkRenderer.cardAspect
        if imageAspect > cardAspect {
            return (imageAspect / cardAspect, 1)
        }
        return (1, cardAspect / imageAspect)
    }

    /// Keeps the picture covering the whole card so no empty field appears.
    private func clampedEditorOffset(_ proposed: CGSize, zoom: CGFloat) -> CGSize {
        let fill = editorFill()
        let maxX = max(0, (fill.width * zoom - 1) / 2)
        let maxY = max(0, (fill.height * zoom - 1) / 2)
        return CGSize(
            width: min(max(proposed.width, -maxX), maxX),
            height: min(max(proposed.height, -maxY), maxY)
        )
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
                openWalletApp()
            }
        }
    }

    private func restore(_ card: WalletCard) {
        guard restoringID == nil, !store.applying else { return }
        JellyHaptics.soft()
        restoringID = card.id
        Task {
            let restored = await store.restore(card: card, engine: engine)
            restoringID = nil
            if restored {
                openWalletApp()
            }
        }
    }

    // MARK: - My cards

    private var myCardsScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    circleButton(icon: "chevron.left") {
                        JellyHaptics.soft()
                        go(myCardsReturn)
                    }
                    .accessibilityLabel(loc.t("common_back"))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc.t("wallet_my_cards_title"))
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        if myCardsFromDetail, let card = selectedCard {
                            Text(loc.f("wallet_my_cards_apply_sub", card.name))
                                .font(.system(size: 12.5, weight: .regular))
                                .foregroundColor(.white.opacity(0.55))
                                .lineLimit(1)
                        } else {
                            Text(loc.t("wallet_my_cards_sub"))
                                .font(.system(size: 12.5, weight: .regular))
                                .foregroundColor(.white.opacity(0.55))
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12)
                    ],
                    spacing: 14
                ) {
                    originalDesignTile
                    ForEach(library.designs) { design in
                        designTile(design)
                    }
                }
                .animation(.easeInOut(duration: 0.25), value: library.designs.map { $0.id })

                if library.designs.isEmpty {
                    VStack(spacing: 6) {
                        Text(loc.t("wallet_my_cards_empty"))
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.78))
                        Text(loc.t("wallet_my_cards_empty_sub"))
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(.white.opacity(0.5))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 16)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                }

                Text(loc.t("wallet_hint_list"))
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(.white.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
    }

    private var originalDesignTile: some View {
        Button {
            chooseDesign(.original)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Color.clear
                    .aspectRatio(WalletArtworkRenderer.cardAspect, contentMode: .fit)
                    .overlay {
                        GeometryReader { geo in
                            let w = geo.size.width
                            let h = geo.size.height
                            ZStack {
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.22, green: 0.24, blue: 0.30),
                                        Color(red: 0.08, green: 0.09, blue: 0.12)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                Image(systemName: "creditcard.fill")
                                    .font(.system(size: 28, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.5))
                                if applyingDesignID == "original" {
                                    Color.black.opacity(0.45)
                                    ProgressView().tint(.white)
                                }
                            }
                            .frame(width: w, height: h)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                            )
                            .overlay(alignment: .topLeading) {
                                HStack(spacing: 4) {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 8, weight: .bold))
                                    Text(loc.t("wallet_my_cards_builtin"))
                                        .font(.system(size: 9.5, weight: .bold))
                                }
                                .foregroundColor(.white.opacity(0.9))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.55), in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
                                .padding(8)
                            }
                        }
                    }

                Text(loc.t("wallet_my_cards_original"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(loc.t("wallet_my_cards_original_sub"))
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(.white.opacity(0.5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(JellyPressableStyle(scale: 0.98, hapticOnPress: false))
    }

    private func designTile(_ design: WalletSavedCard) -> some View {
        ZStack(alignment: .topTrailing) {
            Button {
                chooseDesign(.saved(design))
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Color.clear
                        .aspectRatio(WalletArtworkRenderer.cardAspect, contentMode: .fit)
                        .overlay {
                            GeometryReader { geo in
                                let w = geo.size.width
                                let h = geo.size.height
                                ZStack {
                                    Color(red: 0.08, green: 0.08, blue: 0.10)
                                    if let image = library.image(for: design) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: w, height: h)
                                            .clipped()
                                    } else {
                                        Image(systemName: "photo")
                                            .font(.system(size: 22, weight: .semibold))
                                            .foregroundColor(.white.opacity(0.28))
                                    }
                                    if applyingDesignID == design.id {
                                        Color.black.opacity(0.45)
                                        ProgressView().tint(.white)
                                    }
                                }
                                .frame(width: w, height: h)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                                )
                            }
                        }

                    Text(design.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(design.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.white.opacity(0.5))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(JellyPressableStyle(scale: 0.98, hapticOnPress: false))

            Button {
                deleteDesign(design)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.95))
                    .frame(width: 28, height: 28)
                    .background(Color.black.opacity(0.55), in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
            }
            .buttonStyle(JellyPressableStyle(scale: 0.88, hapticOnPress: false))
            .padding(6)
            .disabled(store.applying)
        }
    }

    private func openMyCards(fromDetail: Bool) {
        JellyHaptics.selection()
        myCardsFromDetail = fromDetail
        myCardsReturn = fromDetail ? .detail : .list
        library.reload()
        withAnimation(.easeInOut(duration: 0.22)) {
            screen = .myCards
        }
    }

    private func openWalletApp() {
        guard let url = URL(string: "shoebox://") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    private func chooseDesign(_ choice: DesignChoice) {
        guard !store.applying, applyingDesignID == nil else { return }
        JellyHaptics.soft()
        if myCardsFromDetail, let card = selectedCard {
            applyChoice(choice, to: card)
            return
        }
        guard engine.isActive else {
            store.alert = StoreAlert(titleKey: "wallet_engine_needed", messageKey: nil, detail: nil)
            return
        }
        if store.cards.isEmpty {
            store.alert = StoreAlert(titleKey: "wallet_empty", messageKey: "wallet_pick_card_empty", detail: nil)
            return
        }
        pendingChoice = choice
    }

    private func applyChoice(_ choice: DesignChoice, to card: WalletCard) {
        guard !store.applying else { return }
        applyingDesignID = choice.id
        switch choice {
        case .original:
            guard card.isCustomized else {
                applyingDesignID = nil
                JellyHaptics.error()
                store.alert = StoreAlert(titleKey: "wallet_original_already", messageKey: nil, detail: nil)
                return
            }
            Task {
                let ok = await store.restore(card: card, engine: engine)
                applyingDesignID = nil
                if ok {
                    selectedCardID = card.id
                    go(.detail)
                    openWalletApp()
                }
            }
        case .saved(let design):
            guard let data = library.data(for: design) else {
                applyingDesignID = nil
                JellyHaptics.error()
                store.alert = StoreAlert(titleKey: "wallet_apply_failed", messageKey: nil, detail: nil)
                return
            }
            Task {
                let ok = await store.apply(png: data, to: card, engine: engine)
                applyingDesignID = nil
                if ok {
                    selectedCardID = card.id
                    go(.detail)
                    openWalletApp()
                }
            }
        }
    }

    private func deleteDesign(_ design: WalletSavedCard) {
        guard !store.applying else { return }
        JellyHaptics.medium()
        if library.delete(design) {
            store.alert = StoreAlert(titleKey: "wallet_design_deleted", messageKey: "wallet_design_deleted_msg", detail: nil)
        } else {
            store.alert = StoreAlert(titleKey: "wallet_design_delete_failed", messageKey: nil, detail: nil)
        }
    }

    private func startSaveDesignFromCard() {
        guard let card = selectedCard, !savingDesignLoading, !store.applying else { return }
        guard engine.isActive else {
            store.alert = StoreAlert(titleKey: "wallet_engine_needed", messageKey: nil, detail: nil)
            return
        }
        JellyHaptics.soft()
        savingDesignLoading = true
        let core = engine.core
        let cardID = card.id
        Task {
            let raw = await Task.detached(priority: .userInitiated) {
                WalletInstaller.readArtwork(cardID: cardID, core: core)
            }.value
            savingDesignLoading = false
            let loadedImage = raw.flatMap { UIImage(data: $0) } ?? card.artwork
            guard let image = loadedImage,
                  let png = WalletArtworkRenderer.renderPNG(image: image, zoom: 1, offset: .zero) else {
                store.alert = StoreAlert(titleKey: "wallet_save_design_failed", messageKey: nil, detail: nil)
                return
            }
            presentSaveDesign(png: png, defaultName: card.name)
        }
    }

    private func saveEditorDesign() {
        guard let image = editorImage, !store.applying else { return }
        JellyHaptics.soft()
        guard let png = WalletArtworkRenderer.renderPNG(image: image, zoom: editorZoom, offset: editorOffset) else {
            store.alert = StoreAlert(titleKey: "wallet_save_design_failed", messageKey: nil, detail: nil)
            return
        }
        presentSaveDesign(png: png, defaultName: selectedCard?.name ?? loc.t("wallet_my_cards_title"))
    }

    private func presentSaveDesign(png: Data, defaultName: String) {
        saveDesignData = png
        saveDesignPreview = WalletCardScanner.thumbnail(from: png, maxPixel: 720)
        saveDesignDefaultName = defaultName
        showSaveDesign = true
    }

    private func saveDesign(name: String) {
        guard let data = saveDesignData else { return }
        let saved = library.save(png: data, name: name) != nil
        showSaveDesign = false
        saveDesignData = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if saved {
                store.alert = StoreAlert(titleKey: "wallet_save_design_saved", messageKey: "wallet_save_design_saved_msg", detail: nil)
            } else {
                store.alert = StoreAlert(titleKey: "wallet_save_design_failed", messageKey: nil, detail: nil)
            }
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

// MARK: - Save design sheet

private struct WalletSaveDesignSheet: View {
    @EnvironmentObject private var loc: Localizer
    let preview: UIImage?
    let initialName: String
    let onSave: (String) -> Void
    let onCancel: () -> Void
    @State private var name: String = ""
    @State private var loaded = false

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc.t("wallet_save_design_title"))
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                        Text(loc.t("wallet_save_design_sub"))
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    Spacer(minLength: 0)
                    Button {
                        JellyHaptics.soft()
                        onCancel()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white.opacity(0.9))
                            .frame(width: 32, height: 32)
                            .background(JellyPalette.darkGray.opacity(0.9), in: Circle())
                            .overlay(Circle().strokeBorder(JellyPalette.gray.opacity(0.55), lineWidth: 1))
                    }
                    .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
                    .accessibilityLabel(loc.t("common_cancel"))
                }

                if let preview {
                    Color.clear
                        .aspectRatio(WalletArtworkRenderer.cardAspect, contentMode: .fit)
                        .frame(maxWidth: 280)
                        .overlay {
                            GeometryReader { geo in
                                let w = geo.size.width
                                let h = geo.size.height
                                Image(uiImage: preview)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: w, height: h)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                                    )
                                    .shadow(color: Color.black.opacity(0.45), radius: 12, x: 0, y: 6)
                            }
                        }
                        .frame(maxWidth: .infinity)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(loc.t("wallet_save_design_name"))
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.55))
                    TextField("", text: $name)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.white)
                        .disableAutocorrection(true)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                        )
                }

                Button {
                    guard !trimmedName.isEmpty else { return }
                    JellyHaptics.soft()
                    onSave(trimmedName)
                } label: {
                    Text(loc.t("wallet_save_design_button"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellyPrimaryButtonStyle(colors: JellyAccent.actionPair, textColor: .white))
                .disabled(trimmedName.isEmpty)
                .opacity(trimmedName.isEmpty ? 0.55 : 1)
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 12)
        }
        .jellySheetSmallDetent(height: 480)
        .preferredColorScheme(.dark)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            name = initialName
        }
    }
}

// MARK: - Card picker sheet

private struct WalletCardPickerSheet: View {
    @EnvironmentObject private var loc: Localizer
    let cards: [WalletCard]
    let subtitle: String
    let onPick: (WalletCard) -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            JellyBackground()
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc.t("wallet_pick_card_title"))
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                        Text(subtitle)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(.white.opacity(0.55))
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    Button {
                        JellyHaptics.soft()
                        onCancel()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white.opacity(0.9))
                            .frame(width: 32, height: 32)
                            .background(JellyPalette.darkGray.opacity(0.9), in: Circle())
                            .overlay(Circle().strokeBorder(JellyPalette.gray.opacity(0.55), lineWidth: 1))
                    }
                    .buttonStyle(JellyPressableStyle(scale: 0.9, hapticOnPress: false))
                    .accessibilityLabel(loc.t("common_cancel"))
                }

                if cards.isEmpty {
                    Text(loc.t("wallet_pick_card_empty"))
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 10) {
                            ForEach(cards) { card in
                                Button {
                                    JellyHaptics.soft()
                                    onPick(card)
                                } label: {
                                    HStack(spacing: 12) {
                                        cardThumb(card)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(card.name)
                                                .font(.system(size: 15.5, weight: .semibold))
                                                .foregroundColor(.white)
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.8)
                                            if !card.subtitle.isEmpty {
                                                Text(card.subtitle)
                                                    .font(.system(size: 12, weight: .regular))
                                                    .foregroundColor(.white.opacity(0.52))
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer(minLength: 4)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(.white.opacity(0.35))
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .jellyGlass(cornerRadius: 18, tint: Color.white.opacity(0.035))
                                }
                                .buttonStyle(JellyPressableStyle(scale: 0.98, hapticOnPress: false))
                            }
                        }
                        .padding(.bottom, 8)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 12)
        }
        .jellySheetSmallDetent(height: 460)
        .preferredColorScheme(.dark)
    }

    private func cardThumb(_ card: WalletCard) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.15, green: 0.15, blue: 0.17),
                    Color(red: 0.07, green: 0.07, blue: 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let image = card.artwork {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white.opacity(0.3))
            }
        }
        .frame(width: 72, height: 45)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }
}
