//
//  LoginView+Duplicates.swift
//  Streamen
//
//  The add form asks before adding a playlist with the same address,
//  username and password as one already here (PlaylistDuplicates).
//

import SwiftData
import SwiftUI

/// The playlist the form was about to add, and the one it would duplicate.
struct PlaylistDuplicateCandidate {
    let playlist: Playlist
    let existing: [Playlist]

    var existingName: String {
        existing.first?.name ?? ""
    }
}

extension LoginView {
    /// Every add path ends here once its connection check passed.
    func insertAndFinish(_ playlist: Playlist) {
        let others = (try? modelContext.fetch(FetchDescriptor<Playlist>())) ?? []
        let matches = PlaylistDuplicates.matches(of: playlist, in: others)
        guard matches.isEmpty else {
            duplicateCandidate = PlaylistDuplicateCandidate(playlist: playlist, existing: matches)
            return
        }
        insert(playlist)
    }

    /// Add Anyway: remembered, so the duplicate alert doesn't ask again.
    func addAnyway(_ candidate: PlaylistDuplicateCandidate) {
        PlaylistDuplicates.allow([candidate.playlist.id] + candidate.existing.map(\.id))
        insert(candidate.playlist)
    }
}
