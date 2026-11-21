//
//  PlaylistDuplicates.swift
//  Streamen
//
//  Finds playlists that point at the same source: the same address, username
//  and password. Adding one asks first (LoginView); one that arrives by sync
//  is reported afterwards (PlaylistDuplicateAlert). Copies the user chose to
//  keep are remembered by pair, so they aren't reported again.
//

import Foundation

nonisolated enum PlaylistDuplicates {
    /// What makes two playlists the same source. Never logged or stored.
    struct Key: Hashable {
        let url: String
        let username: String
        let password: String
    }

    private static let allowedPairsKey = "playlists.allowedDuplicatePairs"

    /// The address compared case-insensitively, without surrounding spaces
    /// or trailing slashes. Nil for a playlist with no address.
    static func key(url: String, username: String, password: String) -> Key? {
        var normalized = url.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while normalized.hasSuffix("/") {
            normalized.removeLast()
        }
        guard !normalized.isEmpty else { return nil }
        return Key(
            url: normalized,
            username: username.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password
        )
    }

    static func key(for playlist: Playlist) -> Key? {
        key(url: playlist.serverURL, username: playlist.username, password: playlist.password)
    }

    /// The existing playlists that `candidate` would duplicate.
    static func matches(of candidate: Playlist, in playlists: [Playlist]) -> [Playlist] {
        guard let key = key(for: candidate) else { return [] }
        return playlists.filter { $0.id != candidate.id && Self.key(for: $0) == key }
    }

    /// Groups of two or more playlists sharing a key, oldest first in each,
    /// leaving out groups whose every pair the user chose to keep.
    static func unresolvedGroups(in playlists: [Playlist], defaults: UserDefaults = .standard) -> [[Playlist]] {
        let allowed = allowedPairs(in: defaults)
        var byKey: [Key: [Playlist]] = [:]
        for playlist in playlists {
            guard let key = key(for: playlist) else { continue }
            byKey[key, default: []].append(playlist)
        }
        return byKey.values
            .filter { $0.count > 1 }
            .map { $0.sorted { $0.addedAt < $1.addedAt } }
            .filter { group in
                pairs(of: group.map(\.id)).contains { !allowed.contains($0) }
            }
            .sorted { $0[0].addedAt < $1[0].addedAt }
    }

    /// The user chose to keep these copies together.
    static func allow(_ ids: [UUID], defaults: UserDefaults = .standard) {
        var allowed = allowedPairs(in: defaults)
        allowed.formUnion(pairs(of: ids))
        defaults.set(Array(allowed).sorted(), forKey: allowedPairsKey)
    }

    private static func allowedPairs(in defaults: UserDefaults) -> Set<String> {
        Set(defaults.stringArray(forKey: allowedPairsKey) ?? [])
    }

    private static func pairs(of ids: [UUID]) -> [String] {
        let sorted = ids.map(\.uuidString).sorted()
        var result: [String] = []
        for (index, first) in sorted.enumerated() {
            for second in sorted[(index + 1)...] {
                result.append("\(first)|\(second)")
            }
        }
        return result
    }
}
