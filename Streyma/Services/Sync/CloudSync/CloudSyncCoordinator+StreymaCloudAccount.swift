import Foundation

/// Streyma Cloud devices and recovery key, for the Sync settings: views reach the
/// backend only through this facade.
extension CloudSyncCoordinator {
    /// The account's devices that still sync, this device first.
    func streymaCloudDevices() async throws -> [StreymaCloudDeviceInfo] {
        try await streymaCloudBackend().devices()
    }

    /// Removes another device from the account. This device leaves instead.
    func revokeStreymaCloudDevice(id: UUID) async throws {
        try await streymaCloudBackend().revokeDevice(id: id)
    }

    /// Clears the "recovery key not viewed" badge on Settings ▸ Sync.
    func markStreymaCloudRecoveryKeyViewed() {
        try? streymaCloudBackend().markRecoveryKeyViewed()
    }

    /// The joined account's recovery key, for showing on screen: reading it
    /// clears the "not viewed" badge. Never log it.
    func revealStreymaCloudRecoveryKey() throws -> String {
        let recoveryKey = try streymaCloudBackend().recoveryKey()
        markStreymaCloudRecoveryKeyViewed()
        return recoveryKey
    }

    /// Joins the account `recoveryKey` belongs to, then makes Streyma Cloud this
    /// device's backend.
    func restoreStreymaCloud(recoveryKey: String) async throws {
        try await streymaCloudBackend().restore(recoveryKey: recoveryKey)
        try await switchBackend(to: .streymacloud)
    }
}
