import SwiftData
import SwiftUI

struct LibraryToolbarModifier: ViewModifier {
    let playlists: [Playlist]
    @Binding var selectedPlaylistID: String
    @Binding var categorySortRaw: String
    @Binding var contentSortRaw: String
    @Binding var showingSync: Bool
    @Binding var showingSettings: Bool
    @Environment(\.catalogScope) private var catalogScope
    /// The page Settings opens on, set by the switcher's Combined entry and
    /// cleared when Settings closes so the toolbar's own gear opens the root.
    @State private var settingsRoute: SettingsRoute?
    @State private var showPaywall = false
    @State private var paywallHighlight: PremiumFeature?

    @Environment(DeepLinkRouter.self) private var router: DeepLinkRouter?
    #if os(macOS)
        @Environment(\.openSettings) private var openSettings
    #endif
    /// A new identity for each opening, so Settings always starts on its
    /// first page, scrolled to the top, however it was left last time.
    @State private var settingsOpening = UUID()

    func body(content: Content) -> some View {
        content
            .toolbar {
                if playlists.offersPlaylistSwitch {
                    ToolbarItem(placement: .automatic) { playlistSwitcher }
                }

                ToolbarItem(placement: .automatic) {
                    SortMenu(categorySortRaw: $categorySortRaw, contentSortRaw: $contentSortRaw)
                }

                // One ToolbarItem each, deliberately not an HStack in a single
                // item: when the bar runs out of room it moves surplus items
                // into a "..." overflow menu, and an item whose content is a
                // stack of buttons has no menu representation — it was dropped
                // outright, leaving no way to reach Settings at all. Separate
                // items degrade into menu rows instead. The titles also give the
                // menu rows (and VoiceOver) real names rather than the symbols'
                // defaults.
                ToolbarItem(placement: .automatic) {
                    if catalogScope.isCombined {
                        LibrarySyncButton(playlists: playlists, scope: catalogScope, showingSync: $showingSync)
                    } else {
                        LibrarySyncMenu(playlists: playlists, scope: catalogScope, showingSync: $showingSync)
                    }
                }

                ToolbarItem(placement: .automatic) {
                    settingsButton
                }
            }
            // macOS has only the Settings window (`MacSettingsView`); the
            // list sheet is iOS's.
            #if !os(macOS)
            .sheet(
                isPresented: $showingSettings,
                // Settings is a sheet on this toolbar, invisible to the browse
                // root that raises the rating prompt and the root notices — so
                // it reports itself, the way the paywall and the players do.
                onDismiss: {
                    settingsRoute = nil
                    ScreenOccupancy.shared.noteBlockingSheetDismissed()
                },
                content: {
                    SettingsView(opening: settingsRoute)
                        .id(settingsOpening)
                        .onAppear { ScreenOccupancy.shared.noteBlockingSheetAppeared() }
                }
            )
            .onChange(of: showingSettings) { _, isShowing in
                if isShowing { settingsOpening = UUID() }
            }
            #endif
            .paywall(isPresented: $showPaywall, highlight: paywallHighlight)
            .sheet(isPresented: $showingSync) {
                SyncActivityView()
            }
            // A pairing link's add-device sheet is presented from the browse
            // root, which can't present over these.
            .onChange(of: router?.cloudPairingRequest?.id) { _, request in
                guard request != nil else { return }
                showingSettings = false
                showingSync = false
            }
    }

    private var playlistSwitcher: some View {
        PlaylistSwitcher(
            playlists: playlists,
            selectedPlaylistID: $selectedPlaylistID,
            presentPaywall: { feature in
                paywallHighlight = feature
                showPaywall = true
            },
            openCombinedSettings: {
                #if os(macOS)
                    MacSettingsRouter.shared.pendingRoute = .combinedView
                    openSettings()
                #else
                    settingsRoute = .combinedView
                    showingSettings = true
                #endif
            }
        )
    }
}

/// Starts a sync of the playlist on screen (every due member while Combined
/// is) behind the library and opens the activity sheet; while one is running,
/// or after one failed, it shows that and only opens the sheet. Starting a sync
/// opens nothing: the button's ring is the progress. Its own view so the
/// queue's state re-renders this button only.
private struct LibrarySyncButton: View {
    let playlists: [Playlist]
    let scope: CatalogScope
    @Binding var showingSync: Bool
    @Environment(AutoSyncQueue.self) private var autoSyncQueue: AutoSyncQueue?
    @Environment(\.modelContext) private var modelContext
    @AppStorage(SyncFrequency.storageKey) private var syncFrequencyRaw: String = SyncFrequency.defaultValue.rawValue

    var body: some View {
        Button {
            if !startIfIdle() {
                showingSync = true
            }
        } label: {
            LibrarySyncLabel()
        }
    }

    /// Starts a sync when nothing is running and the last one didn't fail, and
    /// says whether it did. A failed sync is left for the sheet to show, with
    /// its own Try Again.
    private func startIfIdle() -> Bool {
        guard let autoSyncQueue, !autoSyncQueue.isBusy, autoSyncQueue.recentFailure() == nil else { return false }
        if scope.isCombined {
            autoSyncQueue.enqueueManualMembers(
                scope: scope,
                playlists: playlists,
                frequency: SyncFrequency.resolve(syncFrequencyRaw),
                context: modelContext
            )
        } else if let playlist = playlists.primaryMember(of: scope) {
            autoSyncQueue.sync(playlist, context: modelContext)
        } else {
            return false
        }
        return true
    }
}

/// The Sync button's face: the running sync's progress as a ring, a warning
/// glyph after one failed, the plain sync glyph otherwise. Its own view so the
/// queue's state re-renders this alone.
private struct LibrarySyncLabel: View {
    @Environment(AutoSyncQueue.self) private var autoSyncQueue: AutoSyncQueue?

    var body: some View {
        if let running = autoSyncQueue?.running {
            // A plain view rather than a `Label`: the bar draws a
            // `Label` whose icon isn't an image as its title text.
            SyncToolbarRing(progress: running.progress)
        } else if autoSyncQueue?.recentFailure() != nil {
            Label("Sync", systemImage: "exclamationmark.arrow.triangle.2.circlepath")
        } else {
            Label("Sync", systemImage: "arrow.triangle.2.circlepath")
        }
    }
}

/// Sync for a single playlist: a click (or tap) syncs the playlist and then
/// the guide behind the library, the button's ring showing progress; a long press (on
/// macOS, the menu arrow or a click-and-hold) offers each on its own. While a
/// sync runs, or after one failed, it only opens the sheet.
private struct LibrarySyncMenu: View {
    let playlists: [Playlist]
    let scope: CatalogScope
    @Binding var showingSync: Bool
    @Environment(AutoSyncQueue.self) private var autoSyncQueue: AutoSyncQueue?
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        // A toolbar `Menu` draws only an image or text for its label, so the
        // progress ring would vanish inside one. While a sync runs the control
        // is a plain button instead, which draws the ring and opens the sheet,
        // just as the menu's tap did then.
        if autoSyncQueue?.running != nil {
            Button {
                showingSync = true
            } label: {
                LibrarySyncLabel()
            }
        } else {
            syncMenu
        }
    }

    private var syncMenu: some View {
        Menu {
            Button {
                startSync(refreshingGuide: true)
            } label: {
                Label("Playlist and TV Guide", systemImage: "arrow.triangle.2.circlepath")
            }
            Button {
                startSync(refreshingGuide: false)
            } label: {
                Label("Playlist Only", systemImage: "list.bullet")
            }
            Button {
                EPGSyncService.shared.syncNow()
            } label: {
                Label("TV Guide Only", systemImage: "calendar")
            }
            .disabled(EPGSyncService.shared.isSyncing)
        } label: {
            LibrarySyncLabel()
        } primaryAction: {
            startSync(refreshingGuide: true)
        }
    }

    /// Starts the sync in the background with nothing opened over the library.
    /// While one runs, or after one failed, it opens the sheet instead (a
    /// failure is left for the sheet to show, with its own Try Again).
    private func startSync(refreshingGuide: Bool) {
        if let autoSyncQueue, !autoSyncQueue.isBusy, autoSyncQueue.recentFailure() == nil,
           let playlist = playlists.primaryMember(of: scope) {
            autoSyncQueue.sync(playlist, refreshesGuide: refreshingGuide, context: modelContext)
        } else {
            showingSync = true
        }
    }
}

/// The Sync button while a sync runs: its progress as a ring. Its own view so
/// the per-batch progress writes re-render it alone.
private struct SyncToolbarRing: View {
    let progress: SyncProgress

    var body: some View {
        SyncProgressRing(fraction: progress.overallFraction, lineWidth: 2.5)
            .foregroundStyle(Color.accentColor)
            .frame(width: 22, height: 22)
            .accessibilityElement()
            .accessibilityLabel(Text("Sync"))
            .accessibilityValue(progress.overallPercent)
    }
}

extension LibraryToolbarModifier {
    /// The gear: the Settings window on macOS (`MacSettingsView`, as ⌘,
    /// opens it), the Settings sheet elsewhere.
    @ViewBuilder
    var settingsButton: some View {
        #if os(macOS)
            SettingsLink {
                Label("Settings", systemImage: "gear")
            }
        #else
            Button {
                showingSettings = true
            } label: {
                Label("Settings", systemImage: "gear")
            }
        #endif
    }
}

struct LibraryToolbarConfiguration {
    let playlists: [Playlist]
    @Binding var selectedPlaylistID: String
    @Binding var categorySortRaw: String
    @Binding var contentSortRaw: String
    @Binding var showingSync: Bool
    @Binding var showingSettings: Bool
}

extension View {
    func libraryToolbar(config: LibraryToolbarConfiguration) -> some View {
        #if os(tvOS)
            // tvOS surfaces sync/settings/sorting through the tab bar instead.
            return self
        #else
            return modifier(LibraryToolbarModifier(
                playlists: config.playlists,
                selectedPlaylistID: config.$selectedPlaylistID,
                categorySortRaw: config.$categorySortRaw,
                contentSortRaw: config.$contentSortRaw,
                showingSync: config.$showingSync,
                showingSettings: config.$showingSettings
            ))
        #endif
    }
}
