import Foundation

/// Streyma Cloud membership for the Sync settings: turning it on with a new
/// account, leaving, deleting the account and naming this device. Views reach
/// the backend only through this facade.
extension CloudSyncCoordinator {
    /// Whether this device holds a usable Streyma Cloud account, so switching to
    /// Streyma Cloud needs no create-or-join step. Opens the Streyma Cloud store on
    /// first use; call it from actions, not from a view body.
    func hasStreymaCloudAccount() -> Bool {
        (try? streymaCloudBackend())?.isJoined ?? false
    }

    /// Where leaving Streyma Cloud takes this device: iCloud, or Off where this
    /// build has no iCloud.
    var streymaCloudLeaveTarget: SyncBackendSelection {
        isICloudAvailable ? .icloud : .off
    }

    /// Creates an account, makes Streyma Cloud this device's backend and returns
    /// the recovery key to show. Never log it.
    func createStreymaCloudAccount() async throws -> String {
        let recoveryKey = try await streymaCloudBackend().createAccount()
        try await switchBackend(to: .streymacloud)
        return recoveryKey
    }

    /// Leaves Streyma Cloud on this device: switches to `streymaCloudLeaveTarget`,
    /// then removes this device from the account's device list (best effort).
    /// The account, its data and the keychain identity stay.
    /// `carryingPlaylists` false leaves the account's playlists behind (see
    /// `switchBackend(to:cause:carryingPlaylists:)`).
    func leaveStreymaCloud(carryingPlaylists: Bool = true) async throws {
        try await switchBackend(to: streymaCloudLeaveTarget, carryingPlaylists: carryingPlaylists)
        await (try? streymaCloudBackend())?.leave()
    }

    /// Deletes the account on the server, then switches to
    /// `streymaCloudLeaveTarget`. Throws, without switching, when the server can't
    /// be reached: a deletion is never queued. Local data stays.
    func deleteStreymaCloudAccount() async throws {
        try await streymaCloudBackend().deleteAccount()
        try await switchBackend(to: streymaCloudLeaveTarget)
    }

    /// The name this device shows in the account's device list.
    var streymaCloudDeviceName: String {
        settings.deviceName
    }

    /// Renames this device locally and, while joined, on the server.
    func renameStreymaCloudDevice(to name: String) async throws {
        try await streymaCloudBackend().renameDevice(to: name)
    }
}
