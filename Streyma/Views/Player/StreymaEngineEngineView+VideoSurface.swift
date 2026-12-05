import StreymaEngine
import SwiftUI

#if canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

// MARK: - Video surface

// Hosts the engine's `AVSampleBufferDisplayLayer` in the view hierarchy, kept in
// a companion file so `StreymaEngineEngineView` stays under the file-length limit.
#if canImport(UIKit)
    struct StreymaEngineVideoSurface: UIViewRepresentable {
        @ObservedObject var coordinator: StreymaEngineCoordinator

        func makeUIView(context _: Context) -> StreymaEngineHostView {
            StreymaEngineHostView()
        }

        func updateUIView(_ view: StreymaEngineHostView, context _: Context) {
            view.install(layer: coordinator.displayLayer)
        }
    }

    final class StreymaEngineHostView: UIView {
        private weak var hosted: StreymaDisplayLayer?

        func install(layer: StreymaDisplayLayer?) {
            guard hosted !== layer else { return }
            hosted?.removeFromSuperlayer()
            hosted = nil
            if let layer {
                layer.frame = bounds
                self.layer.addSublayer(layer)
                hosted = layer
            }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            hosted?.frame = bounds
            CATransaction.commit()
        }
    }

#elseif canImport(AppKit)
    struct StreymaEngineVideoSurface: NSViewRepresentable {
        @ObservedObject var coordinator: StreymaEngineCoordinator

        func makeNSView(context _: Context) -> StreymaEngineHostView {
            let view = StreymaEngineHostView()
            view.wantsLayer = true
            return view
        }

        func updateNSView(_ view: StreymaEngineHostView, context _: Context) {
            view.install(layer: coordinator.displayLayer)
        }
    }

    final class StreymaEngineHostView: NSView {
        private weak var hosted: StreymaDisplayLayer?

        func install(layer: StreymaDisplayLayer?) {
            guard hosted !== layer else { return }
            hosted?.removeFromSuperlayer()
            hosted = nil
            if let layer {
                layer.frame = bounds
                self.layer?.addSublayer(layer)
                hosted = layer
            }
        }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            hosted?.frame = bounds
            CATransaction.commit()
        }
    }
#endif
