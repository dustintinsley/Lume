//
//  SubtitleTiming.swift
//  Streamen
//
//  Moving subtitles earlier or later when they're out of sync with the
//  picture, from the subtitle menu. Engines that can shift their cues adopt
//  `SubtitleDelayAdjusting`; the menus offer the controls only for those.
//  The shift lasts for the item being played: each new load starts at zero,
//  because how far a subtitle file is off differs from one file to the next.
//

import SwiftUI

/// An engine that can show its subtitles earlier or later than their timing.
@MainActor
protocol SubtitleDelayAdjusting: AnyObject {
    /// Seconds the subtitles are shifted: positive shows them later, negative earlier.
    var subtitleDelay: Double { get }
    func setSubtitleDelay(_ seconds: Double)
}

nonisolated enum SubtitleTiming {
    /// One press of Earlier or Later.
    static let step = 0.5
    /// The furthest either way.
    static let limit = 60.0

    static func clamped(_ seconds: Double) -> Double {
        min(max(seconds, -limit), limit)
    }

    /// "+1.5 s", "−0.5 s", "0 s".
    static func label(_ seconds: Double) -> String {
        let value = seconds.formatted(.number.precision(.fractionLength(0 ... 1)).sign(strategy: .always(includingZero: false)))
        return String(localized: "\(value) s", comment: "A subtitle timing shift in seconds, e.g. +1.5 s")
    }
}

/// The Earlier / Later / Reset items for a subtitle menu.
struct SubtitleTimingMenuSection: View {
    let adjuster: SubtitleDelayAdjusting
    /// Read separately so the section re-renders with the engine's published value.
    let delay: Double
    var onAction: () -> Void = {}

    var body: some View {
        Section {
            Button {
                adjuster.setSubtitleDelay(SubtitleTiming.clamped(delay - SubtitleTiming.step))
                onAction()
            } label: {
                Label("Show Earlier", systemImage: "gobackward")
            }
            Button {
                adjuster.setSubtitleDelay(SubtitleTiming.clamped(delay + SubtitleTiming.step))
                onAction()
            } label: {
                Label("Show Later", systemImage: "goforward")
            }
            if delay != 0 {
                Button {
                    adjuster.setSubtitleDelay(0)
                    onAction()
                } label: {
                    Label("Reset Timing", systemImage: "arrow.uturn.backward")
                }
            }
        } header: {
            Text("Subtitle Timing: \(SubtitleTiming.label(delay))")
        }
    }
}
