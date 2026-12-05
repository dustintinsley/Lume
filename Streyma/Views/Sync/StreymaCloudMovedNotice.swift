//
//  StreymaCloudMovedNotice.swift
//  Streyma
//
//  The one-time "Sync moved to Streyma Cloud" alert, raised at the root after
//  another Apple device moved this one to Streyma Cloud
//  (`SyncedBackendChoiceWatcher` queues it). Older builds on the user's other
//  devices stay on iCloud, so it asks for an update there.
//
//  Waits for the safe moment `RootNoticeGate` defines.
//

import SwiftUI

extension View {
    /// Shows the queued "Sync moved to Streyma Cloud" alert once. A no-op outside
    /// CloudKit builds, which never hand off between Apple devices.
    func streymaCloudMovedNotice() -> some View {
        modifier(StreymaCloudMovedNoticeModifier(isEnabled: StreymaApp.isCloudKitEnvironment))
    }
}

private struct StreymaCloudMovedNoticeModifier: ViewModifier {
    let isEnabled: Bool

    @AppStorage(StreymaCloudSettings.Key.movedNoticePending) private var isPending = false
    @AppStorage(StreymaCloudSettings.Key.movedNoticeShown) private var wasShown = false
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .alert("Sync moved to Streyma Cloud", isPresented: $isPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Update Streamen on your other devices so they keep syncing.")
            }
            .rootNoticeGate(canShow: isEnabled && isPending && !wasShown, isPresented: $isPresented) {
                wasShown = true
                isPending = false
            }
    }
}
