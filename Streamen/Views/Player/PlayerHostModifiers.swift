//
//  PlayerHostModifiers.swift
//  Streamen
//
//  Chrome every engine host shares: the tvOS tap-catcher's button style, the
//  Siri Remote's Menu and Play/Pause presses, the macOS hover reveal (with the
//  pointer hiding and the Mac kept awake during playback), and the
//  playback-rate label.
//

import SwiftUI
#if os(macOS)
    import AppKit
#endif

#if os(tvOS)
    /// Draws only its (clear) label — no focus highlight, scale or background —
    /// so the full-screen tap-catcher stays invisible even while it holds focus
    /// with the controls hidden.
    struct PlayerInvisibleButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
        }
    }
#endif

extension View {
    /// Runs `action` on the Siri remote's Menu/back press (tvOS only); a no-op
    /// elsewhere so the cross-platform body still compiles.
    @ViewBuilder
    func onMenuPress(perform action: @escaping () -> Void) -> some View {
        #if os(tvOS)
            onExitCommand(perform: action)
        #else
            self
        #endif
    }

    /// Runs `action` on the Siri remote's dedicated Play/Pause button (tvOS
    /// only); a no-op elsewhere so the cross-platform body still compiles.
    @ViewBuilder
    func onPlayPausePress(perform action: @escaping () -> Void) -> some View {
        #if os(tvOS)
            onPlayPauseCommand(perform: action)
        #else
            self
        #endif
    }
}

#if os(macOS)
    extension View {
        /// Shows the controls while the pointer moves over the player and
        /// hides them `hideDelay` after it leaves. The window's close, minimise
        /// and zoom buttons come and go with them. When the controls hide with
        /// the pointer over the video, the pointer hides too until it moves.
        /// While `isPlaying`, the Mac and its display stay awake: not every
        /// engine asks for that itself, so the host does it for all of them.
        func playerHoverRevealsControls(
            _ isControlsVisible: Binding<Bool>,
            isPlaying: Bool,
            hideDelay: Duration = .milliseconds(600),
            onActivity: @escaping () -> Void
        ) -> some View {
            modifier(PlayerHoverRevealModifier(
                isControlsVisible: isControlsVisible,
                isPlaying: isPlaying,
                hideDelay: hideDelay,
                onActivity: onActivity
            ))
        }
    }

    private struct PlayerHoverRevealModifier: ViewModifier {
        @Binding var isControlsVisible: Bool
        let isPlaying: Bool
        let hideDelay: Duration
        var onActivity: () -> Void
        @State private var hoverHideTask: Task<Void, Never>?
        @State private var isPointerInside = false
        /// The running "keep awake" activity while playback runs.
        @State private var awakeActivity: NSObjectProtocol?

        func body(content: Content) -> some View {
            content
                .onContinuousHover(coordinateSpace: .local) { phase in
                    switch phase {
                    case .active:
                        isPointerInside = true
                        if !isControlsVisible {
                            withAnimation(.easeInOut(duration: 0.2)) { isControlsVisible = true }
                        }
                        onActivity()
                        hoverHideTask?.cancel()
                    case .ended:
                        isPointerInside = false
                        hoverHideTask?.cancel()
                        let hideDelay = hideDelay
                        hoverHideTask = Task { @MainActor in
                            try? await Task.sleep(for: hideDelay)
                            guard !Task.isCancelled else { return }
                            withAnimation(.easeInOut(duration: 0.2)) { isControlsVisible = false }
                        }
                    }
                }
                .onChange(of: isControlsVisible) { _, visible in
                    // Shown again by AppKit as soon as the pointer moves,
                    // which also brings the controls back (above).
                    if !visible, isPointerInside {
                        NSCursor.setHiddenUntilMouseMoves(true)
                    }
                }
                .onAppear { keepAwake(isPlaying) }
                .onChange(of: isPlaying) { _, playing in keepAwake(playing) }
                .onDisappear {
                    hoverHideTask?.cancel()
                    keepAwake(false)
                }
                .macWindowButtonsFollow(isControlsVisible)
        }

        /// Holds off idle system and display sleep while video plays; paused
        /// or closed, the Mac sleeps on its usual schedule again.
        private func keepAwake(_ playing: Bool) {
            if playing, awakeActivity == nil {
                awakeActivity = ProcessInfo.processInfo.beginActivity(
                    options: [.userInitiated, .idleDisplaySleepDisabled],
                    reason: "Playing video"
                )
            } else if !playing, let activity = awakeActivity {
                ProcessInfo.processInfo.endActivity(activity)
                awakeActivity = nil
            }
        }
    }
#endif

extension Float {
    /// Compact playback-rate label, e.g. `1×`, `1.25×`. `%g` drops trailing zeros.
    nonisolated var playbackRateLabel: String {
        String(format: "%g×", self)
    }
}
