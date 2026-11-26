//
//  AetherAbandonedCaches.swift
//  Streamen
//
//  The launch-time cleanup of what a killed process left of AetherEngine's
//  temporary files. The app and its tests reach the bridge through here: the
//  test bundle does not link `StreamenAetherBridge` itself.
//

#if !os(visionOS)

    import Foundation
    import StreamenAetherBridge

    enum AetherAbandonedCaches {
        /// See `StreamenAetherBridge.removeAbandonedCaches(in:)`.
        @discardableResult
        static func remove(in directory: URL = FileManager.default.temporaryDirectory) async -> Int {
            await StreamenAetherBridge.removeAbandonedCaches(in: directory)
        }
    }

#endif
