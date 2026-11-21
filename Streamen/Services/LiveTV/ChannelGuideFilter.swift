//
//  ChannelGuideFilter.swift
//  Streamen
//
//  Settings › Live TV › Only Channels with Guide: hides the channels the TV
//  guide has nothing for, which in a big provider list is often most of them.
//

import Foundation
import SwiftData

nonisolated enum ChannelGuideFilter {
    static let onlyWithGuideKey = "streamen.liveTV.onlyChannelsWithGuide"
    static let onlyWithGuideDefault = false

    /// How far ahead a channel needs a listing to count as having a guide.
    static let lookahead: TimeInterval = 12 * 3600

    /// The guide channel ids among `channelIds` with a programme on now or in
    /// the next 12 hours. A failed fetch hides nothing.
    static func channelsWithListings(container: ModelContainer, channelIds: [String], now: Date) -> Set<String> {
        guard !channelIds.isEmpty else { return [] }
        let end = now.addingTimeInterval(lookahead)
        var descriptor = FetchDescriptor<EPGListing>(
            predicate: #Predicate {
                channelIds.contains($0.channelId) && $0.end > now && $0.start < end
            }
        )
        descriptor.propertiesToFetch = [\.channelId]
        guard let listings = try? ModelContext(container).fetch(descriptor) else { return Set(channelIds) }
        return Set(listings.map(\.channelId))
    }

    /// `streams` without the ones `withGuide` leaves out; all of them until it is known.
    static func apply(_ streams: [LiveStream], enabled: Bool, withGuide: Set<String>?) -> [LiveStream] {
        guard enabled, let withGuide else { return streams }
        return streams.filter { withGuide.contains($0.epgChannelId ?? "") }
    }
}
