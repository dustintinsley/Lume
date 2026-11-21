//
//  SetupWizardSettings.swift
//  Streamen
//
//  Whether the first-run setup wizard (`SetupWizardView`) still has to run,
//  and the page it is on. Decided once per install at launch, before the sync
//  coordinator exists: an install that already has a stored sync backend or a
//  playlist predates the wizard and never sees it. Settings › About › Run Setup
//  Again turns it back on.
//

import Foundation

nonisolated enum SetupWizardSettings {
    /// `true` once the wizard finished or was skipped; `false` while it runs.
    /// Absent on an install that hasn't been through the launch check yet.
    static let completedKey = "setup.completed"
    /// The page to resume on (`SetupWizardPage.rawValue`) after a relaunch.
    static let pageKey = "setup.page"

    /// Settles `completedKey` for this launch. Automated runs skip the wizard
    /// unless a UI test asks for it with `-setup-wizard`, which also restarts
    /// it from the first page.
    static func resolveAtLaunch(
        hasStoredBackend: Bool,
        playlistCount: Int,
        isAutomatedRun: Bool,
        arguments: [String] = CommandLine.arguments,
        defaults: UserDefaults = .standard
    ) {
        if arguments.contains("-setup-wizard") {
            defaults.set(false, forKey: completedKey)
            defaults.removeObject(forKey: pageKey)
            return
        }
        if isAutomatedRun {
            defaults.set(true, forKey: completedKey)
            return
        }
        guard defaults.object(forKey: completedKey) == nil else { return }
        // A stored backend or a playlist means this install was set up before
        // the wizard existed.
        defaults.set(hasStoredBackend || playlistCount > 0, forKey: completedKey)
    }

    static func isCompleted(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: completedKey) as? Bool ?? true
    }

    /// Settings › About › Run Setup Again.
    static func runAgain(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: pageKey)
        defaults.set(false, forKey: completedKey)
    }
}
