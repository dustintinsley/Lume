//
//  SetupWizardSettingsPages.swift
//  Streamen
//
//  The setup wizard's Streamen Pro, Home, Live TV and Connected Services
//  pages. Each shows the same sections as its Settings page (shared views,
//  not copies), so the settings, their descriptions and their Streamen Pro
//  locks always match: a free user turning on a Pro setting gets the paywall
//  here just as in Settings.
//

import SwiftUI

// MARK: - Streamen Pro

struct SetupProPage: View {
    let wizard: SetupWizardModel

    #if os(tvOS)
        @State private var showPaywall = false
        @State private var paywallHighlight: PremiumFeature?
    #endif

    var body: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "crown.fill",
            title: "Streamen Pro",
            subtitle: "See what Streamen Pro adds. You can upgrade now, or any time later in Settings ▸ Streamen Pro."
        ) {
            #if os(tvOS)
                TVPremiumPane { feature in
                    paywallHighlight = feature
                    showPaywall = true
                }
            #else
                PremiumPlanSections()
            #endif
        }
        #if os(tvOS)
        .paywall(isPresented: $showPaywall, highlight: paywallHighlight)
        #endif
    }
}

// MARK: - Home

struct SetupHomePage: View {
    let wizard: SetupWizardModel

    #if os(tvOS)
        @State private var showPaywall = false
        @State private var paywallHighlight: PremiumFeature?
    #endif

    var body: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "house.fill",
            title: "Home",
            subtitle: "Choose which rows Home shows, and in what order."
        ) {
            #if os(tvOS)
                TVHomeLayoutPane { feature in
                    paywallHighlight = feature
                    showPaywall = true
                }
            #else
                HomeLayoutSettingsSections()
            #endif
        }
        #if os(tvOS)
        .paywall(isPresented: $showPaywall, highlight: paywallHighlight)
        #elseif os(iOS)
        // As in Settings: the rows are always draggable.
        .environment(\.editMode, .constant(.active))
        #endif
    }
}

// MARK: - Live TV

struct SetupLiveTVPage: View {
    let wizard: SetupWizardModel

    #if os(tvOS)
        @State private var showPaywall = false
        @State private var paywallHighlight: PremiumFeature?
        @State private var showingRecordingServer = false
        @State private var recordingServerRoute: TVRecordingServerRoute?
        @FocusState private var drillInFocus: TVSettingsDrillIn?
    #endif

    var body: some View {
        page
        #if os(tvOS)
        .paywall(isPresented: $showPaywall, highlight: paywallHighlight)
        .fullScreenCover(isPresented: $showingRecordingServer) {
            ScrollView {
                TVRecordingServerSettingsView(route: $recordingServerRoute)
                    .frame(maxWidth: TVSettingsMetrics.contentMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
            }
            .tvSettingsBackground()
        }
        #else
        .setupWizardNavigationStack()
        #endif
    }

    private var page: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "tv.fill",
            title: "Live TV",
            subtitle: "How the Live TV tab and its guide look, and your recording server."
        ) {
            #if os(tvOS)
                TVLiveTVSettingsPane(
                    showingRecordingServer: $showingRecordingServer,
                    drillInFocus: $drillInFocus
                ) { feature in
                    paywallHighlight = feature
                    showPaywall = true
                }
            #else
                LiveTVSettingsSections()
            #endif
        }
    }
}

// MARK: - Connected Services

struct SetupConnectedServicesPage: View {
    let wizard: SetupWizardModel

    private var hasServices: Bool {
        TraktService.shared.isConfigured || SimklService.shared.isConfigured || MDBListService.shared.isConfigured
    }

    var body: some View {
        page
        #if !os(tvOS)
        .setupWizardNavigationStack()
        #endif
    }

    private var page: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "link",
            title: "Connected Services",
            subtitle: "Connect Trakt, Simkl or MDBList to sync what you watch and show your watchlist on Home."
        ) {
            #if os(tvOS)
                if hasServices {
                    TVConnectedServicesView()
                } else {
                    SetupWizardTVFootnote(SetupConnectedServicesPage.noServicesNote)
                }
            #else
                if hasServices {
                    ConnectedServicesSection()
                } else {
                    Section {
                        Text(SetupConnectedServicesPage.noServicesNote)
                            .foregroundStyle(.secondary)
                    }
                }
            #endif
        }
    }

    static let noServicesNote: LocalizedStringKey = "This version of Streamen has no connected services."
}

// MARK: - Navigation

#if !os(tvOS)
    extension View {
        /// For a page whose rows push a settings page (Recording Server, a
        /// connected service): a navigation stack around it, with no bar of
        /// its own on iPhone and iPad until a page is pushed.
        func setupWizardNavigationStack() -> some View {
            NavigationStack {
                self
                #if os(iOS)
                .toolbar(.hidden, for: .navigationBar)
                #endif
            }
        }
    }
#endif
