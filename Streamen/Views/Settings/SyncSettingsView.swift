//
//  SyncSettingsView.swift
//  Streamen
//
//  Settings ▸ Sync on iOS, macOS and visionOS: which backend this device syncs
//  through (iCloud, Streamen Cloud or Off), each switch confirmed first, plus the
//  active backend's status and, for Streamen Cloud, this device's name, the
//  account's devices, the recovery key, Leave and Delete. A child profile needs
//  the parental PIN to get in. The confirmations, their text
//  (SyncSettingsPromptText) and their model (SyncSettingsModel) are shared
//  with the tvOS pane (TVSyncSettingsView).
//

import SwiftUI

#if !os(tvOS)

    struct SyncSettingsView: View {
        @Environment(CloudSyncCoordinator.self) private var coordinator: CloudSyncCoordinator?

        var body: some View {
            ParentalGateView(subtitle: "Enter your PIN to change sync settings.") {
                if let coordinator {
                    SyncSettingsList(coordinator: coordinator)
                } else {
                    SettingsList {}
                        .platformNavigationTitle("Sync")
                }
            }
        }
    }

    private struct SyncSettingsList: View {
        let coordinator: CloudSyncCoordinator

        @State private var model = SyncSettingsModel()
        @AppStorage(StreamenCloudSettings.Key.recoveryKeyViewed) private var recoveryKeyViewed = false

        private var status: CloudSyncStatus {
            coordinator.status
        }

        var body: some View {
            SettingsList {
                backendSection
                switch coordinator.selectedBackend {
                case .icloud: iCloudSection
                case .streamencloud: streamenCloudSections
                case .off: offSection
                }
            }
            .platformNavigationTitle("Sync")
            .syncSettingsFlows(model)
            .task { model.deviceName = coordinator.streamenCloudDeviceName }
            .onDisappear { model.commitDeviceName(using: coordinator) }
        }

        // MARK: Backend choice

        private var backendSection: some View {
            SyncBackendPickerSection(coordinator: coordinator, model: model)
        }

        // MARK: iCloud

        private var iCloudSection: some View {
            Section {
                HStack {
                    Label("iCloud Sync", systemImage: iCloudIconName)
                    Spacer()
                    Text(CloudSyncStatusText.accountDescription(status.account))
                        .foregroundStyle(.secondary)
                }
                CloudSyncStatusText.detail(for: status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                SyncNowButton(coordinator: coordinator)
            } footer: {
                Text(CloudSyncStatusText.footer)
            }
        }

        private var iCloudIconName: String {
            if status.isSyncing { return "arrow.triangle.2.circlepath.icloud" }
            switch status.account {
            case .available: return "checkmark.icloud"
            case .noAccount, .restricted, .couldNotDetermine, .temporarilyUnavailable: return "xmark.icloud"
            case .unknown: return "icloud"
            }
        }

        // MARK: Streamen Cloud

        @ViewBuilder
        private var streamenCloudSections: some View {
            Section {
                LabeledContent("Status") {
                    Text(CloudSyncStatusText.summary(status))
                }
                CloudSyncStatusText.detail(for: status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                SyncNowButton(coordinator: coordinator)
                LabeledContent("Device Name") {
                    TextField("Device Name", text: $model.deviceName, prompt: Text(verbatim: StreamenCloudSettings.genericModelName))
                        .multilineTextAlignment(.trailing)
                        .autocorrectionDisabled()
                        .onSubmit { model.commitDeviceName(using: coordinator) }
                }
            } header: {
                Text("Streamen Cloud")
            } footer: {
                Text(SyncSettingsPromptText.privacyNote)
            }

            Section {
                Button {
                    model.sheet = .addDevice
                } label: {
                    Label("Add a Device", systemImage: "plus.circle")
                }
                NavigationLink {
                    StreamenCloudDevicesView()
                } label: {
                    Label("Devices", systemImage: "laptopcomputer.and.iphone")
                }
                NavigationLink {
                    StreamenCloudRecoveryKeyView(context: .settings)
                } label: {
                    HStack {
                        Label("Recovery Key", systemImage: "key")
                        Spacer(minLength: 8)
                        if !recoveryKeyViewed {
                            SyncSettingsBadge()
                        }
                    }
                }
            }

            Section {
                Button("Leave Streamen Cloud", role: .destructive) {
                    model.requestLeave(using: coordinator)
                }
                .modifier(SyncPromptDialog(model: model, coordinator: coordinator) { prompt in
                    if case .leave = prompt { !model.leaveFromPicker } else { false }
                })
                Button("Delete Streamen Cloud Account", role: .destructive) {
                    model.prompt = .deleteAccount
                }
                .modifier(SyncPromptDialog(model: model, coordinator: coordinator) { $0 == .deleteAccount })
            }
            .disabled(model.isWorking)
        }

        // MARK: Off

        private var offSection: some View {
            Section {
                CloudSyncStatusText.detail(for: status)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// The Sync With picker: each change confirmed first, then made through
    /// `SyncSettingsModel`. Shared by Settings › Sync and the setup wizard's
    /// Sync page, so both switch backends the same way.
    struct SyncBackendPickerSection: View {
        let coordinator: CloudSyncCoordinator
        let model: SyncSettingsModel

        var body: some View {
            Section {
                Picker("Sync With", selection: Binding(
                    get: { coordinator.selectedBackend },
                    set: { model.request($0, using: coordinator) }
                )) {
                    ForEach(coordinator.availableBackends, id: \.self) { backend in
                        Text(SyncSettingsPromptText.name(of: backend)).tag(backend)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .disabled(model.isWorking)
                .modifier(SyncPromptDialog(model: model, coordinator: coordinator) { prompt in
                    switch prompt {
                    case .switchTo, .setUpStreamenCloud: true
                    // Streamen Cloud → iCloud is a Leave; from the picker it
                    // has to show here, where it was asked for.
                    case .leave: model.leaveFromPicker
                    case .deleteAccount: false
                    }
                })
                if model.isWorking {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Working…")
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Sync With")
            }
        }
    }

    extension View {
        /// The failure alert and the Streamen Cloud sheets a `SyncSettingsModel`
        /// asks for.
        func syncSettingsFlows(_ model: SyncSettingsModel) -> some View {
            modifier(SyncSettingsFlows(model: model))
        }
    }

    private struct SyncSettingsFlows: ViewModifier {
        @Bindable var model: SyncSettingsModel

        func body(content: Content) -> some View {
            content
                .alert(
                    model.alert?.title ?? "",
                    isPresented: $model.isAlertPresented,
                    presenting: model.alert
                ) { _ in
                    Button("OK", role: .cancel) {}
                } message: { alert in
                    Text(verbatim: alert.message)
                }
                .sheet(item: $model.sheet) { sheet in
                    switch sheet {
                    case .join: StreamenCloudPairingSheet(role: .join)
                    case .addDevice: StreamenCloudPairingSheet(role: .addDevice(code: nil))
                    case .restore: StreamenCloudRestoreSheet()
                    case let .recoveryKey(recoveryKey): StreamenCloudRecoveryKeyView(context: .created(recoveryKey: recoveryKey))
                    }
                }
        }
    }

    /// The confirmation for the prompts `anchors` accepts, attached to the
    /// control that raises them so an iPad popover points at it.
    /// Runs a sync pass right away on the active backend, with a spinner while
    /// it runs. Disabled when there is nothing to reach (no iCloud account, or
    /// no Streamen Cloud membership).
    private struct SyncNowButton: View {
        let coordinator: CloudSyncCoordinator

        var body: some View {
            // The button holds only the label, like the other action rows, so
            // it keeps the tint and dims when disabled; the spinner sits beside it.
            HStack {
                Button {
                    Task { await coordinator.syncNow() }
                } label: {
                    Label("Sync Now", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(coordinator.isSyncingNow || !coordinator.canSyncNow)
                Spacer()
                if coordinator.isSyncingNow {
                    ProgressView()
                        .controlSize(.small)
                }
            }
        }
    }

    private struct SyncPromptDialog: ViewModifier {
        let model: SyncSettingsModel
        let coordinator: CloudSyncCoordinator
        let anchors: (SyncSettingsModel.Prompt) -> Bool

        func body(content: Content) -> some View {
            let prompt = model.prompt.flatMap { anchors($0) ? $0 : nil }
            content
                .confirmationDialog(
                    prompt.map(SyncSettingsPromptText.title) ?? Text(verbatim: ""),
                    isPresented: Binding(
                        get: { prompt != nil },
                        set: { if !$0 { model.prompt = nil } }
                    ),
                    titleVisibility: .visible,
                    presenting: prompt
                ) { prompt in
                    SyncSettingsPromptActions(prompt: prompt, model: model, coordinator: coordinator) { model.sheet = $0 }
                } message: { prompt in
                    SyncSettingsPromptText.message(prompt, leaveTarget: coordinator.streamenCloudLeaveTarget)
                }
        }
    }

#endif

/// The dot that marks a Streamen Cloud recovery key nobody has looked at yet,
/// on the Recovery Key row and the root Settings ▸ Sync row.
struct SyncSettingsBadge: View {
    var body: some View {
        Circle()
            .fill(.red)
            .frame(width: 10, height: 10)
            .accessibilityLabel("Recovery key not viewed")
    }
}

// MARK: - Confirmations

/// The buttons of a Sync confirmation, shared with the tvOS pane. `open`
/// starts the flow a button asks for: a sheet here, a drill-in on tvOS.
struct SyncSettingsPromptActions: View {
    let prompt: SyncSettingsModel.Prompt
    let model: SyncSettingsModel
    let coordinator: CloudSyncCoordinator
    let open: (SyncSettingsModel.Sheet) -> Void

    var body: some View {
        switch prompt {
        case let .switchTo(target):
            if target == .off {
                Button("Turn Off Sync", role: .destructive) { model.switchBackend(to: target, using: coordinator) }
            } else {
                Button("Switch and Bring Playlists") { model.switchBackend(to: target, using: coordinator) }
                Button("Switch Without Playlists") {
                    model.switchBackend(to: target, carryingPlaylists: false, using: coordinator)
                }
            }
            Button("Cancel", role: .cancel) {}
        case .setUpStreamenCloud:
            Button("Create New Account") { model.createAccount(using: coordinator) }
            Button("Join with a Code") { open(.join) }
            Button("Restore from Recovery Key") { open(.restore) }
            Button("Cancel", role: .cancel) {}
        case .leave:
            if coordinator.streamenCloudLeaveTarget == .icloud {
                Button("Leave and Bring Playlists") { model.leave(using: coordinator) }
                Button("Leave Without Playlists", role: .destructive) {
                    model.leave(carryingPlaylists: false, using: coordinator)
                }
            } else {
                Button("Leave Streamen Cloud", role: .destructive) { model.leave(using: coordinator) }
            }
            Button("Cancel", role: .cancel) {}
        case .deleteAccount:
            Button("Delete Account", role: .destructive) { model.deleteAccount(using: coordinator) }
            Button("Cancel", role: .cancel) {}
        }
    }
}
