//
//  PlaylistDuplicateAlert.swift
//  Streamen
//
//  Reports playlists that share an address, username and password once they
//  are on this device: arrived by sync, or edited into a copy of another.
//  Remove Duplicates keeps the oldest of each group and deletes the rest the
//  way Settings › Playlists does, so synced copies go too. Keep All remembers
//  the choice. The add form asks before adding one (LoginView).
//

import SwiftData
import SwiftUI

extension View {
    func playlistDuplicateAlert() -> some View {
        modifier(PlaylistDuplicateAlert())
    }
}

private struct PlaylistDuplicateAlert: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @Environment(CloudSyncCoordinator.self) private var cloudSync: CloudSyncCoordinator?
    @Query private var playlists: [Playlist]
    @State private var groups: [[Playlist]] = []

    /// Changes whenever a playlist comes, goes, or changes its source.
    private var signature: [String] {
        playlists.map { playlist in
            let key = PlaylistDuplicates.key(for: playlist)
            return "\(playlist.id.uuidString)#\(key?.hashValue ?? 0)"
        }
        .sorted()
    }

    private static func names(_ groups: [[Playlist]]) -> String {
        groups.map { group in
            group.map { "“\($0.name)”" }.formatted(.list(type: .and))
        }
        .formatted(.list(type: .and))
    }

    func body(content: Content) -> some View {
        content
            .task(id: signature) {
                groups = PlaylistDuplicates.unresolvedGroups(in: playlists)
            }
            .alert(
                "Duplicate Playlists",
                isPresented: Binding(get: { !groups.isEmpty }, set: { if !$0 { groups = [] } }),
                presenting: groups.isEmpty ? nil : groups
            ) { shown in
                Button("Remove Duplicates", role: .destructive) { removeDuplicates(in: shown) }
                Button("Keep All", role: .cancel) { keepAll(shown) }
            } message: { shown in
                Text("These playlists use the same address, username and password: \(Self.names(shown))")
            }
    }

    private func removeDuplicates(in shown: [[Playlist]]) {
        for group in shown {
            for extra in group.dropFirst() {
                deletePlaylist(extra, cloudSync: cloudSync, context: modelContext)
            }
        }
        groups = []
    }

    private func keepAll(_ shown: [[Playlist]]) {
        for group in shown {
            PlaylistDuplicates.allow(group.map(\.id))
        }
        groups = []
    }
}
