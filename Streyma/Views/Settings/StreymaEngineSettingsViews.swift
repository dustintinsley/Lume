//
//  StreymaEngineSettingsViews.swift
//  Streyma
//
//  The Streyma Engine's option surface in Settings, split out of
//  `PlayerEngineSettingsViews.swift` so the shared file stays under the
//  file-length limit. Same two presentations as the other engines: a grouped
//  `Form` section for iOS/macOS and the flat Apple-TV-style detail block for
//  tvOS.
//
//  Every control is backed directly by `@AppStorage`, read back by the
//  coordinator through `StreymaEngineOptions` the next time a stream starts.
//

import SwiftUI

// MARK: - iOS / macOS form

#if !os(tvOS)

    /// Streyma Engine options as a grouped `Form` section.
    struct StreymaEngineSettingsForm: View {
        @AppStorage(PlayerSettings.Streyma.hardwareDecodeKey) private var hardwareDecode = PlayerSettings.Streyma.hardwareDecodeDefault
        @AppStorage(PlayerSettings.Streyma.deinterlaceModeKey) private var deinterlaceMode = StreymaDeinterlaceMode.defaultValue.rawValue
        @AppStorage(PlayerSettings.Streyma.deinterlaceRateKey) private var deinterlaceRate = StreymaDeinterlaceRate.defaultValue.rawValue
        @AppStorage(PlayerSettings.Streyma.httpReconnectKey) private var httpReconnect = PlayerSettings.Streyma.httpReconnectDefault
        @AppStorage(PlayerSettings.Streyma.liveBufferKey) private var liveBuffer = PlayerSettings.Streyma.liveBufferDefault
        @AppStorage(PlayerSettings.Streyma.vodBufferKey) private var vodBuffer = PlayerSettings.Streyma.vodBufferDefault
        @AppStorage(PlayerSettings.Streyma.videoQueueDepthKey) private var videoQueueDepth = PlayerSettings.Streyma.videoQueueDepthDefault
        @AppStorage(PlayerSettings.Streyma.audioQueueDepthKey) private var audioQueueDepth = PlayerSettings.Streyma.audioQueueDepthDefault
        @AppStorage(PlayerSettings.Streyma.stallThresholdKey) private var stallThreshold = PlayerSettings.Streyma.stallThresholdDefault
        @AppStorage(PlayerSettings.Streyma.ioTimeoutKey) private var ioTimeout = StreymaIOTimeout.defaultValue.rawValue
        @AppStorage(PlayerSettings.Streyma.probeSizeKey) private var probeSize = StreymaProbeSize.auto.rawValue
        @AppStorage(PlayerSettings.Streyma.analyzeDurationKey) private var analyzeDuration = StreymaAnalyzeDuration.auto.rawValue

        @State private var showResetConfirmation = false

        var body: some View {
            Section {
                Toggle("Hardware Decoding", isOn: $hardwareDecode)

                Picker("Deinterlace", selection: $deinterlaceMode) {
                    ForEach(StreymaDeinterlaceMode.allCases) { Text($0.label).tag($0.rawValue) }
                }
                if deinterlaceMode != StreymaDeinterlaceMode.off.rawValue {
                    Picker("Frame Rate", selection: $deinterlaceRate) {
                        ForEach(StreymaDeinterlaceRate.allCases) { Text($0.label).tag($0.rawValue) }
                    }
                }

                Picker("Video Queue Depth", selection: $videoQueueDepth) {
                    ForEach(StreymaVideoQueuePreset.values, id: \.self) { Text(StreymaVideoQueuePreset.label($0)).tag($0) }
                }
                Picker("Audio Queue Depth", selection: $audioQueueDepth) {
                    ForEach(StreymaAudioQueuePreset.values, id: \.self) { Text(StreymaAudioQueuePreset.label($0)).tag($0) }
                }

                Toggle("HTTP Reconnect", isOn: $httpReconnect)

                Picker("Live Buffer", selection: $liveBuffer) {
                    ForEach(StreymaBufferPreset.values, id: \.self) { Text(StreymaBufferPreset.label($0)).tag($0) }
                }
                Picker("On-Demand Buffer", selection: $vodBuffer) {
                    ForEach(StreymaBufferPreset.values, id: \.self) { Text(StreymaBufferPreset.label($0)).tag($0) }
                }

                Picker("Stall Detection", selection: $stallThreshold) {
                    ForEach(StreymaStallThresholdPreset.values, id: \.self) { Text(StreymaStallThresholdPreset.label($0)).tag($0) }
                }
                Picker("Network Timeout", selection: $ioTimeout) {
                    ForEach(StreymaIOTimeout.allCases) { Text($0.label).tag($0.rawValue) }
                }

                Picker("Probe Size", selection: $probeSize) {
                    ForEach(StreymaProbeSize.allCases) { Text($0.label).tag($0.rawValue) }
                }
                Picker("Analyze Duration", selection: $analyzeDuration) {
                    ForEach(StreymaAnalyzeDuration.allCases) { Text($0.label).tag($0.rawValue) }
                }
            } footer: {
                Text("Deinterlacing removes the combing interlaced broadcasts — most live sport — show on motion, without giving up hardware decoding. ")
                    + Text("Automatic filters only streams that report interlaced frames; choose Always for providers that don't. Doubling the frame rate smooths motion at a higher cost. ")
                    + Text("The buffers set how much decoded media is held before playback starts or resumes — raise them if high-bitrate 4K streams stutter. ")
                    + Text("Queue depths trade memory for smoothness: decoded 4K video frames are large, so raise the video queue cautiously. Applied the next time playback starts.")
            }

            Section {
                Button("Restore Defaults", role: .destructive) {
                    showResetConfirmation = true
                }
            }
            .confirmationDialog(
                "Restore the default Streamen Engine options?",
                isPresented: $showResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Restore Defaults", role: .destructive) {
                    PlayerSettings.Streyma.resetToDefaults()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    /// Dedicated screen wrapping the Streyma Engine options, pushed from the Player
    /// settings section so every engine's options are reachable regardless of
    /// the priority order.
    struct StreymaEngineSettingsScreen: View {
        var body: some View {
            Form {
                StreymaEngineSettingsForm()
            }
            .platformNavigationTitle("Streamen Engine Options")
        }
    }

#endif

// MARK: - tvOS detail

#if os(tvOS)

    /// Streyma Engine options for the tvOS settings detail pane.
    struct StreymaEngineSettingsTVDetail: View {
        @AppStorage(PlayerSettings.Streyma.hardwareDecodeKey) private var hardwareDecode = PlayerSettings.Streyma.hardwareDecodeDefault
        @AppStorage(PlayerSettings.Streyma.deinterlaceModeKey) private var deinterlaceMode = StreymaDeinterlaceMode.defaultValue.rawValue
        @AppStorage(PlayerSettings.Streyma.deinterlaceRateKey) private var deinterlaceRate = StreymaDeinterlaceRate.defaultValue.rawValue
        @AppStorage(PlayerSettings.Streyma.httpReconnectKey) private var httpReconnect = PlayerSettings.Streyma.httpReconnectDefault
        @AppStorage(PlayerSettings.Streyma.liveBufferKey) private var liveBuffer = PlayerSettings.Streyma.liveBufferDefault
        @AppStorage(PlayerSettings.Streyma.vodBufferKey) private var vodBuffer = PlayerSettings.Streyma.vodBufferDefault
        @AppStorage(PlayerSettings.Streyma.videoQueueDepthKey) private var videoQueueDepth = PlayerSettings.Streyma.videoQueueDepthDefault
        @AppStorage(PlayerSettings.Streyma.audioQueueDepthKey) private var audioQueueDepth = PlayerSettings.Streyma.audioQueueDepthDefault
        @AppStorage(PlayerSettings.Streyma.stallThresholdKey) private var stallThreshold = PlayerSettings.Streyma.stallThresholdDefault
        @AppStorage(PlayerSettings.Streyma.ioTimeoutKey) private var ioTimeout = StreymaIOTimeout.defaultValue.rawValue
        @AppStorage(PlayerSettings.Streyma.probeSizeKey) private var probeSize = StreymaProbeSize.auto.rawValue
        @AppStorage(PlayerSettings.Streyma.analyzeDurationKey) private var analyzeDuration = StreymaAnalyzeDuration.auto.rawValue

        @State private var showResetConfirmation = false

        var body: some View {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Streamen Engine — Decoding")
                    TVOptionToggleRow(title: "Hardware Decoding", isOn: $hardwareDecode)
                    TVOptionCycleRow(
                        title: "Deinterlace",
                        valueLabel: (StreymaDeinterlaceMode(rawValue: deinterlaceMode) ?? .defaultValue).label
                    ) { deinterlaceMode = PlayerOptionCycle.next(deinterlaceMode, in: StreymaDeinterlaceMode.self) }
                    if deinterlaceMode != StreymaDeinterlaceMode.off.rawValue {
                        TVOptionCycleRow(
                            title: "Frame Rate",
                            valueLabel: (StreymaDeinterlaceRate(rawValue: deinterlaceRate) ?? .defaultValue).label
                        ) { deinterlaceRate = PlayerOptionCycle.next(deinterlaceRate, in: StreymaDeinterlaceRate.self) }
                    }
                    TVOptionCycleRow(title: "Video Queue Depth", valueLabel: StreymaVideoQueuePreset.label(videoQueueDepth)) {
                        videoQueueDepth = PlayerOptionCycle.next(videoQueueDepth, in: StreymaVideoQueuePreset.values)
                    }
                    TVOptionCycleRow(title: "Audio Queue Depth", valueLabel: StreymaAudioQueuePreset.label(audioQueueDepth)) {
                        audioQueueDepth = PlayerOptionCycle.next(audioQueueDepth, in: StreymaAudioQueuePreset.values)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Streamen Engine — Network & Buffering")
                    TVOptionToggleRow(title: "HTTP Reconnect", isOn: $httpReconnect)
                    TVOptionCycleRow(title: "Live Buffer", valueLabel: StreymaBufferPreset.label(liveBuffer)) {
                        liveBuffer = PlayerOptionCycle.next(liveBuffer, in: StreymaBufferPreset.values)
                    }
                    TVOptionCycleRow(title: "On-Demand Buffer", valueLabel: StreymaBufferPreset.label(vodBuffer)) {
                        vodBuffer = PlayerOptionCycle.next(vodBuffer, in: StreymaBufferPreset.values)
                    }
                    TVOptionCycleRow(title: "Stall Detection", valueLabel: StreymaStallThresholdPreset.label(stallThreshold)) {
                        stallThreshold = PlayerOptionCycle.next(stallThreshold, in: StreymaStallThresholdPreset.values)
                    }
                    TVOptionCycleRow(
                        title: "Network Timeout",
                        valueLabel: (StreymaIOTimeout(rawValue: ioTimeout) ?? .defaultValue).label
                    ) { ioTimeout = PlayerOptionCycle.next(ioTimeout, in: StreymaIOTimeout.self) }
                }

                VStack(alignment: .leading, spacing: 8) {
                    TVSettingsSectionLabel("Streamen Engine — Stream Analysis")
                    TVOptionCycleRow(
                        title: "Probe Size",
                        valueLabel: (StreymaProbeSize(rawValue: probeSize) ?? .auto).label
                    ) { probeSize = PlayerOptionCycle.next(probeSize, in: StreymaProbeSize.self) }
                    TVOptionCycleRow(
                        title: "Analyze Duration",
                        valueLabel: (StreymaAnalyzeDuration(rawValue: analyzeDuration) ?? .auto).label
                    ) { analyzeDuration = PlayerOptionCycle.next(analyzeDuration, in: StreymaAnalyzeDuration.self) }
                }

                TVOptionResetRow(title: "Restore Defaults") { showResetConfirmation = true }
            }
            .confirmationDialog(
                "Restore the default Streamen Engine options?",
                isPresented: $showResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Restore Defaults", role: .destructive) {
                    PlayerSettings.Streyma.resetToDefaults()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

#endif
