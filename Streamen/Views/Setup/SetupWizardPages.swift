//
//  SetupWizardPages.swift
//  Streamen
//
//  The setup wizard's Library, Sports and Done pages. Each binds the
//  same `@AppStorage` keys as its Settings counterpart, so the two always
//  agree. The Sync and Playlist pages are in SetupWizardSyncPages.swift, the
//  Player page in SetupWizardPlayerPage.swift.
//

import SwiftData
import SwiftUI

// MARK: - Library

struct SetupLibraryPage: View {
    let wizard: SetupWizardModel

    @AppStorage(StartupTab.storageKey) private var startupTabRaw = StartupTab.defaultValue.rawValue
    @AppStorage(ChannelGuideFilter.onlyWithGuideKey) private var onlyWithGuide = ChannelGuideFilter.onlyWithGuideDefault
    @AppStorage(NamePrefixCleaner.enabledKey) private var hidesCountryPrefixes = NamePrefixCleaner.enabledDefault
    @AppStorage(LibrarySettings.hideEmptyTabsKey) private var hideEmptyTabs = LibrarySettings.hideEmptyTabsDefault
    @AppStorage(LibrarySettings.groupDuplicateTitlesKey) private var groupDuplicateTitles = LibrarySettings.groupDuplicateTitlesDefault
    @AppStorage(SearchSettings.searchAllPlaylistsKey) private var searchAllPlaylists = SearchSettings.searchAllPlaylistsDefault
    @AppStorage(PlaylistSelectionStore.key) private var selectedPlaylistID = ""
    @Query private var playlists: [Playlist]
    @State private var premium = PremiumManager.shared
    @State private var showingContentManagement = false

    private var startupTab: StartupTab {
        StartupTab(rawValue: startupTabRaw) ?? .home
    }

    /// The scope the main UI will open on, which Categories & Channels edits
    /// (MainTabView resolves it the same way; the wizard comes before it).
    private var catalogScope: CatalogScope {
        playlists.scope(for: selectedPlaylistID, isPremium: premium.isPremium)
    }

    private var contentManagement: some View {
        ParentalGateView { ContentManagementView() }
            .environment(\.catalogScope, catalogScope)
    }

    var body: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "rectangle.stack.fill",
            title: "Your Library",
            subtitle: "Choose where Streamen opens and how channels are listed."
        ) {
            #if os(tvOS)
                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Open On")
                    TVOptionCycleRow(title: "Open On", valueLabel: String(localized: startupTab.title)) {
                        startupTabRaw = startupTab.next.rawValue
                    }
                    SetupWizardTVFootnote(SetupLibraryPage.openOnFooter)
                }
                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Live TV")
                    TVOptionToggleRow(title: "Only Channels with Guide", isOn: $onlyWithGuide)
                    SetupWizardTVFootnote("Hides channels the TV guide has no programs for in the next 12 hours.")
                    TVOptionToggleRow(title: "Hide Country Prefixes", isOn: $hidesCountryPrefixes)
                    SetupWizardTVFootnote(SetupLibraryPage.prefixFooter)
                }
                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Tabs")
                    TVOptionToggleRow(title: "Hide Empty Tabs", isOn: $hideEmptyTabs)
                }
                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Content")
                    Button {
                        showingContentManagement = true
                    } label: {
                        HStack(spacing: 16) {
                            Text("Categories & Channels")
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.forward")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(TVSettingsRowButtonStyle())
                    .disabled(catalogScope.playlistIDs.isEmpty)
                    SetupWizardTVFootnote(SetupLibraryPage.contentFooter)
                    TVOptionToggleRow(title: "Group Duplicate Titles", isOn: $groupDuplicateTitles, showsBetaBadge: true)
                    SetupWizardTVFootnote(SetupLibraryPage.groupDuplicatesFooter)
                }
                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Search")
                    TVOptionToggleRow(title: "Search All Playlists", isOn: $searchAllPlaylists)
                    SetupWizardTVFootnote(SetupLibraryPage.searchFooter)
                }
            #else
                Section {
                    Picker("Open On", selection: $startupTabRaw) {
                        ForEach(StartupTab.allCases) { tab in
                            Text(tab.title).tag(tab.rawValue)
                        }
                    }
                } footer: {
                    Text(SetupLibraryPage.openOnFooter)
                }
                Section {
                    Toggle("Only Channels with Guide", isOn: $onlyWithGuide)
                } header: {
                    Text("Live TV")
                } footer: {
                    Text("Hides channels the TV guide has no programs for in the next 12 hours.")
                }
                Section {
                    Toggle("Hide Country Prefixes", isOn: $hidesCountryPrefixes)
                } footer: {
                    Text(SetupLibraryPage.prefixFooter)
                }
                Section {
                    Toggle("Hide Empty Tabs", isOn: $hideEmptyTabs)
                } header: {
                    Text("Tabs")
                }
                Section {
                    Button {
                        showingContentManagement = true
                    } label: {
                        HStack {
                            Text("Categories & Channels")
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(catalogScope.playlistIDs.isEmpty)
                } header: {
                    Text("Content")
                } footer: {
                    Text(SetupLibraryPage.contentFooter)
                }
                Section {
                    Toggle(isOn: $groupDuplicateTitles) {
                        HStack(spacing: 6) {
                            Text("Group Duplicate Titles")
                            BetaBadge()
                        }
                    }
                } footer: {
                    Text(SetupLibraryPage.groupDuplicatesFooter)
                }
                Section {
                    Toggle("Search All Playlists", isOn: $searchAllPlaylists)
                } header: {
                    Text("Search")
                } footer: {
                    Text(SetupLibraryPage.searchFooter)
                }
            #endif
        }
        #if os(tvOS)
        .fullScreenCover(isPresented: $showingContentManagement) {
            contentManagement
                .tvSettingsBackground()
        }
        #else
        .sheet(isPresented: $showingContentManagement) {
                    NavigationStack {
                        contentManagement
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { showingContentManagement = false }
                                }
                            }
                    }
                    #if os(macOS)
                    .frame(minWidth: 640, minHeight: 600)
                    #endif
                }
        #endif
    }

    // Settings › Library's own text for the same settings.
    static let contentFooter: LocalizedStringKey = "Hide and reorder categories and channels for the active playlist."
    static let groupDuplicatesFooter: LocalizedStringKey = """
    Show a movie or series once when it's in several qualities, languages or playlists, \
    and pick the version when you play it.
    """
    static let searchFooter: LocalizedStringKey = """
    When off, search only finds content in the active playlist. \
    Turn this on to search across all your playlists.
    """

    static let openOnFooter: LocalizedStringKey = "The tab Streamen shows when it starts. A tab that’s hidden or empty opens Home instead."
    static let prefixFooter: LocalizedStringKey = "Shows \"BBC One\" for a channel your provider calls \"UK | BBC One\" or \"[UK] BBC One\", and the same for category names."
}

// MARK: - Sports

struct SetupSportsPage: View {
    let wizard: SetupWizardModel

    @AppStorage(SportsSyncService.hideScoresKey) private var hideScores = false
    @State private var follows = SportsFollowService.shared
    @State private var showsManageTeams = false

    var body: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "sportscourt.fill",
            title: "Sports",
            subtitle: "Follow your teams to see their games first, with a channel to watch them on."
        ) {
            #if os(tvOS)
                // The Settings pane itself: Manage Teams, Hide Scores, Refresh Now.
                TVSportsSettingsPane()
            #else
                Section {
                    Button {
                        showsManageTeams = true
                    } label: {
                        LabeledContent {
                            Text(followingText)
                        } label: {
                            Label("Manage Teams", systemImage: "person.2.badge.plus")
                        }
                    }
                } header: {
                    Text("Following")
                }
                Section {
                    Toggle("Hide Scores", isOn: $hideScores)
                } footer: {
                    Text(SetupSportsPage.scoresFooter)
                }
                SportsDataRefreshSection()
            #endif
        }
        #if !os(tvOS)
        .sheet(isPresented: $showsManageTeams) {
            ManageTeamsSheet()
        }
        #endif
    }

    private var followingText: String {
        String(localized: "\(follows.follows.count) followed")
    }

    static let scoresFooter: LocalizedStringKey = "Fixture cards and game details leave out scores and results, along with the match timeline and stats."
}

// MARK: - Done

struct SetupDonePage: View {
    let wizard: SetupWizardModel
    let playlistCount: Int

    @Environment(CloudSyncCoordinator.self) private var cloudSync: CloudSyncCoordinator?
    @AppStorage(StartupTab.storageKey) private var startupTabRaw = StartupTab.defaultValue.rawValue
    @AppStorage(ChannelGuideFilter.onlyWithGuideKey) private var onlyWithGuide = ChannelGuideFilter.onlyWithGuideDefault
    @AppStorage(NamePrefixCleaner.enabledKey) private var hidesCountryPrefixes = NamePrefixCleaner.enabledDefault
    @AppStorage(PlayerSettings.Playback.skipIntervalKey) private var skipIntervalRaw = PlayerSkipInterval.platformDefault
    @AppStorage(SportsSyncService.hideScoresKey) private var hideScores = false
    @AppStorage(AppAppearance.storageKey) private var appearanceRaw = AppAppearance.defaultValue.rawValue
    @State private var follows = SportsFollowService.shared

    private var rows: [(label: LocalizedStringKey, value: String)] {
        let onOff = { (isOn: Bool) in isOn ? String(localized: "On") : String(localized: "Off") }
        var rows: [(LocalizedStringKey, String)] = []
        #if !os(tvOS)
            rows.append(("Appearance", SetupDonePage.appearanceName(AppAppearance.resolve(appearanceRaw))))
        #endif
        if let cloudSync {
            rows.append(("Sync", String(localized: SetupDonePage.backendName(cloudSync.status.backend))))
        }
        rows.append(("Playlists", playlistCount == 0 ? String(localized: "None yet") : playlistCount.formatted()))
        rows.append(("Open On", String(localized: (StartupTab(rawValue: startupTabRaw) ?? .home).title)))
        rows.append(("Only Channels with Guide", onOff(onlyWithGuide)))
        rows.append(("Hide Country Prefixes", onOff(hidesCountryPrefixes)))
        rows.append(("Skip Interval", PlayerSkipInterval(seconds: skipIntervalRaw).displayName))
        rows.append(("Teams Followed", follows.follows.count.formatted()))
        rows.append(("Hide Scores", onOff(hideScores)))
        return rows
    }

    /// `AppAppearance.title` is a key for `Text`; the summary needs a string.
    private static func appearanceName(_ appearance: AppAppearance) -> String {
        switch appearance {
        case .system: String(localized: "System")
        case .dark: String(localized: "Dark")
        case .light: String(localized: "Light")
        }
    }

    private static func backendName(_ backend: SyncBackendSelection) -> LocalizedStringResource {
        switch backend {
        case .icloud: "iCloud"
        case .streamencloud: "Streamen Cloud"
        case .off: "Off"
        }
    }

    private var subtitle: LocalizedStringKey {
        playlistCount == 0
            ? "Add a playlist next to start watching. You can change everything here later in Settings."
            : "You can change everything here later in Settings."
    }

    var body: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "checkmark.seal.fill",
            title: "You’re All Set",
            subtitle: subtitle,
            nextTitle: "Start Watching",
            onNext: wizard.finish
        ) {
            #if os(tvOS)
                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Summary")
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        TVSettingsValueRow(row.label, value: row.value)
                    }
                }
            #else
                Section {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        LabeledContent(row.label) {
                            Text(verbatim: row.value)
                        }
                    }
                } header: {
                    Text("Summary")
                }
            #endif
        }
    }
}
