import SwiftUI

/// Onboarding popup shown on every launch while macOS hasn't trusted Slotnr
/// yet, so users know why window snapping is unavailable and where to enable
/// the Accessibility permission. It can be closed at any time to skip it;
/// it returns on the next launch until access is granted.
public struct AccessibilityOnboardingView: View {
    @ObservedObject private var accessibilityManager = AccessibilityManager.shared
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var localizationManager = LocalizationManager.shared
    /// Invoked when the popup should close, either because the user skipped
    /// it or access was granted while the popup was open.
    private let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    public init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }

    private var isTrusted: Bool { accessibilityManager.isTrusted }

    private func localizedString(_ key: String, _ fallback: String) -> String {
        localizationManager.localizedString(key, default: fallback)
    }

    public var body: some View {
        VStack(spacing: 12) {
            SlotnrLogoMark(size: 52)
                .padding(.top, 20)

            Text(localizedString("onboarding.title", "Enable Accessibility to Get Started"))
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            Text(localizedString("onboarding.description", "Slotnr needs Accessibility access to snap, save, and recall window layouts. Enable it in System Settings → Privacy & Security → System & App Protection Override (on earlier macOS versions this is listed under Device Control and Data Access)."))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: {
                accessibilityManager.requestPermission()
            }) {
                Text(localizedString("onboarding.openSettings", "Open System Settings"))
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
            .help(localizedString("onboarding.openSettings.help", "Opens System Settings → Privacy & Security → System & App Protection Override (on earlier macOS versions this is listed under Device Control and Data Access)."))

            Button(action: onDismiss) {
                Text(localizedString("onboarding.skip", "Skip for Now"))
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

            telemetryDisclosure
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 16)
        .frame(width: 380)
        .onChange(of: isTrusted) { granted in
            if granted {
                onDismiss()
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
