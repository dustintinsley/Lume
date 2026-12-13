//
//  EPGSettingsView.swift
//  Streyma
//
//  Manages standalone EPG (TV guide) sources: add/remove custom XMLTV feeds,
//  set how often the guide refreshes, and trigger a manual refresh. Sources
//  created automatically for a playlist are listed here too — they can be
//  turned off or deleted but not edited (they follow the playlist). A deleted
//  one stays deleted until the playlist's guide address changes.
//  Each row has a context menu (long press, right-click) like the playlists'.
//  On iOS / macOS each source opens its own page, EPGSourceDetailView.
//

import SwiftData
import SwiftUI

struct EPGSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \EPGSource.addedAt) private var sources: [EPGSource]
    @State private var epgSync = EPGSyncService.shared
    @AppStorage(SyncFrequency.epgStorageKey) private var freqRaw = SyncFrequency.epgDefaultValue.rawValue
    @AppStorage(LiveTVGuideSettings.historyHoursKey) private var historyHoursRaw = LiveTVGuideSettings.historyHoursDefault

    @State private var showingAdd = false
    /// The source a row's context menu asked to delete, awaiting confirmation.
    @State private var sourceToDelete: EPGSource?
    #if os(tvOS)
        @State private var addName = ""
        @State private var addURL = ""
    #endif

    private var frequency: Binding<SyncFrequency> {
        Binding(
            get: { SyncFrequency.resolveEPG(freqRaw) },
            set: { freqRaw = $0.rawValue }
        )
    }

    private var historyWindow: Binding<GuideHistoryWindow> {
        Binding(
            get: { GuideHistoryWindow(snapping: historyHoursRaw) },
            set: { historyHoursRaw = $0.rawValue }
        )
    }

    var body: some View {
        Group {
            #if os(tvOS)
                tvBody
            #else
                formBody
            #endif
        }
        .alert(
            sourceToDelete.map { Text("Delete \($0.name)?") } ?? Text(verbatim: ""),
            isPresented: Binding(get: { sourceToDelete != nil }, set: { if !$0 { sourceToDelete = nil } }),
            presenting: sourceToDelete
        ) { source in
            Button("Delete Source", role: .destructive) { delete(source) }
            Button("Cancel", role: .cancel) {}
        } message: { source in
            EPGSourceDeleteMessage(source: source)
        }
    }

    /// Turn Off / On, Sync at Startup and Delete, for a source row.
    @ViewBuilder
    private func sourceMenu(_ source: EPGSource) -> some View {
        Button {
            source.isEnabled.toggle()
            try? modelContext.save()
        } label: {
            if source.isEnabled {
                Label("Turn Off", systemImage: "eye.slash")
            } else {
                Label("Turn On", systemImage: "eye")
            }
        }
        if source.isEnabled {
            Button {
                source.syncAtLaunch.toggle()
                try? modelContext.save()
            } label: {
                if source.syncAtLaunch {
                    Label("Don’t Sync at Startup", systemImage: "arrow.clockwise")
                } else {
                    Label("Sync at Startup", systemImage: "arrow.clockwise")
                }
            }
        }
        Divider()
        Button(role: .destructive) {
            sourceToDelete = source
        } label: {
            Label("Delete Source…", systemImage: "trash")
        }
    }

    // MARK: - Actions

    private func addSource(name: String, url: String) {
        Self.addManualSource(name: name, url: url, in: modelContext)
    }

    /// Adds a custom XMLTV source. Also used by the setup wizard's TV Guide page.
    static func addManualSource(name: String, url: String, in context: ModelContext) {
        let trimmedURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = EPGSource(
            name: trimmedName.isEmpty ? String(localized: "Custom Guide") : trimmedName,
            url: trimmedURL
        )
        context.insert(source)
        try? context.save()
    }

    private func delete(_ source: EPGSource) {
        EPGSourceReconciler.delete(source, in: modelContext)
    }
}

/// What deleting a source does, under its confirmation. Shared with
/// EPGSourceDetailView.
struct EPGSourceDeleteMessage: View {
    let source: EPGSource

    var body: some View {
        if source.isManual {
            Text("Guide data from this source is removed the next time the guide refreshes.")
        } else {
            Text("Guide data from this source is removed the next time the guide refreshes. It stays deleted until the playlist’s guide address changes.")
        }
    }
}

// MARK: - iOS / macOS

#if !os(tvOS)

    private extension EPGSettingsView {
        /// A `List` like the Playlists page, so the two settings pages share one
        /// layout; each source opens its own page (EPGSourceDetailView).
        var formBody: some View {
            SettingsList {
                sourcesSection
                refreshSection
                historySection
            }
            .platformNavigationTitle("TV Guide")
            .sheet(isPresented: $showingAdd) {
                AddEPGSourceView { name, url in addSource(name: name, url: url) }
            }
        }

        var sourcesSection: some View {
            Section {
                if sources.isEmpty {
                    Text("No EPG sources yet. Adding a playlist sets one up automatically, or add a custom XMLTV feed below.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(sources) { source in
                        NavigationLink {
                            EPGSourceDetailView(source: source)
                        } label: {
                            EPGSourceRow(source: source)
                        }
                        .contextMenu { sourceMenu(source) }
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            delete(sources[index])
                        }
                    }
                }

                Button {
                    showingAdd = true
                } label: {
                    Label("Add EPG Source", systemImage: "plus")
                }
            } header: {
                Text("Sources")
            } footer: {
                Text("Guide data is matched to channels across all your playlists. Open a source to turn it off, edit it, or set it to sync at startup.")
            }
        }

        var refreshSection: some View {
            Section {
                Picker("Refresh", selection: frequency) {
                    ForEach(SyncFrequency.allCases) { frequency in
                        Text(frequency.label).tag(frequency)
                    }
                }
                .pickerStyle(.menu)

                Button {
                    epgSync.syncNow()
                } label: {
                    HStack {
                        Label("Sync Now", systemImage: "arrow.triangle.2.circlepath")
                        if epgSync.isSyncing {
                            Spacer()
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                }
                .disabled(epgSync.isSyncing || sources.isEmpty)
            } header: {
                Text("Automatic Refresh")
            } footer: {
                Text("The TV guide refreshes automatically in the background at this interval.")
            }
        }

        var historySection: some View {
            Section {
                Picker("Guide History", selection: historyWindow) {
                    ForEach(GuideHistoryWindow.allCases) { window in
                        Text(window.displayName).tag(window)
                    }
                }
                .pickerStyle(.menu)
            } footer: {
                Text("How far back the TV guide shows programmes on channels with catch-up. Your provider decides how much can actually be replayed.")
            }
        }
    }

    /// A source's list row, laid out like a playlist's: name over a one-line
    /// subtitle, with its state at the trailing edge.
    struct EPGSourceRow: View {
        let source: EPGSource

        var body: some View {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(source.name)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
                if !source.isEnabled {
                    Text("Off")
                        .foregroundStyle(.secondary)
                } else if source.syncStatus == .error {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .accessibilityLabel(Text("Last refresh failed"))
                }
            }
            .padding(.vertical, 1)
        }

        private var subtitle: String {
            if source.syncStatus == .error {
                return String(localized: "Last refresh failed")
            }
            if let last = source.lastSyncDate {
                return last.formatted(.relative(presentation: .named))
            }
            return source.isManual ? source.url : String(localized: "From playlist")
        }
    }

    /// A small sheet to add a manual XMLTV source.
    struct AddEPGSourceView: View {
        @Environment(\.dismiss) private var dismiss
        @State private var name = ""
        @State private var url = ""
        let onAdd: (String, String) -> Void

        var body: some View {
            NavigationStack {
                Form {
                    Section("Source") {
                        TextField("Name", text: $name)
                        TextField("XMLTV URL", text: $url)
                        #if os(iOS) || os(visionOS)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                        #endif
                            .autocorrectionDisabled()
                            .textContentType(.URL)
                    }
                }
                #if os(macOS)
                .formStyle(.grouped)
                .frame(minWidth: 420, minHeight: 220)
                #endif
                .navigationTitle("Add EPG Source")
                #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                #endif
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Add") {
                                onAdd(name, url)
                                dismiss()
                            }
                            .disabled(url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { dismiss() }
                        }
                    }
            }
        }
    }

#endif

// MARK: - tvOS

#if os(tvOS)

    private extension EPGSettingsView {
        /// Rendered inline inside the Settings detail pane (the enclosing pane
        /// supplies the ScrollView, background and width framing).
        var tvBody: some View {
            VStack(alignment: .leading, spacing: 36) {
                tvSourcesSection
                tvAddSection
                tvRefreshSection
                tvHistorySection
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        var tvSourcesSection: some View {
            VStack(alignment: .leading, spacing: 8) {
                TVSettingsSectionLabel("EPG Sources")

                if sources.isEmpty {
                    Text("No EPG sources yet. Adding a playlist sets one up automatically.")
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 2) {
                        ForEach(sources) { source in
                            tvSourceRow(source)
                        }
                    }
                }
            }
        }

        func tvSourceRow(_ source: EPGSource) -> some View {
            HStack(spacing: 16) {
                Button {
                    source.isEnabled.toggle()
                    try? modelContext.save()
                } label: {
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(source.name)
                            Text(tvSubtitle(source))
                                .font(.system(size: 20))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer(minLength: 0)
                        Text(source.isEnabled ? "On" : "Off")
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(TVSettingsRowButtonStyle())
                .contextMenu { sourceMenu(source) }

                if source.isEnabled {
                    Button {
                        source.syncAtLaunch.toggle()
                        try? modelContext.save()
                    } label: {
                        HStack(spacing: 12) {
                            Text("Sync at Startup")
                            Text(source.syncAtLaunch ? "On" : "Off")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(TVSettingsRowButtonStyle())
                    .fixedSize()
                }

                Button {
                    sourceToDelete = source
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(TVContentIconButtonStyle())
                .accessibilityLabel("Delete \(source.name)")
            }
        }

        func tvSubtitle(_ source: EPGSource) -> String {
            if source.syncStatus == .error {
                return String(localized: "Last refresh failed")
            }
            if let last = source.lastSyncDate {
                return last.formatted(.relative(presentation: .named))
            }
            return source.isManual ? source.url : String(localized: "From playlist")
        }

        var tvAddSection: some View {
            VStack(alignment: .leading, spacing: 8) {
                TVSettingsSectionLabel("Add Custom Source")

                if showingAdd {
                    VStack(spacing: 18) {
                        TVSettingsField(title: "Name", placeholder: "Name", text: $addName, contentType: .name)
                        TVSettingsField(title: "XMLTV URL", placeholder: "XMLTV URL", text: $addURL, contentType: .URL)
                    }
                    VStack(spacing: 2) {
                        Button("Add Source") {
                            addSource(name: addName, url: addURL)
                            addName = ""
                            addURL = ""
                            showingAdd = false
                        }
                        .buttonStyle(TVSettingsRowButtonStyle())
                        .disabled(addURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        Button("Cancel") { showingAdd = false }
                            .buttonStyle(TVSettingsRowButtonStyle())
                    }
                } else {
                    Button {
                        showingAdd = true
                    } label: {
                        HStack(spacing: 16) {
                            Image(systemName: "plus")
                                .font(.system(size: 22, weight: .medium))
                            Text("Add EPG Source")
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(TVSettingsRowButtonStyle())
                }
            }
        }

        var tvRefreshSection: some View {
            VStack(alignment: .leading, spacing: 8) {
                TVSettingsSectionLabel("Automatic Refresh")

                VStack(spacing: 2) {
                    ForEach(SyncFrequency.allCases) { option in
                        Button {
                            frequency.wrappedValue = option
                        } label: {
                            HStack(spacing: 16) {
                                Text(option.label)
                                Spacer(minLength: 0)
                                if frequency.wrappedValue == option {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 24, weight: .semibold))
                                }
                            }
                        }
                        .buttonStyle(TVSettingsRowButtonStyle())
                    }

                    Button {
                        epgSync.syncNow()
                    } label: {
                        HStack(spacing: 16) {
                            Text("Sync Now")
                            Spacer(minLength: 0)
                            if epgSync.isSyncing {
                                ProgressView()
                            }
                        }
                    }
                    .buttonStyle(TVSettingsRowButtonStyle())
                    .disabled(epgSync.isSyncing || sources.isEmpty)
                }

                Text("The TV guide refreshes automatically in the background at this interval.")
                    .font(.system(size: 20))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, TVSettingsMetrics.rowHPadding)
                    .padding(.top, 6)
            }
        }

        var tvHistorySection: some View {
            VStack(alignment: .leading, spacing: 8) {
                TVOptionCycleRow(
                    title: "Guide History",
                    valueLabel: String(localized: historyWindow.wrappedValue.displayName)
                ) {
                    historyHoursRaw = PlayerOptionCycle.next(historyHoursRaw, in: GuideHistoryWindow.self)
                }

                Text("How far back the TV guide shows programmes on channels with catch-up. Your provider decides how much can actually be replayed.")
                    .font(.system(size: 20))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, TVSettingsMetrics.rowHPadding)
                    .padding(.top, 6)
            }
        }
    }

#endif
