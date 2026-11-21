//
//  SetupWizardAppearancePage.swift
//  Streamen
//
//  The setup wizard's first page on iOS, iPadOS, macOS and visionOS: the
//  Settings ▸ Appearance choices. System, Dark or Light, the app icon (iOS
//  and macOS), and on an iPhone Duo the folded-screen reflection. tvOS has no
//  Appearance settings, so its wizard leaves this page out
//  (`SetupWizardPage.allCases`).
//

import SwiftUI

struct SetupAppearancePage: View {
    let wizard: SetupWizardModel

    @AppStorage(AppAppearance.storageKey)
    private var appearanceRaw = AppAppearance.defaultValue.rawValue
    #if os(iOS)
        /// The device has a hinge: an iPhone Duo. Settings shows the iPhone
        /// Duo section on every iPhone; the wizard only where it applies.
        @State private var hasHinge = false
    #endif

    var body: some View {
        #if os(tvOS)
            // Never on screen: tvOS's `allCases` has no Appearance page.
            EmptyView()
        #else
            SetupWizardPageScaffold(
                wizard: wizard,
                systemImage: "paintbrush.fill",
                title: "Appearance",
                subtitle: "How Streamen looks. You can change it any time in Settings ▸ Appearance."
            ) {
                Section {
                    Picker("Appearance", selection: $appearanceRaw) {
                        ForEach(AppAppearance.allCases) { appearance in
                            Text(appearance.title).tag(appearance.rawValue)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } footer: {
                    Text("Follow the device appearance, or keep Streamen always in Dark or Light Mode.")
                }

                #if os(iOS) || os(macOS)
                    AppIconPickerSection()
                #endif

                #if os(iOS)
                    if hasHinge {
                        IPhoneDuoSettingsSection()
                    }
                #endif
            }
            #if os(iOS)
            .background {
                HingePresenceReader { hasHinge = $0 }
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
            #endif
        #endif
    }
}

#if os(iOS)

    /// Reports whether the device has a hinge, folded or not, through
    /// `UIHingeInteraction` (iOS 27.1 and later). Every other device, and
    /// earlier systems, report none. In DEBUG, `-simulate-fold` counts as one,
    /// as it does for the player's folded layout.
    struct HingePresenceReader: UIViewRepresentable {
        var onChange: (Bool) -> Void

        func makeUIView(context _: Context) -> HingePresenceProbe {
            let view = HingePresenceProbe()
            view.onChange = onChange
            return view
        }

        func updateUIView(_ view: HingePresenceProbe, context _: Context) {
            view.onChange = onChange
        }
    }

    final class HingePresenceProbe: UIView {
        var onChange: ((Bool) -> Void)?
        private var hasHinge = false

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            backgroundColor = .clear
            if #available(iOS 27.1, *) {
                addInteraction(UIHingeInteraction { [weak self] _, update in
                    // Nil when the hierarchy has no hinge, or the view left
                    // the window; keep the last answer for the latter.
                    guard update.hinge != nil else { return }
                    self?.report(true)
                })
            }
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            #if DEBUG
                if window != nil, CommandLine.arguments.contains("-simulate-fold") {
                    report(true)
                }
            #endif
        }

        private func report(_ value: Bool) {
            guard value != hasHinge else { return }
            hasHinge = value
            onChange?(value)
        }
    }

#endif
