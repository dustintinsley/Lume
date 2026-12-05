import Foundation
import OSLog
import SwiftData

/// Why a backend switch was refused. Nothing changed.
enum SyncBackendSwitchError: Error, Equatable {
    /// This build can't use the backend: iCloud in a SIDE_LOAD build, or Streyma
    /// Cloud's store failed to open.
    case unavailable
    /// Streyma Cloud holds no account on this device: create or join one first.
    case notJoined
}

/// Why a backend switch ran.
enum SyncBackendSwitchCause {
    /// Started on this device: the user, or the server ending its membership.
    case local
    /// Following another Apple device's choice, so it isn't written back.
    case followingRecord
}

/// What the account-end notice reports: why the membership ended, and the
/// backend the device ended up on.
struct StreymaCloudAccountEndNotice: Equatable {
    let reason: StreymaCloudAccountEnd
    let resultingBackend: SyncBackendSelection

    var message: LocalizedStringResource {
        reason.noticeMessage(returnedToICloud: resultingBackend == .icloud)
    }
}

/// Switching the device's backend live, without a relaunch.
extension CloudSyncCoordinator {
    /// The backend this device syncs through.
    var selectedBackend: SyncBackendSelection {
        SyncBackendSelection(backend.kind)
    }

    /// Whether this build can sync through iCloud.
    var isICloudAvailable: Bool {
        #if SIDE_LOAD
            false
        #else
            backends[.icloud] != nil
        #endif
    }

    /// The backends the Settings picker offers, in order.
    var availableBackends: [SyncBackendSelection] {
        isICloudAvailable ? [.icloud, .streymacloud, .off] : [.streymacloud, .off]
    }

    /// The Streyma Cloud backend, created on first use: the account flows run on
    /// it before a switch attaches it.
    func streymaCloudBackend() throws -> StreymaCloudBackend {
        if let existing = backends[.streymacloud] as? StreymaCloudBackend {
            return existing
        }
        let created = try makeStreymaCloudBackend()
        register(created)
        return created
    }

    /// Makes `target` this device's backend and persists the choice. In order:
    /// stop the old backend → carry mirror-only data into the new mirror (a
    /// Streyma Cloud target empties its mirror and bookkeeping first, so it
    /// re-pulls) → rebuild the engine on the target's reset shadow namespace and
    /// repoint the mirror's readers → reconcile. The empty shadow makes that
    /// first reconcile a union merge: it can't read anything as deleted.
    ///
    /// Off keeps the engine and the readers on the previous mirror and never
    /// reconciles. Switches queue behind each other.
    ///
    /// `carryingPlaylists` false leaves the previous source's playlists behind:
    /// the ones its mirror holds are removed from this device before the union
    /// merge, so they stay in that source only. Playlists added while sync was
    /// Off aren't in any mirror, so they come along either way.
    func switchBackend(
        to target: SyncBackendSelection,
        cause: SyncBackendSwitchCause = .local,
        carryingPlaylists: Bool = true
    ) async throws {
        let previous = switchTask
        let task = Task {
            await previous?.value
            try await performSwitch(to: target, cause: cause, carryingPlaylists: carryingPlaylists)
        }
        switchTask = Task { _ = try? await task.value }
        try await task.value
    }

    /// The backend a launch starts on for the stored `choice`. A Streyma Cloud
    /// choice keeps its backend even while the keychain can't be read yet
    /// (before first unlock): the backend picks the identity up on a later pass.
    /// When the Streyma Cloud store can't open, the launch falls back to iCloud
    /// (Off where this build has no iCloud) without touching the stored choice.
    static func launchBackend(
        for choice: SyncBackendSelection,
        iCloud: any SyncBackend,
        makeStreymaCloudBackend: () throws -> StreymaCloudBackend
    ) -> any SyncBackend {
        #if SIDE_LOAD
            let fallback: any SyncBackend = OffBackend()
        #else
            let fallback = iCloud
        #endif
        switch choice {
        case .icloud:
            return fallback
        case .off:
            return OffBackend()
        case .streymacloud:
            do {
                return try makeStreymaCloudBackend()
            } catch {
                Logger.sync.error("Streyma Cloud store failed to open at launch: \(error)")
                return fallback
            }
        }
    }

    /// The server ended this device's Streyma Cloud membership; the backend has
    /// already dropped the identity. A revoked device goes Off; a deleted
    /// account sends the device back to iCloud, or Off where iCloud isn't
    /// available. Local data stays either way.
    func handleAccountEnded(_ reason: StreymaCloudAccountEnd) async {
        guard backend is StreymaCloudBackend else { return }
        do {
            try await switchBackend(to: accountEndTarget(for: reason))
        } catch {
            Logger.sync.error("Leaving Streyma Cloud failed: \(error)")
        }
        accountEndNotice = StreymaCloudAccountEndNotice(reason: reason, resultingBackend: selectedBackend)
    }

    /// Where the device goes when the server ends its membership for `reason`.
    private func accountEndTarget(for reason: StreymaCloudAccountEnd) -> SyncBackendSelection {
        reason == .accountDeleted ? streymaCloudLeaveTarget : .off
    }

    /// The account-end notice was seen.
    func dismissAccountEndNotice() {
        accountEndNotice = nil
    }

    private func performSwitch(
        to target: SyncBackendSelection,
        cause: SyncBackendSwitchCause,
        carryingPlaylists: Bool
    ) async throws {
        guard target != selectedBackend else {
            settings.backend = target
            return
        }
        let origin = selectedBackend
        let next = try resolveBackend(for: target)
        await suspendPasses()
        // Read before the target prepares its mirror: Streyma Cloud empties
        // its own, which can also be the one being read (rejoining from Off).
        let leftBehind = !carryingPlaylists && next.kind != nil ? await currentMirrorPlaylistIDs() : []
        let previous = backend
        previous.stop()
        if next.kind != nil, let targetMirror = next.mirrorContainer {
            do {
                try await carryOverMirrorData(into: targetMirror, preparedBy: next)
            } catch {
                Logger.sync.error("Backend switch failed while copying the mirror: \(error)")
                previous.attach(to: self)
                resumePasses()
                throw error
            }
        }
        for id in leftBehind {
            try? await engine.deleteCatalogPlaylist(id: id)
        }
        install(next)
        settings.backend = target
        var offDeletions: [UUID] = []
        if let kind = next.kind, let targetMirror = next.mirrorContainer {
            await replaceEngine(mirrorContainer: targetMirror, namespace: kind, resettingShadow: true)
            offDeletions = applyOffDeletions()
            for id in offDeletions {
                try? await engine.deletePlaylist(id: id)
            }
        }
        resumePasses()
        Logger.sync.notice("Sync backend switched to \(target.rawValue, privacy: .public)")
        onBackendSwitched?(origin, target, cause)
        guard next.kind != nil else { return }
        await next.start()
        for id in offDeletions {
            await next.recordPlaylistDeletion(id: id)
        }
        reconcile(reason: .queued, debounced: false)
    }

    // MARK: - Playlists across a switch

    private static let offDeletionsKey = "sync.offDeletedPlaylistIDs"

    /// A playlist deleted while sync was Off: Off writes no mirror, so the
    /// deletion waits here and is applied when sync turns back on. Without
    /// it, the next switch's union merge brings the playlist back.
    func noteOffDeletion(of id: UUID) {
        var ids = defaults.stringArray(forKey: Self.offDeletionsKey) ?? []
        guard !ids.contains(id.uuidString) else { return }
        ids.append(id.uuidString)
        defaults.set(ids, forKey: Self.offDeletionsKey)
    }

    /// Takes the deletions made while Off, clearing them.
    private func applyOffDeletions() -> [UUID] {
        let ids = (defaults.stringArray(forKey: Self.offDeletionsKey) ?? []).compactMap(UUID.init(uuidString:))
        defaults.removeObject(forKey: Self.offDeletionsKey)
        return ids
    }

    /// The playlists the engine's current mirror holds: the outgoing source's
    /// (with sync Off, the last source used).
    private func currentMirrorPlaylistIDs() async -> [UUID] {
        let container = mirrorContainer
        return await Task.detached {
            let rows = (try? ModelContext(container).fetch(FetchDescriptor<SyncedPlaylist>())) ?? []
            return rows.map(\.id)
        }.value
    }

    private func resolveBackend(for target: SyncBackendSelection) throws -> any SyncBackend {
        switch target {
        case .icloud:
            guard isICloudAvailable, let iCloud = backends[.icloud] else { throw SyncBackendSwitchError.unavailable }
            return iCloud
        case .streymacloud:
            let streymaCloud: StreymaCloudBackend
            do {
                streymaCloud = try streymaCloudBackend()
            } catch {
                throw SyncBackendSwitchError.unavailable
            }
            guard streymaCloud.isJoined else { throw SyncBackendSwitchError.notJoined }
            return streymaCloud
        case .off:
            return backends[.off] ?? OffBackend()
        }
    }

    /// Snapshots the current mirror before `next` prepares its own (Streyma Cloud
    /// empties it), so this also works when the two are the same store
    /// (rejoining from Off).
    private func carryOverMirrorData(into target: ModelContainer, preparedBy next: any SyncBackend) async throws {
        let activeProfileID = ActiveProfileStore.current(in: defaults) ?? UserProfile.defaultProfileID
        let snapshot = try await SyncMirrorSeeder.snapshot(of: mirrorContainer, activeProfileID: activeProfileID)
        try await next.prepareMirrorForAttach()
        try await SyncMirrorSeeder.seed(snapshot, into: target)
    }
}
