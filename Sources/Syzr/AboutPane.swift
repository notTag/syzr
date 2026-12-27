import SwiftUI

struct AboutPane: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "macwindow")
                .font(.system(size: 34))
                .overlay {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 11, weight: .bold))
                        .offset(y: 3)
                }
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(RoundedRectangle(cornerRadius: 14).fill(.blue))
                .accessibilityHidden(true)
            Text("SYZR").font(.title).bold()
            Text(Self.versionText).foregroundStyle(.secondary).textSelection(.enabled)
            Text("SYZR moves and resizes the focused window with keyboard shortcuts, in steps you choose, from the menu bar.")
                .multilineTextAlignment(.center)
                .frame(width: 240)
                .padding(.top, 8)
            HStack(spacing: 6) {
                Link("Report an Issue", destination: Self.reportIssueURL)
                Text("·").foregroundStyle(.secondary).accessibilityHidden(true)
                Link(Self.supportEmail, destination: Self.supportMailURL)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private static let supportEmail = "support@eastendsystems.com"
    private static let supportMailURL = URL(string: "mailto:\(supportEmail)")!

    private static var reportIssueURL: URL {
        var newIssuePage = URLComponents(string: "https://github.com/notTag/syzr/issues/new")!
        newIssuePage.queryItems = [URLQueryItem(name: "body", value: issueBody)]
        return newIssuePage.url!
    }

    private static var issueBody: String {
        """
        SYZR: \(versionText)
        macOS: \(ProcessInfo.processInfo.operatingSystemVersionString)

        What happened:

        Steps to reproduce:

        """
    }

    private static var versionText: String {
        let info = Bundle.main.infoDictionary
        guard let version = info?["CFBundleShortVersionString"] as? String,
              let build = info?["CFBundleVersion"] as? String
        else { return "Development build" }
        return "Version \(version) (\(build))"
    }
}
