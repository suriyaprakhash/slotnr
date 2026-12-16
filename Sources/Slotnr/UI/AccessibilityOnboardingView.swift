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
        VStack(spacing: 0) {
            Spacer(minLength: 28)

            ZStack {
                Circle()
                    .fill(Color.slotnrBlue.opacity(colorScheme == .dark ? 0.18 : 0.12))
                    .frame(width: 72, height: 72)
                Image(systemName: "figure.arms.open")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundColor(.slotnrBlue)
            }

            Text("Enable Accessibility to Get Started")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                .padding(.top, 14)

            Text("Slotnr arranges other apps' windows, so macOS asks for Accessibility access before it can snap, save, or recall layouts. Grant it once and everything unlocks.")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
                .padding(.horizontal, 8)

            VStack(alignment: .leading, spacing: 10) {
                onboardingStep(number: 1, text: "Open the Accessibility settings below.")
                onboardingStep(number: 2, text: "Find Slotnr in the list and turn it on.")
                onboardingStep(number: 3, text: "Return to Slotnr — your layouts are ready to use.")
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.slotnrSubtleSurface(colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
            )
            .padding(.top, 16)

            Button(action: {
                accessibilityManager.requestPermission()
            }) {
                Text("Open System Settings")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.slotnrBlue)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Opens System Settings → Privacy & Security → Accessibility.")
            .padding(.top, 16)

            Button(action: onDismiss) {
                Text("Skip for Now")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.slotnrSubtleSurface(colorScheme))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 8)

            Spacer(minLength: 24)
        }
        .padding(.horizontal, 22)
        .frame(width: 420)
        .frame(minHeight: 480)
        .onChange(of: isTrusted) { granted in
            if granted {
                onDismiss()
            }
        }
    }

    private func onboardingStep(number: Int, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundColor(.slotnrBlue)
                .frame(width: 20, height: 20)
                .background(
                    Circle()
                        .fill(Color.slotnrBlue.opacity(colorScheme == .dark ? 0.18 : 0.12))
                )
            Text(text)
                .font(.system(size: 12))
                .foregroundColor(.primary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
