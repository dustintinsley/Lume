//
//  StreymaCloudBackendTestSupport.swift
//  StreymaTests
//
//  Shared setup for the `StreymaCloudBackend` suites: a backend over an in-memory
//  Streyma Cloud store (`cloudKitDatabase: .none`), a throwaway defaults suite, its
//  own keychain service, and `StubStreymaCloudAccountServer` instead of the network.
//

import Foundation
@testable import Streyma
import StreymaCloudKit
import SwiftData

/// Records what a backend reports to the coordinator.
@MainActor
final class StubSyncBackendHost: SyncBackendHost {
    let status = CloudSyncStatus()
    private(set) var reconciles: [ReconcileReason] = []
    private(set) var settledCount = 0

    func reconcile(reason: ReconcileReason, debounced _: Bool) {
        reconciles.append(reason)
    }

    func backendDidSettleInitialSync() {
        settledCount += 1
    }
}

/// One simulated Apple ID's worth of Streyma Cloud devices. Every device of a
/// fixture shares the keychain service, as iCloud Keychain would.
@MainActor
struct StreymaCloudBackendFixture {
    let server = StubStreymaCloudAccountServer()
    let keyStore: StreymaCloudKeyStore

    init(keychainService: String) {
        keyStore = StreymaCloudKeyStore(service: keychainService)
        keyStore.clear()
    }

    nonisolated static func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "streamencloud.backend.tests.\(UUID().uuidString)")!
    }

    func makeBackend(
        defaults: UserDefaults = makeDefaults(),
        serverURL: URL = StreymaCloudAPI.stagingURL,
        isInert: Bool = false
    ) throws -> StreymaCloudBackend {
        try StreymaCloudBackend(
            container: StreymaApp.makeStreymaCloudContainer(isStoredInMemoryOnly: true),
            serverURL: serverURL,
            defaults: defaults,
            keyStore: keyStore,
            isInert: isInert,
            pairingPollInterval: .milliseconds(10),
            eventBackoff: StreymaCloudEventListener.Backoff(initial: .milliseconds(5), maximum: .milliseconds(20)),
            makeClient: server.factory
        )
    }

    /// A backend that created an account.
    func makeJoinedBackend(defaults: UserDefaults = makeDefaults()) async throws -> (StreymaCloudBackend, recoveryKey: String) {
        let backend = try makeBackend(defaults: defaults)
        let recoveryKey = try await backend.createAccount()
        return (backend, recoveryKey)
    }
}
