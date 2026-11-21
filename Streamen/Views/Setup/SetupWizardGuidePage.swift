//
//  SetupWizardGuidePage.swift
//  Streamen
//
//  The setup wizard's TV Guide page, between Playlists and Library: the guide
//  sources (each playlist's own and any custom XMLTV feed), Add EPG Source, and
//  how often the guide refreshes. It reuses Settings › TV Guide: on tvOS its
//  inline rows as they are; elsewhere its row, add sheet, source page, delete
//  rule (EPGSourceReconciler.delete) and the guide's refresh setting.
//

import SwiftData
import SwiftUI

struct SetupGuidePage: View {
    let wizard: SetupWizardModel

    #if !os(tvOS)
        @Environment(\.modelContext) private var modelContext
        @Query(sort: \EPGSource.addedAt) private var sources: [EPGSource]
        @AppStorage(SyncFrequency.epgStorageKey) private var freqRaw = SyncFrequency.epgDefaultValue.rawValue
        @State private var showingAdd = false
        /// The source whose page (Settings' own) is open.
        @State private var sourceToOpen: EPGSource?
        @State private var sourceToDelete: EPGSource?

        private var frequency: Binding<SyncFrequency> {
            Binding(
                get: { SyncFrequency.resolveEPG(freqRaw) },
                set: { freqRaw = $0.rawValue }
            )
        }
    #endif

    var body: some View {
        SetupWizardPageScaffold(
            wizard: wizard,
            systemImage: "list.bullet.rectangle.portrait.fill",
            title: "TV Guide",
            subtitle: "Check the guide sources your playlists brought, add another XMLTV feed, and choose how often the guide refreshes."
        ) {
            #if os(tvOS)
                EPGSettingsView()
            #else
                sourcesSection
                refreshSection
            #endif
        }
        #if !os(tvOS)
        .sheet(isPresented: $showingAdd) {
            AddEPGSourceView { name, url in
                EPGSettingsView.addManualSource(name: name, url: url, in: modelContext)
            }
        }
        .sheet(item: $sourceToOpen) { source in
            NavigationStack {
                EPGSourceDetailView(source: source)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { sourceToOpen = nil }
                        }
                    }
            }
            #if os(macOS)
            .frame(minWidth: 520, minHeight: 520)
            #endif
        }
        .alert(
            sourceToDelete.map { Text("Delete \($0.name)?") } ?? Text(verbatim: ""),
            isPresented: Binding(get: { sourceToDelete != nil }, set: { if !$0 { sourceToDelete = nil } }),
            presenting: sourceToDelete
        ) { source in
            Button("Delete Source", role: .destructive) {
                EPGSourceReconciler.delete(source, in: modelContext)
            }
            Button("Cancel", role: .cancel) {}
        } message: { source in
            EPGSourceDeleteMessage(source: source)
        }
        #endif
    }

    #if !os(tvOS)
        private var sourcesSection: some View {
            Section {
                if sources.isEmpty {
                    Text("No EPG sources yet. Adding a playlist sets one up automatically, or add a custom XMLTV feed below.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ForEach(sources) { source in
                    Button {
                        sourceToOpen = source
                    } label: {
                        HStack(spacing: 8) {
                            EPGSourceRow(source: source)
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contextMenu { menu(for: source) }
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

        private var refreshSection: some View {
            Section {
                Picker("Refresh", selection: frequency) {
                    ForEach(SyncFrequency.allCases) { frequency in
                        Text(frequency.label).tag(frequency)
                    }
                }
                .pickerStyle(.menu)
            } header: {
                Text("Automatic Refresh")
            } footer: {
                Text("The TV guide refreshes automatically in the background at this interval.")
            }
        }

        @ViewBuilder
        private func menu(for source: EPGSource) -> some View {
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
            Divider()
            Button(role: .destructive) {
                sourceToDelete = source
            } label: {
                Label("Delete Source…", systemImage: "trash")
            }
        }
    #endif
}
