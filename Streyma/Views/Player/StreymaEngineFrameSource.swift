//
//  StreymaEngineFrameSource.swift
//  Streyma
//
//  Feeds the folded-screen reflection (`FoldedReflectionView`) from
//  StreymaEngine. Its `SystemRenderer` presents decoded frames through an
//  `AVSampleBufferDisplayLayer` (`StreymaDisplayLayer`), which the coordinator
//  exposes; that layer's renderer hands back the frame it is showing
//  (`displayedPixelBuffer()`, iOS 17.4), so nothing in the engine changes.
//  StreymaEngine has no Fill/Fit switch, so the picture is always fitted.
//

#if os(iOS)

    import AVFoundation
    import CoreVideo

    final class StreymaEngineFrameSource: ReflectionFrameSource {
        /// Set by the engine view; weak so the source never outlives playback.
        weak var coordinator: StreymaEngineCoordinator?

        func latestFrame() -> CVPixelBuffer? {
            coordinator?.displayLayer?.sampleBufferRenderer.displayedPixelBuffer()
        }
    }

#endif
