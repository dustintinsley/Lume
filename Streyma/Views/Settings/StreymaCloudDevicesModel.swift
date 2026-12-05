import SwiftUI

/// Drives `StreymaCloudDevicesView` and `TVStreymaCloudDevicesStep`: the live
/// device list and removals.
@MainActor
@Observable
final class StreymaCloudDevicesModel {
    /// Nil until the first fetch lands.
    private(set) var devices: [StreymaCloudDeviceInfo]?
    private(set) var errorMessage: String?
    private(set) var isLoading = false
    /// The device whose removal is in flight.
    private(set) var removingID: UUID?
    /// The device waiting for the removal confirmation.
    var pendingRemoval: StreymaCloudDeviceInfo?

    var isRemovalPresented: Bool {
        get { pendingRemoval != nil }
        set { if !newValue { pendingRemoval = nil } }
    }

    func load(using coordinator: CloudSyncCoordinator?) async {
        guard let coordinator else {
            errorMessage = StreymaCloudErrorDescription.message(for: StreymaCloudAccountError.unavailable)
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let fetched = try await coordinator.streymaCloudDevices()
            devices = fetched
            errorMessage = nil
        } catch {
            if !Task.isCancelled, !(error is CancellationError) {
                errorMessage = StreymaCloudErrorDescription.message(for: error)
            }
        }
    }

    func remove(_ device: StreymaCloudDeviceInfo, using coordinator: CloudSyncCoordinator?) async {
        guard !device.isCurrent, removingID == nil else { return }
        guard let coordinator else {
            errorMessage = StreymaCloudErrorDescription.message(for: StreymaCloudAccountError.unavailable)
            return
        }
        removingID = device.id
        errorMessage = nil
        defer { removingID = nil }
        do {
            try await coordinator.revokeStreymaCloudDevice(id: device.id)
            devices?.removeAll { $0.id == device.id }
        } catch {
            errorMessage = StreymaCloudErrorDescription.message(for: error)
        }
    }
}
