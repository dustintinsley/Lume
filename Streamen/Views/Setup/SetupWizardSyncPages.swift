//
//  SetupWizardSyncPages.swift
//  Streamen
//
//  The setup wizard's Sync page after the choice and its Playlist pages. Both
//  reuse Settings: the Sync With picker and its confirmations from Settings ›
//  Sync, and the delete confirmation and add-playlist flow from Settings ›
//  Playlists.
//

import SwiftData
import SwiftUI

// MARK: - Sync (after the choice)

/// The Sync page once the choice is made: the wait for the chosen backend's
/// first sync, then the same Sync With picker as Settings › Sync, so going
/// back here still lets the viewer change it. A change goes through
/// `SyncSettingsModel` with Settings' confirmations and Streamen Cloud flows.
struct SetupSyncStatusPage: View {
    let wizard: SetupWizardModel
    let coordinator: CloudSyncCoordinator
    /// The first sync is still running, with no playlist in the catalog yet.
    let isWaiting: Bool

    @State private var model = SyncSettingsModel()
    #if os(tvOS)
        @State private var route: TVStreamenCloudRoute?
    #endif

    private var waitMessage: LocalizedStringKey {
        coordinator.status.backend == .streamencloud || coordinator.status.isAwaitingLaunchJoin
            ? "Checking Streamen Cloud for your playlists…"
            : "Checking iCloud for your playlists…"
    }

    var body: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: SyncSetupText.systemImage(of: coordinator.selectedBackend),
            title: SyncSetupText.title,
            subtitle: SyncSetupText.subtitle,
            nextTitle: isWaiting ? "Continue Without Syncing" : SetupWizardText.next,
            isWorking: model.isWorking,
            onNext: isWaiting ? { coordinator.skipInitialSyncWait() } : nil
        ) {
            #if os(tvOS)
                if isWaiting {
                    HStack(spacing: 16) {
                        ProgressView()
                        Text(waitMessage)
                    }
                    .font(.system(size: TVSettingsMetrics.statusFontSize))
                    .padding(.horizontal, TVSettingsMetrics.rowHPadding)
                } else {
                    tvBackendRows
                }
            #else
                if isWaiting {
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                                .controlSize(.small)
                            Text(waitMessage)
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    SyncBackendPickerSection(coordinator: coordinator, model: model)
                    Section {
                        CloudSyncStatusText.detail(for: coordinator.status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } footer: {
                        Text(SyncSetupText.footnote)
                    }
                }
            #endif
        }
        #if os(tvOS)
        .alert(
            model.prompt.map(SyncSettingsPromptText.title) ?? Text(verbatim: ""),
            isPresented: $model.isPromptPresented,
            presenting: model.prompt
        ) { prompt in
            SyncSettingsPromptActions(prompt: prompt, model: model, coordinator: coordinator) { model.sheet = $0 }
        } message: { prompt in
            SyncSettingsPromptText.message(prompt, leaveTarget: coordinator.streamenCloudLeaveTarget)
        }
        .alert(
            model.alert?.title ?? "",
            isPresented: $model.isAlertPresented,
            presenting: model.alert
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { alert in
            Text(verbatim: alert.message)
        }
        .onChange(of: model.sheet?.id) { openRequestedFlow() }
        .fullScreenCover(isPresented: Binding(get: { route != nil }, set: { if !$0 { route = nil } })) {
            if let route {
                ScrollView {
                    TVStreamenCloudRouteDetail(route: route) { self.route = nil }
                        .frame(maxWidth: TVSettingsMetrics.contentMaxWidth, alignment: .leading)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                }
                .tvSettingsBackground()
            }
        }
        #else
        .syncSettingsFlows(model)
        #endif
    }

    #if os(tvOS)
        private var tvBackendRows: some View {
            VStack(alignment: .leading, spacing: 8) {
                TVSettingsSectionLabel("Sync With")
                ForEach(coordinator.availableBackends, id: \.self) { backend in
                    let isActive = coordinator.selectedBackend == backend
                    Button {
                        model.request(backend, using: coordinator)
                    } label: {
                        HStack(spacing: 16) {
                            Text(SyncSettingsPromptText.name(of: backend))
                            Spacer(minLength: 0)
                            if isActive {
                                TVSwitchRowCheckmark()
                            }
                        }
                    }
                    .buttonStyle(TVSettingsRowButtonStyle())
                    .modifier(TVSwitchRowActiveState(isActive: isActive))
                    .disabled(model.isWorking)
                }
                SetupWizardTVFootnote(SyncSetupText.footnote)
            }
        }

        /// The model asks for the iOS sheets; here each one is a cover.
        private func openRequestedFlow() {
            guard let sheet = model.sheet else { return }
            model.sheet = nil
            switch sheet {
            case .join: route = .join
            case .addDevice: route = .addDevice
            case .restore: route = .restore
            case let .recoveryKey(recoveryKey): route = .newAccountRecoveryKey(recoveryKey)
            }
        }
    #endif
}

// MARK: - Playlist

/// The Playlist page once the catalog has playlists (synced back, added here,
/// or on Run Setup Again): each one with Delete, plus Add Playlist. Delete
/// asks and deletes the way Settings › Playlists does, so the synced copies
/// go too; adding past the free playlist opens the paywall, as there.
struct SetupPlaylistListPage: View {
    let wizard: SetupWizardModel
    let playlists: [Playlist]

    @Environment(\.modelContext) private var modelContext
    @Environment(CloudSyncCoordinator.self) private var cloudSync: CloudSyncCoordinator?
    @State private var premium = PremiumManager.shared
    @State private var showingAddPlaylist = false
    @State private var showPaywall = false
    @State private var playlistToDelete: Playlist?
    @State private var showingCombinedView = false
    /// The playlist whose page (Settings' own, with Edit) is open.
    @State private var playlistToEdit: Playlist?
    @AppStorage(SyncFrequency.storageKey) private var syncFrequencyRaw = SyncFrequency.defaultValue.rawValue

    private var syncFrequency: Binding<SyncFrequency> {
        Binding(
            get: { SyncFrequency.resolve(syncFrequencyRaw) },
            set: { syncFrequencyRaw = $0.rawValue }
        )
    }

    /// Combined View appears once there's more than one playlist to combine.
    private var offersCombinedView: Bool {
        playlists.count > 1
    }

    private func openCombinedView() {
        if QuickSwitchResolver.combinedSettingsAction(playlists, isPremium: premium.isPremium) == .paywall {
            showPaywall = true
        } else {
            showingCombinedView = true
        }
    }

    private var sorted: [Playlist] {
        playlists.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var canAddPlaylist: Bool {
        premium.isPremium || playlists.isEmpty
    }

    private func addPlaylist() {
        if canAddPlaylist {
            showingAddPlaylist = true
        } else {
            showPaywall = true
        }
    }

    var body: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "list.bullet.rectangle.fill",
            title: "Your Playlists",
            subtitle: "Add another playlist or remove one you don’t want. You can change these anytime in Settings ▸ Playlists."
        ) {
            #if os(tvOS)
                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Playlists")
                    ForEach(sorted) { playlist in
                        Button {
                            playlistToEdit = playlist
                        } label: {
                            HStack(spacing: 16) {
                                Text(verbatim: playlist.name)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.forward")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .buttonStyle(TVSettingsRowButtonStyle())
                        .contextMenu {
                            Button(role: .destructive) {
                                playlistToDelete = playlist
                            } label: {
                                Label("Delete Playlist…", systemImage: "trash")
                            }
                        }
                    }
                    Button(action: addPlaylist) {
                        HStack(spacing: 16) {
                            Image(systemName: canAddPlaylist ? "plus" : "crown")
                            Text("Add Playlist")
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(TVSettingsRowButtonStyle())
                    SetupWizardTVFootnote("Select a playlist to edit it, or press and hold to delete it.")
                }
                if offersCombinedView {
                    VStack(alignment: .leading, spacing: 8) {
                        TVSettingsSectionLabel("Combined View")
                        SetupWizardTVFootnote("Set up Combined View in Settings ▸ Playlists.")
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Automatic Sync")
                    TVOptionCycleRow(title: "Refresh", valueLabel: String(localized: syncFrequency.wrappedValue.label)) {
                        let all = SyncFrequency.allCases
                        let index = all.firstIndex(of: syncFrequency.wrappedValue) ?? 0
                        syncFrequency.wrappedValue = all[(index + 1) % all.count]
                    }
                    SetupWizardTVFootnote(SetupPlaylistListPage.refreshFooter)
                }
            #else
                Section {
                    ForEach(sorted) { playlist in
                        HStack {
                            Button {
                                playlistToEdit = playlist
                            } label: {
                                HStack {
                                    Label {
                                        Text(verbatim: playlist.name)
                                    } icon: {
                                        Image(systemName: "list.bullet.rectangle")
                                    }
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.forward")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(Text("Opens the playlist’s settings"))
                            Button(role: .destructive) {
                                playlistToDelete = playlist
                            } label: {
                                Label("Delete Playlist…", systemImage: "trash")
                                    .labelStyle(.iconOnly)
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.red)
                        }
                    }
                    Button(action: addPlaylist) {
                        Label("Add Playlist", systemImage: canAddPlaylist ? "plus" : "crown")
                    }
                } header: {
                    Text("Playlists")
                }
                if offersCombinedView {
                    Section {
                        Button(action: openCombinedView) {
                            HStack(spacing: 6) {
                                Text("Combined View")
                                BetaBadge()
                                if !premium.isPremium {
                                    PremiumBadge()
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.forward")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    } footer: {
                        Text("Browse Live TV, Movies and Series from several playlists together.")
                    }
                }
                Section {
                    Picker("Refresh", selection: syncFrequency) {
                        ForEach(SyncFrequency.allCases) { frequency in
                            Text(frequency.label).tag(frequency)
                        }
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text("Automatic Sync")
                } footer: {
                    Text(SetupPlaylistListPage.refreshFooter)
                }
            #endif
        }
        .paywall(isPresented: $showPaywall, highlight: .multiplePlaylists)
        #if os(tvOS)
            .fullScreenCover(isPresented: $showingAddPlaylist) {
                LoginView(isModal: true)
            }
            .fullScreenCover(item: $playlistToEdit) { playlist in
                ScrollView {
                    PlaylistDetailView(playlist: playlist) { playlistToEdit = nil }
                        .frame(maxWidth: TVSettingsMetrics.contentMaxWidth, alignment: .leading)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                }
                .tvSettingsBackground()
            }
        #else
            .sheet(isPresented: $showingAddPlaylist) {
                    LoginView(isModal: true)
                }
                .sheet(item: $playlistToEdit) { playlist in
                    NavigationStack {
                        PlaylistDetailView(playlist: playlist)
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { playlistToEdit = nil }
                                }
                            }
                    }
                    #if os(macOS)
                    .frame(minWidth: 520, minHeight: 560)
                    #endif
                }
                .sheet(isPresented: $showingCombinedView) {
                    NavigationStack {
                        CombinedPlaylistsSettingsView()
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { showingCombinedView = false }
                                }
                            }
                    }
                    #if os(macOS)
                    .frame(minWidth: 520, minHeight: 520)
                    #endif
                }
        #endif
                .playlistDeleteConfirmation($playlistToDelete) {
                    deletePlaylist($0, cloudSync: cloudSync, context: modelContext)
                }
    }
}

/// The add-playlist form with the wizard's bar under it, while the catalog is
/// empty. Next without a playlist moves on; the app asks for one again once
/// setup ends.
struct SetupAddPlaylistPage: View {
    let wizard: SetupWizardModel

    var body: some View {
        #if os(tvOS)
            LoginView()
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    SetupWizardNavBar(wizard: wizard, nextTitle: "Not Now")
                        .frame(maxWidth: TVSettingsMetrics.contentMaxWidth, alignment: .leading)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                        .background(TVSettingsMetrics.background)
                }
                .onExitCommand { wizard.goBack() }
        #else
            LoginView()
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    SetupWizardNavBar(wizard: wizard, nextTitle: "Not Now")
                }
        #endif
    }
}

extension SetupPlaylistListPage {
    /// The same note Settings › Playlists shows under Refresh.
    static let refreshFooter: LocalizedStringKey = """
    Playlists refresh automatically in the background at this interval. \
    Disable a specific playlist's sync in its details. The TV guide refreshes on its own schedule.
    """
}
