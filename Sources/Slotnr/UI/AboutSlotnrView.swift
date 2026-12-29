import SwiftUI

public struct AboutSlotnrView: View {
    @ObservedObject private var localizationManager = LocalizationManager.shared
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? localizationManager.localizedString("about.unknown", default: "Unknown")
    }
    
    private var appBuildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? localizationManager.localizedString("about.unknown", default: "Unknown")
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            SlotnrLogoMark(size: 56)
                .padding(.bottom, 14)
            
            Text(localizationManager.localizedString("about.appName", default: "Slotnr"))
                .font(.system(size: 20, weight: .semibold))
            
            Text(localizationManager.localizedString("about.version.format", default: "Version %@", appVersion))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .padding(.top, 4)
            
            Text(localizationManager.localizedString("about.build.format", default: "Build %@", appBuildNumber))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
            
            Text(localizationManager.localizedString("about.copyright", default: "© 2026 Suriya Prakhash Deenadayalan. All rights reserved."))
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)
                .padding(.top, 12)
            
            Link(destination: URL(string: "https://raw.githubusercontent.com/suriyaprakhash/slotnr/refs/heads/main/LICENSE")!) {
                Text(localizationManager.localizedString("about.license", default: "License and Open Source Notices"))
                    .font(.system(size: 11.5, weight: .medium))
            }
            .padding(.top, 6)
            
            Spacer()
            
            HStack {
                Spacer()
                Button(localizationManager.localizedString("about.close", default: "Close")) {
                    NSApp.keyWindow?.close()
                }
                .keyboardShortcut(.defaultAction)
                .controlSize(.regular)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }
        .frame(width: 320, height: 296)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
