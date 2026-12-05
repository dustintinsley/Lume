import Foundation

/// Streyma Cloud pairing, for the pairing sheet: views reach the backend only
/// through this facade.
extension CloudSyncCoordinator {
    /// Joins an account through pairing (the code goes to `onCode` to show),
    /// then makes Streyma Cloud this device's backend. Cancel the calling task to
    /// stop waiting.
    func joinStreymaCloud(onCode: (StreymaCloudPairingCode) -> Void) async throws {
        try await streymaCloudBackend().joinWithPairingCode(onCode: onCode)
        try await switchBackend(to: .streymacloud)
    }

    /// The device waiting behind `code`, for the user to confirm.
    func lookUpStreymaCloudPairing(code: String) async throws -> StreymaCloudPendingDevice {
        try await streymaCloudBackend().lookUpPairing(code: code)
    }

    /// Adds the confirmed device to this device's account.
    func confirmStreymaCloudPairing(_ device: StreymaCloudPendingDevice) async throws {
        try await streymaCloudBackend().confirmPairing(device)
    }
}
