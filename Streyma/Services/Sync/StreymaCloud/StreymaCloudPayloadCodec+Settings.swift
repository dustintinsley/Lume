import Foundation
import StreymaCloudKit
import SwiftData

// MARK: - parentalPin

nonisolated extension SyncedParentalPIN: StreymaCloudPayloadMappable {
    static var streymaCloudType: String {
        "parentalPin"
    }

    var streymaCloudKey: String {
        StreymaCloudPayloadCodec.parentalPINKey
    }

    var streymaCloudFields: [String: JSONValue] {
        [
            "pinHash": .string(pinHash),
            "updatedAt": StreymaCloudPayloadCodec.wire(updatedAt)
        ]
    }

    static func streymaCloudKey(for _: StreymaCloudPayloadCodec.Fields) throws -> String {
        StreymaCloudPayloadCodec.parentalPINKey
    }

    func applyStreymaCloudFields(_ fields: StreymaCloudPayloadCodec.Fields) throws {
        let pinHash = try fields.string("pinHash")
        let updatedAt = try fields.date("updatedAt")

        self.pinHash = pinHash
        self.updatedAt = updatedAt
    }

    static func makeBlankForStreymaCloud() -> SyncedParentalPIN {
        SyncedParentalPIN(pinHash: "")
    }
}

// MARK: - categoryRestriction

nonisolated extension SyncedCategoryRestriction: StreymaCloudPayloadMappable {
    static var streymaCloudType: String {
        "categoryRestriction"
    }

    var streymaCloudKey: String {
        StreymaCloudPayloadCodec.categoryRestrictionKey(categoryID: categoryID)
    }

    var streymaCloudFields: [String: JSONValue] {
        [
            "categoryID": .string(categoryID),
            "isRestricted": .bool(isRestricted),
            "updatedAt": StreymaCloudPayloadCodec.wire(updatedAt)
        ]
    }

    static func streymaCloudKey(for fields: StreymaCloudPayloadCodec.Fields) throws -> String {
        try StreymaCloudPayloadCodec.categoryRestrictionKey(categoryID: fields.string("categoryID"))
    }

    func applyStreymaCloudFields(_ fields: StreymaCloudPayloadCodec.Fields) throws {
        let categoryID = try fields.string("categoryID")
        let isRestricted = try fields.bool("isRestricted")
        let updatedAt = try fields.date("updatedAt")

        self.categoryID = categoryID
        self.isRestricted = isRestricted
        self.updatedAt = updatedAt
    }

    static func makeBlankForStreymaCloud() -> SyncedCategoryRestriction {
        SyncedCategoryRestriction(categoryID: "")
    }
}

// MARK: - sportsFollow

nonisolated extension SyncedSportsFollow: StreymaCloudPayloadMappable {
    static var streymaCloudType: String {
        "sportsFollow"
    }

    var streymaCloudKey: String {
        StreymaCloudPayloadCodec.sportsFollowKey(profileID: profileID, key: key)
    }

    var streymaCloudFields: [String: JSONValue] {
        typealias Codec = StreymaCloudPayloadCodec
        return [
            "key": .string(key),
            "kindRaw": .string(kindRaw),
            "profileID": Codec.wire(profileID),
            "sortOrder": Codec.wire(sortOrder),
            "updatedAt": Codec.wire(updatedAt)
        ]
    }

    static func streymaCloudKey(for fields: StreymaCloudPayloadCodec.Fields) throws -> String {
        try StreymaCloudPayloadCodec.sportsFollowKey(
            profileID: fields.optionalUUID("profileID"),
            key: fields.string("key")
        )
    }

    func applyStreymaCloudFields(_ fields: StreymaCloudPayloadCodec.Fields) throws {
        let key = try fields.string("key")
        let kindRaw = try fields.string("kindRaw")
        let profileID = try fields.optionalUUID("profileID")
        let sortOrder = try fields.int("sortOrder")
        let updatedAt = try fields.date("updatedAt")

        self.key = key
        self.kindRaw = kindRaw
        self.profileID = profileID
        self.sortOrder = sortOrder
        self.updatedAt = updatedAt
    }

    static func makeBlankForStreymaCloud() -> SyncedSportsFollow {
        SyncedSportsFollow(key: "", profileID: nil)
    }
}

// MARK: - recordingServer

nonisolated extension SyncedRecordingServer: StreymaCloudPayloadMappable {
    static var streymaCloudType: String {
        "recordingServer"
    }

    var streymaCloudKey: String {
        StreymaCloudPayloadCodec.recordingServerKey(id: id)
    }

    /// `token` is a pairing credential; it only ever leaves the device inside
    /// the sealed envelope.
    var streymaCloudFields: [String: JSONValue] {
        typealias Codec = StreymaCloudPayloadCodec
        return [
            "id": Codec.wire(id),
            "kindRaw": .string(kindRaw),
            "name": .string(name),
            "baseURL": .string(baseURL),
            "serverID": Codec.wire(serverID),
            "deviceID": Codec.wire(deviceID),
            "token": .string(token),
            "isEnabled": .bool(isEnabled),
            "updatedAt": Codec.wire(updatedAt)
        ]
    }

    static func streymaCloudKey(for fields: StreymaCloudPayloadCodec.Fields) throws -> String {
        try StreymaCloudPayloadCodec.recordingServerKey(id: fields.uuid("id"))
    }

    func applyStreymaCloudFields(_ fields: StreymaCloudPayloadCodec.Fields) throws {
        let id = try fields.uuid("id")
        let kindRaw = try fields.string("kindRaw")
        let name = try fields.string("name")
        let baseURL = try fields.string("baseURL")
        let serverID = try fields.optionalUUID("serverID")
        let deviceID = try fields.optionalUUID("deviceID")
        let token = try fields.string("token")
        let isEnabled = try fields.bool("isEnabled")
        let updatedAt = try fields.date("updatedAt")

        self.id = id
        // Raw, not through `kind`: an unknown backend must survive to be written back.
        self.kindRaw = kindRaw
        self.name = name
        self.baseURL = baseURL
        self.serverID = serverID
        self.deviceID = deviceID
        self.token = token
        self.isEnabled = isEnabled
        self.updatedAt = updatedAt
    }

    static func makeBlankForStreymaCloud() -> SyncedRecordingServer {
        SyncedRecordingServer(name: "", baseURL: "")
    }
}

// MARK: - liveTVPrefs

nonisolated extension SyncedLiveTVPreferences: StreymaCloudPayloadMappable {
    static var streymaCloudType: String {
        "liveTVPrefs"
    }

    var streymaCloudKey: String {
        StreymaCloudPayloadCodec.liveTVPreferencesKey
    }

    var streymaCloudFields: [String: JSONValue] {
        [
            "showsFavorites": .bool(showsFavorites),
            "showsRecentlyWatched": .bool(showsRecentlyWatched),
            "updatedAt": StreymaCloudPayloadCodec.wire(updatedAt)
        ]
    }

    static func streymaCloudKey(for _: StreymaCloudPayloadCodec.Fields) throws -> String {
        StreymaCloudPayloadCodec.liveTVPreferencesKey
    }

    func applyStreymaCloudFields(_ fields: StreymaCloudPayloadCodec.Fields) throws {
        let showsFavorites = try fields.bool("showsFavorites")
        let showsRecentlyWatched = try fields.bool("showsRecentlyWatched")
        let updatedAt = try fields.date("updatedAt")

        self.showsFavorites = showsFavorites
        self.showsRecentlyWatched = showsRecentlyWatched
        self.updatedAt = updatedAt
    }

    static func makeBlankForStreymaCloud() -> SyncedLiveTVPreferences {
        SyncedLiveTVPreferences(
            showsFavorites: LiveTVRailSettings.showsFavoritesDefault,
            showsRecentlyWatched: LiveTVRailSettings.showsRecentlyWatchedDefault
        )
    }
}
