//
//  SetupWizardModel.swift
//  Streamen
//
//  Drives the first-run setup wizard: the page on screen, Back / Next, and
//  Skip Setup. The pages bind the same `@AppStorage` keys Settings does, so
//  the wizard holds no settings of its own: Next on an untouched page leaves
//  the default in place, and Skip Setup leaves every page not yet visited on
//  its default (or, on Run Setup Again, on whatever is set).
//

import SwiftUI

/// One page of the wizard, in order.
enum SetupWizardPage: String, CaseIterable, Identifiable {
    case appearance, pro, sync, playlist, guide, library, home, liveTV, sports, player, connectedServices, done

    /// The pages this platform shows, in order. tvOS has no Appearance
    /// settings, and a sideloaded build has Streamen Pro unlocked already.
    static var allCases: [SetupWizardPage] {
        var pages: [SetupWizardPage] = [
            .appearance, .pro, .sync, .playlist, .guide, .library, .home, .liveTV, .sports, .player, .connectedServices, .done
        ]
        #if os(tvOS)
            pages.removeAll { $0 == .appearance }
        #endif
        #if SIDE_LOAD
            pages.removeAll { $0 == .pro }
        #endif
        return pages
    }

    /// Where the wizard starts, and where Run Setup Again starts over.
    static var first: SetupWizardPage {
        allCases[0]
    }

    var id: String {
        rawValue
    }

    /// 1-based, for "Step 2 of 6".
    var number: Int {
        (Self.allCases.firstIndex(of: self) ?? 0) + 1
    }

    var previous: SetupWizardPage? {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self), index > 0 else { return nil }
        return all[index - 1]
    }

    var next: SetupWizardPage? {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self), index + 1 < all.count else { return nil }
        return all[index + 1]
    }
}

@MainActor
@Observable
final class SetupWizardModel {
    var page: SetupWizardPage {
        didSet { defaults.set(page.rawValue, forKey: SetupWizardSettings.pageKey) }
    }

    /// The first-run sync choice behind the Sync page.
    let sync = SyncSetupModel(selection: StreamenCloudSettings.defaultBackend)
    private(set) var isSkipping = false
    /// The sync choice was on screen this session, so the Sync page may move on
    /// by itself once that backend's first sync is in. Never on Run Setup Again
    /// or a relaunch, where the page shows how this device syncs instead.
    @ObservationIgnored var showedBackendChoice = false

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: SetupWizardSettings.pageKey).flatMap(SetupWizardPage.init(rawValue:))
        page = saved.flatMap { SetupWizardPage.allCases.contains($0) ? $0 : nil } ?? .first
    }

    var canGoBack: Bool {
        page.previous != nil && !sync.isWorking && !isSkipping
    }

    func goBack() {
        guard canGoBack, let previous = page.previous else { return }
        page = previous
    }

    func goForward() {
        guard let next = page.next else {
            finish()
            return
        }
        page = next
    }

    /// The Done page's button: the wizard won't show again.
    func finish() {
        defaults.removeObject(forKey: SetupWizardSettings.pageKey)
        defaults.set(true, forKey: SetupWizardSettings.completedKey)
    }

    /// Skip Setup: a fresh install still waiting for its sync choice gets the
    /// default backend, then the wizard ends. Everything else is already on
    /// its default, or on what the viewer just set.
    func skipSetup(using coordinator: CloudSyncCoordinator?) {
        guard !isSkipping, !sync.isWorking else { return }
        guard let coordinator, coordinator.status.isAwaitingBackendChoice else {
            finish()
            return
        }
        isSkipping = true
        Task {
            // A failed switch leaves the choice up: ContentView then shows the
            // plain sync choice instead of the wizard.
            try? await coordinator.chooseInitialBackend(StreamenCloudSettings.defaultBackend)
            isSkipping = false
            finish()
        }
    }
}
