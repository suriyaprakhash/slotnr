import SwiftUI

public struct AboutSlotnrView: View {
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }
    
    private var appBuildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            SlotnrLogoMark(size: 56)
                .padding(.bottom, 14)
            
            Text("Slotnr")
                .font(.system(size: 20, weight: .semibold))
            
            Text("Version \(appVersion)")
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .padding(.top, 4)
            
            Text("Build \(appBuildNumber)")
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
            
            Text("© 2026 Suriya Prakhash Deenadayalan. All rights reserved.")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)
                .padding(.top, 12)
            
            Link(destination: URL(string: "https://raw.githubusercontent.com/suriyaprakhash/slotnr/refs/heads/main/LICENSE")!) {
                Text("License and Open Source Notices")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .padding(.top, 6)
            
            Spacer()
            
            HStack {
                Spacer()
                Button("Close") {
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
