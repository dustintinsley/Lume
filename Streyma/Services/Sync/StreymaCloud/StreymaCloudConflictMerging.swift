import Foundation
import StreymaCloudKit

/// A mirror model whose conflicting edits the Streyma Cloud transport resolves with
/// the collection's `CloudSyncMerge` value policy — the same policy the iCloud
/// engine applies, so a conflict resolves alike on either backend.
nonisolated protocol StreymaCloudConflictMerging: StreymaCloudPayloadMappable {
    /// Resolves a conflict in place: `self` holds the local value, `remote` the
    /// server's. Both are uninserted scratch copies.
    func mergeStreymaCloudConflict(with remote: Self) throws
}

private nonisolated extension StreymaCloudConflictMerging {
    /// For whole-record policies, whose merge always picks one side: takes every
    /// field of `remote` when it won, and keeps `self` otherwise.
    func adopt<Values: Equatable>(_ merged: Values, ifRemote remoteValues: Values, from remote: Self) throws {
        guard merged == remoteValues else { return }
        try applyStreymaCloudFields(StreymaCloudPayloadCodec.Fields(remote.streymaCloudFields))
    }
}

nonisolated extension StreymaCloudPayloadCodec {
    /// The conflict-merging model a record `type` maps to; nil for a type this
    /// build doesn't know.
    static func mergingModelType(forRecordType type: String) -> (any StreymaCloudConflictMerging.Type)? {
        modelType(forRecordType: type) as? any StreymaCloudConflictMerging.Type
    }
}

nonisolated extension SyncedPlaylist: StreymaCloudConflictMerging {
    func mergeStreymaCloudConflict(with remote: SyncedPlaylist) throws {
        let remoteValues = CloudSyncEngine.values(from: remote)
        let merged = PlaylistConfigValues.mergeConflict(local: CloudSyncEngine.values(from: self), cloud: remoteValues)
        try adopt(merged, ifRemote: remoteValues, from: remote)
    }
}

nonisolated extension UserContentState: StreymaCloudConflictMerging {
    func mergeStreymaCloudConflict(with remote: UserContentState) throws {
        let merged = ContentStateValues.mergeConflict(
            local: CloudSyncEngine.values(from: self),
            cloud: CloudSyncEngine.values(from: remote)
        )
        watchProgress = merged.watchProgress
        isWatched = merged.isWatched
        lastWatchedDate = merged.lastWatchedDate
        isFavorite = merged.isFavorite
        addedToWatchlistDate = merged.addedToWatchlistDate
        favoriteOrder = merged.favoriteOrder
        recommendationVoteRaw = merged.recommendationVoteRaw
        isHidden = merged.isHidden
        customOrder = merged.customOrder
        updatedAt = max(updatedAt, remote.updatedAt)
    }
}

nonisolated extension UserProfile: StreymaCloudConflictMerging {
    func mergeStreymaCloudConflict(with remote: UserProfile) throws {
        let merged = ProfileValues.mergeConflict(
            local: CloudSyncEngine.values(from: self),
            cloud: CloudSyncEngine.values(from: remote)
        )
        name = merged.name
        symbolName = merged.symbolName
        colorRaw = merged.colorRaw
        createdAt = merged.createdAt
        sortOrder = merged.sortOrder
        isChild = merged.isChild
        updatedAt = merged.updatedAt
    }
}

nonisolated extension SyncedEPGSource: StreymaCloudConflictMerging {
    func mergeStreymaCloudConflict(with remote: SyncedEPGSource) throws {
        let remoteValues = CloudSyncEngine.values(from: remote)
        let merged = EPGSourceValues.mergeConflict(local: CloudSyncEngine.values(from: self), cloud: remoteValues)
        try adopt(merged, ifRemote: remoteValues, from: remote)
    }
}

nonisolated extension SyncedParentalPIN: StreymaCloudConflictMerging {
    func mergeStreymaCloudConflict(with remote: SyncedParentalPIN) throws {
        let remoteValues = ParentalPINValues(hash: remote.pinHash)
        let merged = ParentalPINValues.mergeConflict(local: ParentalPINValues(hash: pinHash), cloud: remoteValues)
        try adopt(merged, ifRemote: remoteValues, from: remote)
    }
}

nonisolated extension SyncedCategoryRestriction: StreymaCloudConflictMerging {
    func mergeStreymaCloudConflict(with remote: SyncedCategoryRestriction) throws {
        let remoteValues = CategoryRestrictionValues(isRestricted: remote.isRestricted)
        let merged = CategoryRestrictionValues.mergeConflict(
            local: CategoryRestrictionValues(isRestricted: isRestricted),
            cloud: remoteValues
        )
        try adopt(merged, ifRemote: remoteValues, from: remote)
    }
}

nonisolated extension SyncedSportsFollow: StreymaCloudConflictMerging {
    func mergeStreymaCloudConflict(with remote: SyncedSportsFollow) throws {
        let remoteValues = CloudSyncEngine.values(from: remote)
        let merged = SportsFollowValues.mergeConflict(local: CloudSyncEngine.values(from: self), cloud: remoteValues)
        try adopt(merged, ifRemote: remoteValues, from: remote)
    }
}

nonisolated extension SyncedRecordingServer: StreymaCloudConflictMerging {
    func mergeStreymaCloudConflict(with remote: SyncedRecordingServer) throws {
        let remoteValues = CloudSyncEngine.values(from: remote)
        let merged = RecordingServerValues.mergeConflict(local: CloudSyncEngine.values(from: self), cloud: remoteValues)
        try adopt(merged, ifRemote: remoteValues, from: remote)
    }
}

nonisolated extension SyncedLiveTVPreferences: StreymaCloudConflictMerging {
    func mergeStreymaCloudConflict(with remote: SyncedLiveTVPreferences) throws {
        let remoteValues = LiveTVPreferenceValues(
            showsFavorites: remote.showsFavorites,
            showsRecentlyWatched: remote.showsRecentlyWatched
        )
        let merged = LiveTVPreferenceValues.mergeConflict(
            local: LiveTVPreferenceValues(showsFavorites: showsFavorites, showsRecentlyWatched: showsRecentlyWatched),
            cloud: remoteValues
        )
        try adopt(merged, ifRemote: remoteValues, from: remote)
    }
}
