import StreymaCloudKit
import SwiftUI

/// Drives `SyncSettingsView` and the tvOS `TVSyncSettingsPane`: the pending
/// confirmation, the flow it opens and the coordinator call behind it.
@MainActor
@Observable
final class SyncSettingsModel {
    enum Prompt: Equatable {
        case switchTo(SyncBackendSelection)
        /// Streyma Cloud has no account on this device yet.
        case setUpStreymaCloud
        /// The Android devices that keep syncing without this one, by name.
        case leave(otherDeviceNames: [String])
        case deleteAccount
    }

    /// The flow a confirmation opens: a sheet, or a drill-in on tvOS.
    enum Sheet: Identifiable {
        case join
        case addDevice
        case restore
        case recoveryKey(String)

        var id: String {
            switch self {
            case .join: "join"
            case .addDevice: "addDevice"
            case .restore: "restore"
            case .recoveryKey: "recoveryKey"
            }
        }
    }

    struct Alert {
        var title: LocalizedStringKey
        var message: String
    }

    var prompt: Prompt?
    var sheet: Sheet?
    var alert: Alert?
    var deviceName = ""
    private(set) var isWorking = false
    /// The Leave confirmation was raised by the Sync With picker (Streyma
    /// Cloud → iCloud) rather than the Leave button, so it anchors there.
    private(set) var leaveFromPicker = false

    var isPromptPresented: Bool {
        get { prompt != nil }
        set { if !newValue { prompt = nil } }
    }

    var isAlertPresented: Bool {
        get { alert != nil }
        set { if !newValue { alert = nil } }
    }

    /// The picker asked for `target`: confirm first. Leaving Streyma Cloud for
    /// iCloud is a Leave; turning Streyma Cloud on without an account asks how.
    func request(_ target: SyncBackendSelection, using coordinator: CloudSyncCoordinator) {
        let current = coordinator.selectedBackend
        guard target != current, !isWorking else { return }
        switch target {
        case .streymacloud:
            prompt = coordinator.hasStreymaCloudAccount() ? .switchTo(.streymacloud) : .setUpStreymaCloud
        case .icloud where current == .streymacloud:
            requestLeave(using: coordinator, fromPicker: true)
        case .icloud, .off:
            prompt = .switchTo(target)
        }
    }

    /// Looks up the Android devices on the account first, so the warning can
    /// name them. Unreachable, the warning goes without names.
    func requestLeave(using coordinator: CloudSyncCoordinator, fromPicker: Bool = false) {
        guard !isWorking else { return }
        leaveFromPicker = fromPicker
        isWorking = true
        Task {
            let devices = await (try? coordinator.streymaCloudDevices()) ?? []
            isWorking = false
            let android = devices.filter { [StreymaCloudPlatform.android, .androidTV].contains(StreymaCloudPlatform(rawValue: $0.platform.lowercased())) }
            prompt = .leave(otherDeviceNames: android.map(\.name))
        }
    }

    /// `carryingPlaylists` false leaves the previous source's playlists behind.
    func switchBackend(to target: SyncBackendSelection, carryingPlaylists: Bool = true, using coordinator: CloudSyncCoordinator) {
        run(failureTitle: "Couldn’t Switch Sync") {
            try await coordinator.switchBackend(to: target, carryingPlaylists: carryingPlaylists)
        }
    }

    func createAccount(using coordinator: CloudSyncCoordinator) {
        run(failureTitle: "Couldn’t Create Account") { [weak self] in
            let recoveryKey = try await coordinator.createStreymaCloudAccount()
            self?.sheet = .recoveryKey(recoveryKey)
        }
    }

    func leave(carryingPlaylists: Bool = true, using coordinator: CloudSyncCoordinator) {
        run(failureTitle: "Couldn’t Leave Streyma Cloud") {
            try await coordinator.leaveStreymaCloud(carryingPlaylists: carryingPlaylists)
        }
    }

    func deleteAccount(using coordinator: CloudSyncCoordinator) {
        run(failureTitle: "Couldn’t Delete Account") {
            try await coordinator.deleteStreymaCloudAccount()
        }
    }

    /// Saves an edited device name; the server learns it while joined.
    func commitDeviceName(using coordinator: CloudSyncCoordinator) {
        guard deviceName.trimmingCharacters(in: .whitespacesAndNewlines) != coordinator.streymaCloudDeviceName else { return }
        let name = deviceName
        Task { [weak self] in
            do {
                try await coordinator.renameStreymaCloudDevice(to: name)
            } catch {
                self?.alert = Alert(title: "Couldn’t Rename This Device", message: StreymaCloudErrorDescription.actionMessage(for: error))
            }
            self?.deviceName = coordinator.streymaCloudDeviceName
        }
    }

    private func run(failureTitle: LocalizedStringKey, _ action: @escaping () async throws -> Void) {
        guard !isWorking else { return }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await action()
            } catch {
                alert = Alert(title: failureTitle, message: StreymaCloudErrorDescription.actionMessage(for: error))
            }
        }
    }
}
