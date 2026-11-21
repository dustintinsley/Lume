//
//  SettingsPages.swift
//  Streamen
//
//  The smaller iOS / macOS / visionOS pages behind root Settings rows:
//  Appearance, Downloads and Connected Services (Trakt, Simkl). tvOS has no Appearance or
//  Downloads, and shows Connected Services in its own pane.
//

#if !os(tvOS)

    import SwiftUI

    /// The app-wide appearance override (System / Dark / Light) and the app
    /// icon choice, both applied at the scene root in `StreamenApp`.
    struct AppearanceSettingsView: View {
        @AppStorage(AppAppearance.storageKey)
        private var appearanceRaw = AppAppearance.defaultValue.rawValue

        var body: some View {
            SettingsList {
                Section {
                    Picker("Appearance", selection: $appearanceRaw) {
                        ForEach(AppAppearance.allCases) { appearance in
                            Text(appearance.title).tag(appearance.rawValue)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } footer: {
                    Text("Follow the device appearance, or keep Streamen always in Dark or Light Mode.")
                }

                #if os(iOS) || os(macOS)
                    AppIconPickerSection()
                #endif

                #if os(iOS)
                    IPhoneDuoSettingsSection()
                #endif
            }
            .platformNavigationTitle("Appearance")
        }
    }

    struct DownloadsSettingsView: View {
        @AppStorage(DownloadManager.maxConcurrentKey) private var maxConcurrent = 1
        @AppStorage(DownloadManager.autoDeleteKey) private var autoDeleteAfterWatching = false

        var body: some View {
            SettingsList {
                Section {
                    NavigationLink {
                        // Not a SettingsList, so it needs the in-page Back
                        // button the other drill-ins get from it on the Mac.
                        DownloadsView()
                            .settingsBackButton()
                    } label: {
                        Label("Manage Downloads", systemImage: "arrow.down.circle")
                    }
                }

                Section {
                    Stepper(
                        "Max Simultaneous Downloads: \(maxConcurrent)",
                        value: $maxConcurrent,
                        in: 1 ... 5
                    )

                    Toggle("Auto-Delete After Watching", isOn: $autoDeleteAfterWatching)
                } footer: {
                    Text("Download movies and episodes for offline playback. Auto-delete removes the file once you've finished watching.")
                }
            }
            .platformNavigationTitle("Downloads")
        }
    }

    /// Trakt, Simkl and MDBList — whichever this build has credentials for. OpenSubtitles
    /// lives under Player.
    struct ConnectedServicesView: View {
        var body: some View {
            SettingsList {
                ConnectedServicesSection()
            }
            .platformNavigationTitle("Connected Services")
        }
    }

    /// The tracker services this build has credentials for, each a row that
    /// pushes its page, so the list needs a navigation stack around it. Shared
    /// with the setup wizard's Connected Services page.
    struct ConnectedServicesSection: View {
        @State private var trakt = TraktService.shared
        @State private var simkl = SimklService.shared
        @State private var mdblist = MDBListService.shared

        var body: some View {
            Section {
                if trakt.isConfigured {
                    NavigationLink {
                        TraktIntegrationView()
                    } label: {
                        serviceLabel(
                            "Trakt",
                            systemImage: "arrow.trianglehead.2.clockwise.rotate.90.circle",
                            status: trakt.isConnected ? trakt.username.map { "@\($0)" } ?? String(localized: "Connected") : nil
                        )
                    }
                }

                if simkl.isConfigured {
                    NavigationLink {
                        SimklIntegrationView()
                    } label: {
                        serviceLabel(
                            "Simkl",
                            systemImage: "arrow.trianglehead.2.clockwise.rotate.90.circle",
                            status: simkl.isConnected ? simkl.username.map { "@\($0)" } ?? String(localized: "Connected") : nil
                        )
                    }
                }

                if mdblist.isConfigured {
                    NavigationLink {
                        MDBListIntegrationView()
                    } label: {
                        serviceLabel(
                            "MDBList",
                            systemImage: "arrow.trianglehead.2.clockwise.rotate.90.circle",
                            status: mdblist.isConnected ? mdblist.username.map { "@\($0)" } ?? String(localized: "Connected") : nil
                        )
                    }
                }

            } footer: {
                Text("Sync watched movies and episodes and show your Trakt, Simkl or MDBList watchlist on Home.")
            }
        }

        private func serviceLabel(_ title: LocalizedStringKey, systemImage: String, status: String?) -> some View {
            HStack {
                Label(title, systemImage: systemImage)
                Spacer()
                if let status {
                    Text(verbatim: status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

#endif
