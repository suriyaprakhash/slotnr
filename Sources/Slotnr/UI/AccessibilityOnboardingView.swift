import SwiftUI

private struct OnboardingContentSizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

/// Onboarding popup shown on every launch while macOS hasn't trusted Slotnr
/// yet, so users know why window snapping is unavailable and where to enable
/// the Accessibility permission. It can be closed at any time to skip it;
/// it returns on the next launch until access is granted.
public struct AccessibilityOnboardingView: View {
    @ObservedObject private var accessibilityManager = AccessibilityManager.shared
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var localizationManager = LocalizationManager.shared
    @ObservedObject private var designerManager = DesignerManager.shared
    private let windowManager = WindowManager.shared
    @State private var currentPage = 0
    /// Invoked when the popup should close, either because the user skipped
    /// it or access was granted while the popup was open.
    private let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    public init(
        onDismiss: @escaping () -> Void,
        onContentSizeChange: @escaping (CGSize) -> Void = { _ in }
    ) {
        self.onDismiss = onDismiss
        self.onContentSizeChange = onContentSizeChange
    }

    private var isTrusted: Bool { accessibilityManager.isTrusted }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
            ?? localizedString("about.unknown", "Unknown")
    }

    private var appBuildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String
            ?? localizedString("about.unknown", "Unknown")
    }

    private let onContentSizeChange: (CGSize) -> Void

    private func localizedString(_ key: String, _ fallback: String) -> String {
        localizationManager.localizedString(key, default: fallback)
    }

    public var body: some View {
        VStack(spacing: 12) {
            if currentPage == 0 {
                welcomePage
            } else if currentPage == 1 {
                accessibilityPage
            } else {
                setupPage
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 16)
        .padding(.top, 20)
        .frame(width: 380)
        .background(
            GeometryReader { geometry in
                Color.clear.preference(
                    key: OnboardingContentSizePreferenceKey.self,
                    value: geometry.size
                )
            }
        )
        .onPreferenceChange(OnboardingContentSizePreferenceKey.self, perform: onContentSizeChange)
    }

    private var welcomePage: some View {
        VStack(spacing: 14) {
            SlotnrLogoMark(size: 64)

            Text(localizedString("onboarding.thankYou.title", "Thank you for downloading Slotnr"))
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            Text(localizedString("onboarding.thankYou.message", "Thanks for giving Slotnr a try. This app is completely free to use."))
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 4) {
                Text(localizationManager.localizedString("about.version.format", default: "Version %@", appVersion))
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
                Text(localizationManager.localizedString("about.build.format", default: "Build %@", appBuildNumber))
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 10)

            pageIndicator

            Button(action: { currentPage = 1 }) {
                Text(localizedString("onboarding.next", "Next"))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.slotnrBlue)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        }
    }

    private var accessibilityPage: some View {
        VStack(spacing: 12) {
            SlotnrLogoMark(size: 52)

            Text(localizedString("onboarding.title", "Enable Accessibility to Get Started"))
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            accessibilityDescription

            pageIndicator

            HStack(spacing: 8) {
                Button(action: { currentPage = 0 }) {
                    Text(localizedString("onboarding.previous", "Previous"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.slotnrSubtleSurface(colorScheme))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isTrusted {
                    Button(action: { currentPage = 2 }) {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text(localizedString("onboarding.next", "Next"))
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.slotnrSubtleSurface(colorScheme))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(action: {
                        accessibilityManager.requestPermission()
                    }) {
                        Text(localizedString("onboarding.openSettings", "Open System Settings"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.slotnrBlue)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(localizedString("onboarding.openSettings.help", "Opens System Settings → Privacy & Security → Accessibility."))
                }
            }
        }
    }

    private var accessibilityDescription: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: isTrusted ? "checkmark.circle.fill" : "hand.raised")
                    .foregroundColor(isTrusted ? .green : .secondary)
                Text(localizedString(
                    "onboarding.accessibility.required",
                    "Accessibility access is required"
                ))
                .font(.system(size: 12, weight: .semibold))
            }

            VStack(alignment: .leading, spacing: 6) {
                onboardingBullet("onboarding.accessibility.snap", "Snap windows into layout zones")
                onboardingBullet("onboarding.accessibility.save", "Save and recall desktop layouts")
                onboardingBullet("onboarding.accessibility.move", "Move and resize windows across displays")
            }

            Text(localizedString(
                "onboarding.accessibility.path",
                "In System Settings, enable Slotnr under Privacy & Security → Accessibility."
            ))
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.slotnrSubtleSurface(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(isTrusted ? Color.green.opacity(0.35) : Color.slotnrBorder(colorScheme), lineWidth: 1)
        )
    }

    private func onboardingBullet(_ key: String, _ fallback: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Text("•")
                .foregroundColor(.secondary)
            Text(localizedString(key, fallback))
                .font(.system(size: 11.5))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var setupPage: some View {
        VStack(spacing: 12) {
            Text(localizedString("onboarding.setup.title", "Make Slotnr Yours"))
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(localizedString("onboarding.dragSnap", "Drag to snap"))
                            .font(.system(size: 12, weight: .semibold))
                        Text(localizedString("onboarding.dragSnap.description", "Snap windows by dragging while holding the activation keys."))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.dragSnappingEnabled)
                        .labelsHidden()
                        .toggleStyle(.checkbox)
                }

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(localizedString("onboarding.designer", "Custom layout Designer"))
                            .font(.system(size: 12, weight: .semibold))
                        Text(localizedString("onboarding.designer.description", "Enable the Designer to create and use custom snap layouts."))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $designerManager.designerEnabled)
                        .labelsHidden()
                        .toggleStyle(.checkbox)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.slotnrSubtleSurface(colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
            )

            if #available(macOS 15, *) {
                Button(action: {
                    windowManager.openSystemTilingSettings()
                }) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(localizedString("onboarding.macosTiling", "macOS window tiling"))
                                .font(.system(size: 12, weight: .semibold))
                            Text(localizedString("onboarding.macosTiling.description", "Open Desktop & Dock settings if you want to disable macOS tiling."))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 11))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.slotnrSubtleSurface(colorScheme))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            telemetryDisclosure

            pageIndicator

            HStack(spacing: 8) {
                Button(action: { currentPage = 1 }) {
                    Text(localizedString("onboarding.previous", "Previous"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.slotnrSubtleSurface(colorScheme))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button(action: onDismiss) {
                    Text(localizedString("onboarding.continue", "Continue"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.slotnrBlue)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    private var pageIndicator: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { page in
                Circle()
                    .fill(page == currentPage ? Color.slotnrBlue : Color.slotnrBorder(colorScheme))
                    .frame(width: 6, height: 6)
            }
        }
    }

    /// Compact privacy disclosure with a direct opt-out, shown alongside the
    /// accessibility request so first-time users understand telemetry is being
    /// collected and can turn it off without digging through Settings.
    private var telemetryDisclosure: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Text(localizedString("onboarding.privacy", "Privacy"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.primary)
                Spacer()
            }

            Text(localizedString("onboarding.privacy.description", "Slotnr sends anonymous usage data to Google Analytics to help us improve the app. No personal information is collected."))
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text(localizedString("onboarding.privacy.toggle", "Share anonymous usage data"))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(.primary)
                Spacer()
                Toggle("", isOn: Binding(
                    get: { settings.analyticsEnabled },
                    set: { newValue in
                        settings.analyticsEnabled = newValue
                        AppDelegate.shared?.setAnalyticsEnabled(newValue)
                    }
                ))
                .labelsHidden()
                .toggleStyle(.checkbox)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.slotnrSubtleSurface(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
        )
    }

}
