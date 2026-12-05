//
//  StreymaEnginePictureInPictureStub.swift
//  Streyma
//
//  StreymaEngine compiles `PictureInPictureBridge` for iOS, macOS and tvOS only,
//  so `StreymaEngineCoordinator` doesn't build for visionOS. This stand-in has
//  the same surface and never supports Picture in Picture there.
//

#if os(visionOS)

    import StreymaEngine

    @MainActor
    final class PictureInPictureBridge {
        let isSupported = false
        let isActive = false
        var onActiveChange: ((Bool) -> Void)?

        init(session _: PlayerSession, mediaInfo _: MediaInfo) {}

        func toggle() {}
    }

#endif
