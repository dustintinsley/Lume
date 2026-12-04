//
//  SetupWizardPlayerPage.swift
//  Streamen
//
//  The setup wizard's Player page: playback (skip interval, autoplay, Skip
//  Intro, choosing a source), the live-TV quality switch, the stream
//  information caption, audio and subtitles, the preferred engine and the
//  external-player hand-off. Every row binds the same `@AppStorage` key as
//  Settings ▸ Player, and Autoplay and Skip Intro stay Streamen Pro settings
//  as they are there.
//

import SwiftUI

struct SetupPlayerPage: View {
    let wizard: SetupWizardModel

    @AppStorage(PlayerSettings.Playback.skipIntervalKey) private var skipIntervalRaw = PlayerSkipInterval.platformDefault
    @AppStorage(PlayerSettings.Playback.chooseSourceBeforePlayingKey)
    private var chooseSourceBeforePlaying = PlayerSettings.Playback.chooseSourceBeforePlayingDefault
    @AppStorage(PlayerSettings.Playback.autoPlayNextKey)
    private var autoPlayNext = PlayerSettings.Playback.autoPlayNextDefault
    @AppStorage(PlayerSettings.Playback.showSkipIntroButtonKey)
    private var showSkipIntroButton = PlayerSettings.Playback.showSkipIntroButtonDefault
    @AppStorage(PlayerSettings.Playback.liveQualitySwitchKey)
    private var liveQualitySwitch = PlayerSettings.Playback.liveQualitySwitchDefault
    @AppStorage(PlayerSettings.StreamInfo.enabledKey)
    private var streamInfoEnabled = PlayerSettings.StreamInfo.enabledDefault
    @AppStorage(PlayerSettings.StreamInfo.detailLevelKey)
    private var streamInfoDetailLevelRaw = PlayerSettings.StreamInfo.detailLevelDefault.rawValue
    @AppStorage(PlayerSettings.engineKey) private var engineRaw = PlayerEngineKind.defaultValue.rawValue
    @AppStorage(PlayerSettings.enginePriorityKey) private var enginePriorityRaw = ""
    @AppStorage(PlayerSettings.externalPlayerKey) private var externalPlayerRaw: String = ""
    @AppStorage(PlayerSettings.externalPlayerScopeKey)
    private var externalPlayerScopeRaw: String = ExternalPlayerScope.default.rawValue
    @State private var premium = PremiumManager.shared
    @State private var showPaywall = false
    #if !os(tvOS)
        @AppStorage(PlayerSettings.Playback.rotateToLandscapeKey)
        private var rotateToLandscape = PlayerSettings.Playback.rotateToLandscapeDefault
        @State private var sheet: Sheet?

        private enum Sheet: String, Identifiable {
            case audioLanguages, subtitleStyle, engines
            var id: String {
                rawValue
            }
        }
    #endif

    private var skipInterval: PlayerSkipInterval {
        PlayerSkipInterval(seconds: skipIntervalRaw)
    }

    /// Resolved through the player's own fallback, so a stale value reads as
    /// the platform default.
    private var streamInfoDetailLevel: StreamInfoDetailLevel {
        StreamInfoDetailLevel(rawValue: streamInfoDetailLevelRaw) ?? PlayerSettings.StreamInfo.detailLevelDefault
    }

    private var engines: [PlayerEngineKind] {
        PlayerEnginePriority.resolve(priorityRaw: enginePriorityRaw, legacyEngineRaw: engineRaw)
    }

    private var preferredEngine: PlayerEngineKind {
        engines.first ?? .defaultValue
    }

    private var externalPlayer: ExternalPlayer? {
        ExternalPlayer(rawValue: externalPlayerRaw)
    }

    private var externalPlayerScope: ExternalPlayerScope {
        ExternalPlayerScope(rawValue: externalPlayerScopeRaw) ?? .default
    }

    private var showsRotateToLandscape: Bool {
        #if os(iOS)
            UIDevice.current.userInterfaceIdiom == .phone
        #else
            false
        #endif
    }

    var body: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "play.rectangle.fill",
            title: "Player",
            subtitle: "How videos play. The rest is in Settings ▸ Player."
        ) {
            #if os(tvOS)
                tvContent
            #else
                formContent
            #endif
        }
        .paywall(isPresented: $showPaywall, highlight: .playbackControls)
        #if !os(tvOS)
            .sheet(item: $sheet) { sheet in
                NavigationStack {
                    Group {
                        switch sheet {
                        case .audioLanguages: PreferredLanguageListView(kind: .audio)
                        case .subtitleStyle: SubtitleStyleSettingsView()
                        case .engines: PlayerEnginesView()
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { self.sheet = nil }
                        }
                    }
                }
                #if os(macOS)
                .frame(minWidth: 520, minHeight: 560)
                #endif
            }
        #endif
    }

    // MARK: Settings

    /// A Streamen Pro setting reads off for free users, and changing it opens
    /// the paywall instead, as in Settings ▸ Player.
    private func premiumBinding(_ value: Binding<Bool>) -> Binding<Bool> {
        Binding(
            get: { premium.isPremium && value.wrappedValue },
            set: { newValue in
                if premium.isPremium {
                    value.wrappedValue = newValue
                } else {
                    showPaywall = true
                }
            }
        )
    }

    /// Makes `engine` the first one tried, keeping the others in their order
    /// behind it, and the legacy single-engine key in step, as the Engines
    /// page does.
    private func prefer(_ engine: PlayerEngineKind) {
        let order = PlayerEnginePriority.normalized([engine] + engines.filter { $0 != engine })
        enginePriorityRaw = PlayerEnginePriority.encode(order)
        engineRaw = engine.rawValue
    }

    // MARK: iOS, iPadOS, macOS, visionOS

    #if !os(tvOS)
        @ViewBuilder
        private var formContent: some View {
            Section {
                if showsRotateToLandscape {
                    Toggle("Rotate to Landscape", isOn: $rotateToLandscape)
                }
                Picker("Skip Interval", selection: Binding(
                    get: { skipInterval.seconds },
                    set: { skipIntervalRaw = $0 }
                )) {
                    ForEach(PlayerSkipInterval.options, id: \.self) { seconds in
                        Text(verbatim: PlayerSkipInterval(seconds: seconds).displayName).tag(seconds)
                    }
                }
                .pickerStyle(.menu)
                premiumToggle("Autoplay Next Episode", isOn: $autoPlayNext)
                premiumToggle("Show Skip Intro Button", isOn: $showSkipIntroButton)
                Toggle("Choose Source Before Playing", isOn: $chooseSourceBeforePlaying)
            } header: {
                Text("Playback")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(SetupPlayerPage.autoplayFooter)
                    Text(SetupPlayerPage.skipIntroFooter)
                    Text(SetupPlayerPage.sourceFooter)
                }
            }

            Section {
                Toggle("Show Quality Switch", isOn: $liveQualitySwitch)
            } header: {
                Text("Live TV")
            } footer: {
                Text(SetupPlayerPage.qualitySwitchFooter)
            }

            Section {
                Toggle("Show Stream Information", isOn: $streamInfoEnabled)
                if streamInfoEnabled {
                    Picker("Detail Level", selection: $streamInfoDetailLevelRaw) {
                        ForEach(StreamInfoDetailLevel.allCases) { level in
                            Text(level.title).tag(level.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                }
            } header: {
                Text("Stream Information")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(SetupPlayerPage.streamInfoFooter)
                    if streamInfoEnabled {
                        Text(streamInfoDetailLevel.footer)
                    }
                }
            }

            Section {
                Button {
                    sheet = .audioLanguages
                } label: {
                    Label("Audio Languages", systemImage: "waveform")
                }
                Button {
                    sheet = .subtitleStyle
                } label: {
                    Label("Subtitle Style", systemImage: "captions.bubble")
                }
            } header: {
                Text("Languages")
            }

            Section {
                Picker("Preferred Engine", selection: Binding(
                    get: { preferredEngine },
                    set: { prefer($0) }
                )) {
                    ForEach(engines.sorted { $0.displayName < $1.displayName }) { engine in
                        Text(verbatim: engine.displayName).tag(engine)
                    }
                }
                .pickerStyle(.menu)
                Button {
                    sheet = .engines
                } label: {
                    Label("Engine Order and Options", systemImage: "list.number")
                }
            } header: {
                Text("Player Engine")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(preferredEngine.subtitle)
                    Text(SetupPlayerPage.engineFooter)
                }
            }

            Section {
                Picker("External Player", selection: $externalPlayerRaw) {
                    Text("Off").tag("")
                    ForEach(ExternalPlayer.allCases) { player in
                        Text(verbatim: player.displayName).tag(player.rawValue)
                    }
                }
                .pickerStyle(.menu)
                if externalPlayer != nil {
                    Picker("Use For", selection: $externalPlayerScopeRaw) {
                        ForEach(ExternalPlayerScope.allCases) { scope in
                            Text(scope.displayName).tag(scope.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                }
            } header: {
                Text("External Player")
            } footer: {
                Text(SetupPlayerPage.externalPlayerFooter)
            }
        }

        private func premiumToggle(_ title: LocalizedStringKey, isOn value: Binding<Bool>) -> some View {
            Toggle(isOn: premiumBinding(value)) {
                HStack(spacing: 6) {
                    Text(title)
                    if !premium.isPremium {
                        PremiumBadge()
                    }
                }
            }
        }
    #endif

    // MARK: tvOS

    #if os(tvOS)
        @ViewBuilder
        private var tvContent: some View {
            VStack(alignment: .leading, spacing: 8) {
                TVSettingsSectionLabel("Playback")
                TVOptionCycleRow(title: "Skip Interval", valueLabel: skipInterval.displayName) {
                    skipIntervalRaw = Self.next(after: skipInterval.seconds, in: PlayerSkipInterval.options)
                }
                SetupWizardTVFootnote("How far skip back and skip forward jump.")
                TVOptionToggleRow(
                    title: "Autoplay Next Episode",
                    isOn: premiumBinding($autoPlayNext),
                    showsPremiumBadge: !premium.isPremium
                )
                SetupWizardTVFootnote(SetupPlayerPage.autoplayFooter)
                TVOptionToggleRow(
                    title: "Show Skip Intro Button",
                    isOn: premiumBinding($showSkipIntroButton),
                    showsPremiumBadge: !premium.isPremium
                )
                SetupWizardTVFootnote(SetupPlayerPage.skipIntroFooter)
                TVOptionToggleRow(title: "Choose Source Before Playing", isOn: $chooseSourceBeforePlaying)
                SetupWizardTVFootnote(SetupPlayerPage.sourceFooter)
            }

            VStack(alignment: .leading, spacing: 8) {
                TVSettingsSectionLabel("Live TV")
                TVOptionToggleRow(title: "Show Quality Switch", isOn: $liveQualitySwitch)
                SetupWizardTVFootnote(SetupPlayerPage.qualitySwitchFooter)
            }

            // tvOS always shows the caption with the player's controls, so
            // only how much it spells out is a choice, as in Settings.
            VStack(alignment: .leading, spacing: 8) {
                TVSettingsSectionLabel("Stream Information")
                TVOptionCycleRow(title: "Detail Level", valueLabel: String(localized: streamInfoDetailLevel.title)) {
                    streamInfoDetailLevelRaw = Self.next(after: streamInfoDetailLevel, in: StreamInfoDetailLevel.allCases).rawValue
                }
                SetupWizardTVFootnote(SetupPlayerPage.streamInfoFooter)
                tvNote(streamInfoDetailLevel.footer)
            }

            VStack(alignment: .leading, spacing: 8) {
                TVSettingsSectionLabel("Player Engine")
                TVOptionCycleRow(title: "Preferred Engine", valueLabel: preferredEngine.displayName) {
                    prefer(Self.next(after: preferredEngine, in: PlayerEngineKind.available))
                }
                tvNote(preferredEngine.subtitle)
                SetupWizardTVFootnote(SetupPlayerPage.engineFooter)
            }

            VStack(alignment: .leading, spacing: 8) {
                TVSettingsSectionLabel("External Player")
                TVOptionCycleRow(
                    title: "External Player",
                    valueLabel: externalPlayer?.displayName ?? String(localized: "Off")
                ) {
                    let cycle = [""] + ExternalPlayer.allCases.map(\.rawValue)
                    externalPlayerRaw = Self.next(after: externalPlayerRaw, in: cycle)
                }
                if externalPlayer != nil {
                    TVOptionCycleRow(title: "Use For", valueLabel: externalPlayerScope.displayName) {
                        externalPlayerScopeRaw = Self.next(after: externalPlayerScope, in: ExternalPlayerScope.allCases).rawValue
                    }
                }
                SetupWizardTVFootnote(SetupPlayerPage.externalPlayerFooter)
            }

            SetupWizardTVFootnote("Audio languages, subtitle style and the full engine order are in Settings ▸ Player.")
        }

        private func tvNote(_ text: LocalizedStringResource) -> some View {
            Text(text)
                .font(.system(size: TVSettingsMetrics.secondaryFontSize))
                .foregroundStyle(.secondary)
                .padding(.horizontal, TVSettingsMetrics.rowHPadding)
                .padding(.top, 6)
        }

        /// The option after `value` in `options`, wrapping to the first.
        private static func next<Value: Equatable>(after value: Value, in options: [Value]) -> Value {
            guard let first = options.first else { return value }
            guard let index = options.firstIndex(of: value) else { return first }
            return options[(index + 1) % options.count]
        }
    #endif

    // MARK: Text

    static let autoplayFooter: LocalizedStringKey = "Automatically start the next episode when one finishes."
    static let skipIntroFooter: LocalizedStringKey = """
    Shows a Skip Intro button while an episode's opening titles or recap play, when Streamen knows where they \
    are. It jumps to just past them.
    """
    static let sourceFooter: LocalizedStringKey = """
    When a title has several sources, pick one before it plays. Off plays the source you picked last, or the best one.
    """
    static let qualitySwitchFooter: LocalizedStringKey = """
    While watching a live channel, switch to the same channel in another quality, such as HD, FHD or 4K, when your \
    playlist lists it more than once.
    """
    static let streamInfoFooter: LocalizedStringKey = """
    A caption in the player that says what's playing and how.
    """
    static let engineFooter: LocalizedStringKey = """
    The engine is the part of Streamen that decodes and plays video. Streamen plays each stream with your preferred \
    engine and falls back to the next if it can't be played.
    """
    static let externalPlayerFooter: LocalizedStringKey = """
    Streams open in the selected external app instead of Streamen's player, when it is installed. Some apps — Infuse \
    among them — play movies and series but no live channels, so you can limit the hand-off to one or the other.
    """
}
