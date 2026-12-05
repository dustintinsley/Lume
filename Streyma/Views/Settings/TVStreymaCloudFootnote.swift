//
//  TVStreymaCloudFootnote.swift
//  Streyma
//

#if os(tvOS)

    import SwiftUI

    extension View {
        /// The Streyma Cloud steps' explanatory or error line under a row, inset
        /// to line up with the row labels.
        func tvStreymaCloudFootnote(isError: Bool = false) -> some View {
            font(.system(size: 22))
                .foregroundStyle(isError ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                .padding(.horizontal, TVSettingsMetrics.rowHPadding)
        }
    }

#endif
