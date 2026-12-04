//
//  StartupTab.swift
//  Streamen
//
//  The tab the app opens on (Settings › Library › Tabs › Open On), for
//  viewers who go straight to Live TV or Sports rather than Home.
//

import Foundation

nonisolated enum StartupTab: String, CaseIterable, Identifiable {
    case home, liveTV, movies, series, sports

    static let storageKey = "library.startupTab"
    static let defaultValue: StartupTab = .home

    var id: String { rawValue }

    var appTab: AppTab {
        switch self {
        case .home: .home
        case .liveTV: .liveTV
        case .movies: .movies
        case .series: .series
        case .sports: .sports
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .home: "Home"
        case .liveTV: "Live TV"
        case .movies: "Movies"
        case .series: "Series"
        case .sports: "Sports"
        }
    }

    /// The saved choice. A tab that isn't on screen at launch (hidden, or empty
    /// for the selected playlist) falls back to Home in `MainTabView`.
    static func current(in defaults: UserDefaults = .standard) -> StartupTab {
        defaults.string(forKey: storageKey).flatMap(StartupTab.init(rawValue:)) ?? defaultValue
    }

    /// The tab to open on: the Open On choice once the viewer has made one,
    /// otherwise the first tab in their order (Settings › Library › Tabs).
    /// A tab that isn't shown falls back in `MainTabView`.
    @MainActor
    static func launchTab(defaults: UserDefaults = .standard) -> AppTab {
        if defaults.string(forKey: storageKey) != nil {
            return current(in: defaults).appTab
        }
        return TabLayoutSettings.storedLandingTab(defaults: defaults)
    }

    /// The next choice, for tvOS's cycling settings row.
    var next: StartupTab {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}
