//
//  SetupWizardView.swift
//  Streamen
//
//  The first-run setup wizard: Appearance (not on tvOS), Streamen Pro, Sync,
//  Playlist, TV Guide, Library, Home, Live TV, Sports, Player, Connected
//  Services, Done, one page at a time with Back, Next and Skip Setup on each.
//  Shown by
//  ContentView in place of the main UI until it finishes or is skipped
//  (`SetupWizardSettings`); Settings › About › Run Setup Again brings it back.
//
//  The Sync page is the existing first-run sync choice (`SyncSetupView`) and
//  keeps its logic and restore paths. Once a backend is chosen, the page waits
//  for that backend's first sync like the launch gate always has, then moves
//  on by itself. Going back to it still lets the viewer change the backend.
//  The Playlist page shows the form while the catalog is empty, and otherwise
//  the playlists there with Delete and Add Playlist, Combined View (with two
//  or more) and the Refresh interval; adding one stays on the page. A playlist added here
//  starts downloading at once, in the queue the main UI takes over.
//

import SwiftData
import SwiftUI

struct SetupWizardView: View {
    let wizard: SetupWizardModel
    let coordinator: CloudSyncCoordinator?
    let autoSyncQueue: AutoSyncQueue

    @Environment(\.modelContext) private var modelContext
    @Query private var playlists: [Playlist]

    /// The Sync page has to hold: the choice is up, or the chosen backend's
    /// first sync hasn't landed and the catalog is still empty.
    private var isSyncBlocking: Bool {
        guard let coordinator else { return false }
        return coordinator.status.isAwaitingBackendChoice
            || (!coordinator.status.isLaunchGateOpen && playlists.isEmpty)
    }

    var body: some View {
        Group {
            switch wizard.page {
            case .appearance:
                SetupAppearancePage(wizard: wizard)
            case .pro:
                SetupProPage(wizard: wizard)
            case .sync:
                syncPage
            case .playlist:
                if playlists.isEmpty {
                    SetupAddPlaylistPage(wizard: wizard)
                } else {
                    SetupPlaylistListPage(wizard: wizard, playlists: playlists)
                }
            case .guide:
                SetupGuidePage(wizard: wizard)
            case .library:
                SetupLibraryPage(wizard: wizard)
            case .home:
                SetupHomePage(wizard: wizard)
            case .liveTV:
                SetupLiveTVPage(wizard: wizard)
            case .player:
                SetupPlayerPage(wizard: wizard)
            case .sports:
                SetupSportsPage(wizard: wizard)
            case .connectedServices:
                SetupConnectedServicesPage(wizard: wizard)
            case .done:
                SetupDonePage(wizard: wizard, playlistCount: playlists.count)
            }
        }
        .id(wizard.page)
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.2), value: wizard.page)
        .environment(autoSyncQueue)
        .onChange(of: isSyncBlocking) { wasBlocking, isBlocking in
            // The choice is made and its first sync is in: on to the playlist.
            if wasBlocking, !isBlocking, wizard.page == .sync, wizard.showedBackendChoice {
                wizard.page = .playlist
            }
        }
        .onChange(of: playlists.count) { oldCount, newCount in
            guard newCount > oldCount else { return }
            // A playlist added here starts downloading at once; the catalog
            // loading in at launch doesn't. The page stays on Playlists, now
            // listing it, so another can be added before Next.
            startDownloadingAddedPlaylists()
        }
    }

    @ViewBuilder
    private var syncPage: some View {
        if let coordinator {
            if coordinator.status.isAwaitingBackendChoice {
                SyncSetupView(coordinator: coordinator, wizard: wizard)
                    .onAppear { wizard.showedBackendChoice = true }
            } else {
                SetupSyncStatusPage(wizard: wizard, coordinator: coordinator, isWaiting: isSyncBlocking)
            }
        } else {
            // Previews: no coordinator, nothing to choose.
            SetupLibraryPage(wizard: wizard)
        }
    }

    /// The playlist just added through the form syncs now rather than when
    /// setup ends. The main UI's queue sees it as already started.
    /// Returns whether there was one.
    @discardableResult
    private func startDownloadingAddedPlaylists() -> Bool {
        let added = playlists.filter { AutoSync.addedThisSession.contains($0.id) && $0.lastSyncDate == nil }
        for playlist in added {
            autoSyncQueue.sync(playlist, context: modelContext)
        }
        return !added.isEmpty
    }
}
