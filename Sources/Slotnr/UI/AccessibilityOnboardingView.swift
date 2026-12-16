import SwiftUI

/// Onboarding popup shown on every launch while macOS hasn't trusted Slotnr
/// yet, so users know why window snapping is unavailable and where to enable
/// the Accessibility permission. It can be closed at any time to skip it;
/// it returns on the next launch until access is granted.
public struct AccessibilityOnboardingView: View {
    @ObservedObject private var accessibilityManager = AccessibilityManager.shared
    /// Invoked when the popup should close, either because the user skipped
    /// it or access was granted while the popup was open.
    private let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    public init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }

    private var isTrusted: Bool { accessibilityManager.isTrusted }

    public var body: some View {
        VStack(spacing: 12) {
            SlotnrLogoMark(size: 52)
                .padding(.top, 20)

            Text("Enable Accessibility to Get Started")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            Text("Slotnr needs Accessibility access to snap, save, and recall window layouts.")
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: {
                accessibilityManager.requestPermission()
            }) {
                Text("Open System Settings")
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
            .help("Opens System Settings → Privacy & Security → Accessibility.")

            Button(action: onDismiss) {
                Text("Skip for Now")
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

}
