import Foundation
@testable import Streyma
import StreymaCloudKit
import SwiftUI
import Testing

/// The backend-neutral status: Streyma Cloud errors map onto connection states,
/// the status text follows the active backend, and iCloud reads as before.
@MainActor
struct CloudSyncStatusTests {
    @Test func `errors from Streyma Cloud map onto connection states`() {
        #expect(StreymaCloudSyncState(error: .deviceRevoked) == .revoked)
        #expect(StreymaCloudSyncState(error: .accountDeleted) == .accountDeleted)
        #expect(StreymaCloudSyncState(error: .rateLimited(retryAfter: 30)) == .rateLimited)
        #expect(StreymaCloudSyncState(error: .rateLimited(retryAfter: nil)) == .rateLimited)
        #expect(StreymaCloudSyncState(error: .quotaExceeded) == .quotaExceeded)
        #expect(StreymaCloudSyncState(error: .transport(URLError(.notConnectedToInternet))) == .offline)
    }

    @Test func `errors that don't change the connection leave the state alone`() {
        let errors: [StreymaCloudError] = [
            .badRequest(message: nil), .badAuth, .signupClosed, .notFound, .accountExists, .pairingAlreadySealed,
            .resyncRequired, .recordTooLarge, .server(status: 500, code: nil), .decoding("x"), .missingCredentials
        ]
        for error in errors {
            #expect(StreymaCloudSyncState(error: error) == nil)
        }
    }

    @Test func `backend kinds map onto the selection, nil reading as Off`() {
        #expect(SyncBackendSelection(SyncBackendKind.icloud) == .icloud)
        #expect(SyncBackendSelection(SyncBackendKind.streymacloud) == .streymacloud)
        #expect(SyncBackendSelection(nil) == .off)
    }

    @Test func `the coordinator reports its backend`() throws {
        let container = try makeTestContainer()
        let iCloud = CloudSyncCoordinator(
            catalogContainer: container,
            cloudContainer: container,
            backend: ICloudBackend(mirrorContainer: container, cloudKitContainerIdentifier: "iCloud.test", cloudKitEnabled: false),
            parentalPIN: .inMemory()
        )
        let off = CloudSyncCoordinator(catalogContainer: container, cloudContainer: container, backend: OffBackend(), parentalPIN: .inMemory())

        #expect(iCloud.status.backend == .icloud)
        #expect(off.status.backend == .off)
    }

    @Test func `iCloud wording is unchanged`() {
        let status = CloudSyncStatus()
        #expect(status.backend == .icloud)
        #expect(CloudSyncStatusText.summary(status) == "Checking…")

        status.account = .available
        #expect(CloudSyncStatusText.summary(status) == "On")
        #expect(CloudSyncStatusText.detail(for: status) == Text("Waiting for first sync…"))

        status.lastReconcile = Date()
        #expect(CloudSyncStatusText.summary(status) == "Synced")

        status.isSyncing = true
        #expect(CloudSyncStatusText.summary(status) == "Syncing…")
        #expect(CloudSyncStatusText.detail(for: status) == Text("Syncing…"))

        status.isSyncing = false
        status.lastError = "boom"
        #expect(CloudSyncStatusText.summary(status) == "Error")

        status.lastError = nil
        status.account = .noAccount
        #expect(CloudSyncStatusText.summary(status) == "No iCloud Account")
    }

    @Test func `iCloud state is ignored while another backend is active`() {
        let status = CloudSyncStatus()
        status.account = .noAccount
        status.isSyncing = true

        status.backend = .off
        #expect(CloudSyncStatusText.summary(status) == "Off")
        #expect(CloudSyncStatusText.detail(for: status) == Text("Sync is off. Changes stay on this device."))

        status.backend = .streymacloud
        status.streymaCloud = .joined
        #expect(CloudSyncStatusText.summary(status) == "On")
    }

    @Test func `each Streyma Cloud state maps to its summary`() {
        let status = CloudSyncStatus()
        status.backend = .streymacloud
        let expected: [(StreymaCloudSyncState, LocalizedStringKey)] = [
            (.notJoined, "Not Set Up"),
            (.joined, "On"),
            (.syncing, "Syncing…"),
            (.uploading(completed: 2, total: 5), "Syncing…"),
            (.revoked, "Removed"),
            (.accountDeleted, "Account Deleted"),
            (.rateLimited, "Busy"),
            (.quotaExceeded, "Storage Full"),
            (.offline, "Offline")
        ]
        for (state, summary) in expected {
            status.streymaCloud = state
            #expect(CloudSyncStatusText.summary(status) == summary)
        }

        status.streymaCloud = .joined
        status.lastReconcile = Date()
        #expect(CloudSyncStatusText.summary(status) == "Synced")
        status.lastError = "boom"
        #expect(CloudSyncStatusText.summary(status) == "Error")
    }

    @Test func `each Streyma Cloud state maps to its detail`() {
        let status = CloudSyncStatus()
        status.backend = .streymacloud
        // Error-backed states show StreymaCloudErrorDescription's already localized
        // sentence verbatim, so they compare against the localized string.
        let expected: [(StreymaCloudSyncState, Text)] = [
            (.notJoined, Text(verbatim: String(localized: "Streyma Cloud isn’t set up on this device."))),
            (.joined, Text("Waiting for first sync…")),
            (.syncing, Text("Syncing…")),
            (.revoked, Text(verbatim: String(localized: "This device was removed from Streyma Cloud. Your data stays on this device."))),
            (.accountDeleted, Text(verbatim: String(localized: "Your Streyma Cloud account was deleted. Your data stays on this device."))),
            (.rateLimited, Text(verbatim: String(localized: "Streyma Cloud is busy. Sync will retry automatically."))),
            (.quotaExceeded, Text(verbatim: String(localized: "Streyma Cloud storage is full. New changes stay on this device."))),
            (.offline, Text(verbatim: String(localized: "Streyma Cloud can’t be reached. Sync resumes automatically.")))
        ]
        for (state, detail) in expected {
            status.streymaCloud = state
            #expect(CloudSyncStatusText.detail(for: status) == detail, "\(state)")
        }
    }

    @Test func `diagnostics name the backend and the Streyma Cloud state only`() {
        let status = CloudSyncStatus()
        #expect(DebugLogExporter.cloudSyncLines(status).first == "Backend: iCloud")

        status.backend = .streymacloud
        status.streymaCloud = .quotaExceeded
        let lines = DebugLogExporter.cloudSyncLines(status, streymaCloudServer: .official)
        #expect(lines.first == "Backend: Streyma Cloud · server: official")
        #expect(lines.contains("State: quota exceeded"))
    }
}
