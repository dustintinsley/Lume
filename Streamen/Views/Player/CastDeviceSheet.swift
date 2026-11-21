//
//  CastDeviceSheet.swift
//  Streamen
//
//  The full-screen player's Cast picker on iPhone and iPad: the Chromecast
//  receivers discovery finds, the one Streamen is connected to, and an AirPlay
//  row that opens the system route picker.
//
//  Discovery runs only while the sheet is open, so the local-network prompt
//  comes with the first tap on the Cast button and never at launch.
//
//  Chromecast is Streamen Pro; AirPlay is free. A free user's receiver rows open
//  the paywall instead of connecting, and the AirPlay row always works. When
//  the stream on screen can't be cast, the receiver rows are disabled and the
//  resolver's reason says why; when its audio likely won't play there, a
//  footer warns but casting stays possible.
//

#if os(iOS)
    import SwiftUI

    struct CastDeviceSheet: View {
        let castSession: PlayerCastSession

        @Environment(\.dismiss) private var dismiss
        @State private var cast = CastService.shared
        @State private var premium = PremiumManager.shared
        @State private var showsPaywall = false
        @State private var searchTimedOut = false

        var body: some View {
            NavigationStack {
                List {
                    chromecastSection
                    airPlaySection
                }
                .navigationTitle(Text(Strings.title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .paywall(isPresented: $showsPaywall, highlight: .chromecast)
            .onAppear { cast.startDiscovery() }
            .onDisappear { cast.stopDiscovery() }
            .task {
                try? await Task.sleep(for: .seconds(Self.searchPatience))
                searchTimedOut = true
            }
            .onChange(of: cast.chromecastConnection) { _, connection in
                // The player takes it from here and swaps its controls for
                // the casting surface.
                if connection == .connected, cast.isPlayerCastRequested {
                    dismiss()
                }
            }
        }

        /// How long "Searching" shows before an empty list reads as "none".
        private static let searchPatience: Double = 6

        private var unsupportedReason: CastStreamResolver.Reason? {
            castSession.castability.unsupportedReason
        }

        private var canPickReceiver: Bool {
            unsupportedReason == nil
        }

        // MARK: - Chromecast

        private var chromecastSection: some View {
            Section {
                switch cast.chromecastConnection {
                case .connected:
                    connectedRow
                case .connecting:
                    connectingRow
                case .idle:
                    EmptyView()
                }
                ForEach(availableDevices) { device in
                    deviceRow(device)
                }
                if availableDevices.isEmpty, cast.chromecastConnection == .idle {
                    searchStatus
                }
            } header: {
                Text(Strings.chromecastHeader)
            } footer: {
                if let unsupportedReason {
                    Text(unsupportedReason.message)
                } else if let audio = castSession.unplayableAudioLabel {
                    Label {
                        Text(CastStreamResolver.audioWarning(format: audio))
                    } icon: {
                        Image(systemName: "speaker.slash")
                    }
                }
            }
        }

        /// Discovered receivers, less the one already in the section's top row.
        private var availableDevices: [CastDevice] {
            guard cast.chromecastConnection != .idle, let name = cast.chromecastDeviceName else {
                return cast.devices
            }
            return cast.devices.filter { $0.name != name }
        }

        private func deviceRow(_ device: CastDevice) -> some View {
            receiverRow(name: device.name, detail: device.modelName, systemImage: device.kind.systemImage) {
                cast.connect(to: device)
            }
            .disabled(!canPickReceiver || cast.chromecastConnection == .connecting)
        }

        /// The receiver Streamen is connected to. Picking it casts this player's
        /// stream there without a new connection — it may be playing
        /// something else, or a session the SDK resumed at launch.
        @ViewBuilder
        private var connectedRow: some View {
            receiverRow(
                name: cast.chromecastDeviceName ?? String(localized: CastDevice.unnamedName),
                detail: String(localized: "Connected"),
                systemImage: "tv.badge.wifi.fill"
            ) {
                cast.requestPlayerCast()
                dismiss()
            }
            .disabled(!canPickReceiver)

            Button("Disconnect", role: .destructive) {
                cast.endSession(stopReceiver: true)
            }
        }

        /// A Chromecast row: Pro runs `action`, everyone else gets the paywall.
        private func receiverRow(
            name: String,
            detail: String?,
            systemImage: String,
            action: @escaping () -> Void
        ) -> some View {
            Button {
                if premium.isPremium {
                    action()
                } else {
                    showsPaywall = true
                }
            } label: {
                HStack {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name)
                            if let detail {
                                Text(detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } icon: {
                        Image(systemName: systemImage)
                    }
                    Spacer()
                    if !premium.isPremium {
                        PremiumBadge()
                    }
                }
            }
        }

        private var connectingRow: some View {
            HStack {
                Label {
                    Text(Self.connectingTitle(
                        deviceName: cast.chromecastDeviceName ?? String(localized: CastDevice.unnamedName)
                    ))
                } icon: {
                    ProgressView()
                }
                Spacer()
                Button("Cancel") {
                    cast.endSession(stopReceiver: true)
                }
                .buttonStyle(.borderless)
            }
        }

        static func connectingTitle(deviceName name: String) -> LocalizedStringResource {
            LocalizedStringResource(
                "player.cast.sheet.connecting",
                defaultValue: "Connecting to \(name)…",
                comment: "Player › Cast sheet: row shown while Streamen connects to a Chromecast. The argument is the Chromecast's name."
            )
        }

        @ViewBuilder
        private var searchStatus: some View {
            if searchTimedOut {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Strings.noDevices)
                        .foregroundStyle(.secondary)
                    Text(Strings.localNetworkHint)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            } else {
                HStack(spacing: 10) {
                    ProgressView()
                    Text(Strings.searching)
                        .foregroundStyle(.secondary)
                }
            }
        }

        // MARK: - AirPlay

        private var airPlaySection: some View {
            Section {
                if cast.isAirPlayActive {
                    // iOS gives apps no way to end an AirPlay route, so the row
                    // that stops it opens the system picker, where the viewer
                    // picks this device; the footer says so.
                    Label {
                        Text(Strings.airPlayPlayingOn(cast.airPlayRouteName))
                    } icon: {
                        Image(systemName: "airplayvideo")
                            .foregroundStyle(.tint)
                    }
                    pickerRow(Strings.airPlayStop, systemImage: "iphone")
                } else {
                    pickerRow(Strings.airPlayRow, systemImage: "airplayvideo")
                }
            } header: {
                Text("AirPlay")
            } footer: {
                if cast.isAirPlayActive {
                    Text(Strings.airPlayStopHint)
                }
            }
        }

        /// A row that opens the system AirPlay picker. The picker draws no icon
        /// of its own here; it is the tap target over the row's label.
        private func pickerRow(_ title: LocalizedStringResource, systemImage: String) -> some View {
            ZStack {
                Label {
                    Text(title)
                } icon: {
                    Image(systemName: systemImage)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
                AirPlayRoutePicker(rowLabel: String(localized: title))
            }
        }
    }

    private enum Strings {
        static let title = LocalizedStringResource(
            "player.cast.sheet.title",
            defaultValue: "Cast To",
            comment: "Player › Cast sheet: title of the sheet that lists Chromecast and AirPlay devices to play on."
        )
        static let chromecastHeader = LocalizedStringResource(
            "player.cast.sheet.chromecast",
            defaultValue: "Chromecast",
            comment: "Player › Cast sheet: header above the list of Chromecast devices."
        )
        static let searching = LocalizedStringResource(
            "player.cast.sheet.searching",
            defaultValue: "Searching for devices…",
            comment: "Player › Cast sheet: shown while Streamen looks for Chromecast devices on the network."
        )
        static let noDevices = LocalizedStringResource(
            "player.cast.sheet.no-devices",
            defaultValue: "No devices found",
            comment: "Player › Cast sheet: shown when no Chromecast device was found on the network."
        )
        static let localNetworkHint = LocalizedStringResource(
            "player.cast.sheet.local-network-hint",
            defaultValue: """
            Make sure your Chromecast is on the same Wi-Fi network as this device. \
            If you declined Local Network access for Streamen, allow it again in Settings › Privacy & Security › Local Network.
            """,
            comment: "Player › Cast sheet: hint below “No devices found” on how to make a Chromecast show up."
        )
        static let airPlayRow = LocalizedStringResource(
            "player.cast.sheet.airplay",
            defaultValue: "AirPlay…",
            comment: "Player › Cast sheet: row that opens the system AirPlay device picker."
        )
        static let airPlayStop = LocalizedStringResource(
            "player.cast.sheet.airplay-stop",
            defaultValue: "Stop AirPlay…",
            comment: "Player › Cast sheet: row shown while AirPlay is on. It opens the system AirPlay picker, where the viewer picks this device to stop AirPlay."
        )
        static let airPlayStopHint = LocalizedStringResource(
            "player.cast.sheet.airplay-stop-hint",
            defaultValue: "To stop AirPlay, choose your iPhone or iPad in the list that opens. It may be called “iPhone Speaker”, but the video comes back too.",
            comment: "Player › Cast sheet: footer under the AirPlay rows while AirPlay is on, explaining how to bring playback back to the device."
        )

        /// "Playing on <TV>", or "Playing on AirPlay" when iOS reports no name.
        static func airPlayPlayingOn(_ name: String?) -> LocalizedStringResource {
            guard let name else {
                return LocalizedStringResource(
                    "player.cast.sheet.airplay-playing",
                    defaultValue: "Playing on AirPlay",
                    comment: "Player › Cast sheet: status row while AirPlay is on and iOS reports no device name."
                )
            }
            return LocalizedStringResource(
                "player.cast.sheet.airplay-playing-on",
                defaultValue: "Playing on \(name)",
                comment: "Player › Cast sheet: status row while AirPlay is on. The argument is the AirPlay TV or speaker's name."
            )
        }
    }
#endif
