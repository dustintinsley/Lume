//
//  SetupWizardChrome.swift
//  Streamen
//
//  What every setup wizard page shares: the step indicator, the Back / Skip
//  Setup / Next bar, and the page scaffold (a grouped form on iOS, macOS and
//  visionOS; full-width focus rows in the Settings style on tvOS).
//

import SwiftUI

enum SetupWizardText {
    static let back: LocalizedStringKey = "Back"
    static let next: LocalizedStringKey = "Next"
    static let skip: LocalizedStringKey = "Skip Setup"

    static func step(_ page: SetupWizardPage) -> LocalizedStringKey {
        "Step \(page.number) of \(SetupWizardPage.allCases.count)"
    }
}

/// One dot per page, the current one filled, with "Step 2 of 6" beside it.
struct SetupWizardProgress: View {
    let page: SetupWizardPage

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                ForEach(SetupWizardPage.allCases) { item in
                    Capsule()
                        .fill(item.number <= page.number ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                        .frame(width: item == page ? 22 : 8, height: 8)
                }
            }
            Text(SetupWizardText.step(page))
            #if os(tvOS)
                .font(.system(size: TVSettingsMetrics.secondaryFontSize))
            #else
                .font(.footnote)
            #endif
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .animation(.snappy, value: page)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SetupWizardText.step(page)))
    }
}

/// While the playlist added on the Playlist page downloads behind the wizard.
private struct SetupWizardDownloadStatus: View {
    @Environment(AutoSyncQueue.self) private var queue: AutoSyncQueue?

    var body: some View {
        if let running = queue?.running {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Downloading “\(running.job.name)”…")
                    .lineLimit(1)
            }
            #if os(tvOS)
            .font(.system(size: TVSettingsMetrics.secondaryFontSize))
            #else
            .font(.footnote)
            #endif
            .foregroundStyle(.secondary)
        }
    }
}

/// Back, Skip Setup and Next. Next runs `onNext` (the page's own commit) or
/// moves on; Skip Setup ends the wizard on the defaults.
struct SetupWizardNavBar: View {
    let wizard: SetupWizardModel
    var nextTitle: LocalizedStringKey = SetupWizardText.next
    var isNextDisabled = false
    var isWorking = false
    var onNext: (() -> Void)?

    @Environment(CloudSyncCoordinator.self) private var cloudSync: CloudSyncCoordinator?

    private var isBusy: Bool {
        isWorking || wizard.isSkipping || wizard.sync.isWorking
    }

    private func next() {
        if let onNext {
            onNext()
        } else {
            wizard.goForward()
        }
    }

    private func skip() {
        wizard.skipSetup(using: cloudSync)
    }

    var body: some View {
        #if os(tvOS)
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 16) {
                    Button(action: next) {
                        if isBusy {
                            ProgressView()
                        } else {
                            Text(nextTitle)
                        }
                    }
                    .buttonStyle(TVSettingsActionButtonStyle(prominent: true))
                    .disabled(isNextDisabled)

                    if wizard.page.previous != nil {
                        Button(SetupWizardText.back) { wizard.goBack() }
                            .buttonStyle(TVSettingsActionButtonStyle())
                            .disabled(!wizard.canGoBack)
                    }

                    if wizard.page != .done {
                        Button(SetupWizardText.skip, action: skip)
                            .buttonStyle(TVSettingsActionButtonStyle())
                            .disabled(isBusy)
                    }
                }
                SetupWizardProgress(page: wizard.page)
                SetupWizardDownloadStatus()
            }
            .padding(.horizontal, TVSettingsMetrics.rowHPadding)
        #else
            // The progress gets its own row: beside the buttons, a long Next
            // title ("Continue Without Syncing") squeezed "Step 3 of 12" into
            // a column of single letters on a phone.
            VStack(spacing: 10) {
                SetupWizardDownloadStatus()
                SetupWizardProgress(page: wizard.page)
                HStack(spacing: 12) {
                    Button(SetupWizardText.back) { wizard.goBack() }
                        .buttonStyle(.bordered)
                        .disabled(!wizard.canGoBack)
                        .opacity(wizard.page.previous == nil ? 0 : 1)
                        .accessibilityHidden(wizard.page.previous == nil)
                        .layoutPriority(1)

                    Spacer(minLength: 12)

                    Button(action: next) {
                        ZStack {
                            Text(nextTitle)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .opacity(isBusy ? 0 : 1)
                            if isBusy {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }
                        .frame(minWidth: 72)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isNextDisabled || isBusy)
                    .keyboardShortcut(.defaultAction)
                }
                .controlSize(.large)

                if wizard.page != .done {
                    Button(SetupWizardText.skip, action: skip)
                        .buttonStyle(.borderless)
                        .font(.footnote)
                        .disabled(isBusy)
                }
            }
            .frame(maxWidth: 560)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background(.bar)
        #endif
    }
}

/// A page's icon, title and one-line explanation.
struct SetupWizardHeader: View {
    let systemImage: String
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey

    var body: some View {
        #if os(tvOS)
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: TVSettingsMetrics.titleFontSize, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(.system(size: TVSettingsMetrics.statusFontSize))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, TVSettingsMetrics.rowHPadding)
        #else
            VStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 48, weight: .regular))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        #endif
    }
}

/// A wizard page: header, the page's controls, then the nav bar. On iOS,
/// macOS and visionOS `content` is form sections; on tvOS it is Settings-style
/// rows, and Menu goes back a page.
struct SetupWizardPageScaffold<Content: View>: View {
    let wizard: SetupWizardModel
    let systemImage: String
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    var nextTitle: LocalizedStringKey = SetupWizardText.next
    var isWorking = false
    var onNext: (() -> Void)?
    @ViewBuilder let content: Content

    var body: some View {
        #if os(tvOS)
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    SetupWizardHeader(systemImage: systemImage, title: title, subtitle: subtitle)
                    content
                    SetupWizardNavBar(wizard: wizard, nextTitle: nextTitle, isWorking: isWorking, onNext: onNext)
                        .padding(.top, 12)
                }
                .frame(maxWidth: TVSettingsMetrics.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
            }
            .tvSettingsBackground()
            .onExitCommand(perform: wizard.canGoBack ? { wizard.goBack() } : nil)
        #else
            Form {
                Section {
                    SetupWizardHeader(systemImage: systemImage, title: title, subtitle: subtitle)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
                content
            }
            .formStyle(.grouped)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                SetupWizardNavBar(wizard: wizard, nextTitle: nextTitle, isWorking: isWorking, onNext: onNext)
            }
        #endif
    }
}

#if os(tvOS)
    /// A footnote under a group of tvOS rows.
    struct SetupWizardTVFootnote: View {
        let text: LocalizedStringKey

        init(_ text: LocalizedStringKey) {
            self.text = text
        }

        var body: some View {
            Text(text)
                .font(.system(size: TVSettingsMetrics.secondaryFontSize))
                .foregroundStyle(.secondary)
                .padding(.horizontal, TVSettingsMetrics.rowHPadding)
                .padding(.top, 6)
        }
    }
#endif
