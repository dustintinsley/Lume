//
//  AetherAbandonedCaches.swift
//  Streyma
//
//  The launch-time cleanup of what a killed process left of AetherEngine's
//  temporary files. The app and its tests reach the bridge through here: the
//  test bundle does not link `StreymaAetherBridge` itself.
//

#if !os(visionOS)

    import Foundation
    import StreymaAetherBridge

    enum AetherAbandonedCaches {
        /// See `StreymaAetherBridge.removeAbandonedCaches(in:)`.
        @discardableResult
        static func remove(in directory: URL = FileManager.default.temporaryDirectory) async -> Int {
            await StreymaAetherBridge.removeAbandonedCaches(in: directory)
        }
    }

#endif
