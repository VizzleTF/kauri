import SwiftUI

struct AboutSettingsView: View {
    @Environment(\.openURL)
    private var openURL
    @Environment(\.palette)
    private var palette

    var body: some View {
        SettingsPage(SettingsPane.about.title) {
            SettingsCard {
                SettingsBlock(top: 20, bottom: 20) {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 16) {
                            Image(nsImage: NSApp.applicationIconImage)
                                .resizable()
                                .frame(width: 64, height: 64)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: "Kauri Clip")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Color(nsColor: palette.text))
                                Text(verbatim: Bundle.main.appVersion.map { "\(String(localized: .Settings.version).withoutTrailingColon) \($0)" } ?? "")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color(nsColor: palette.text2))
                                    .textSelection(.enabled)
                            }
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            SettingsCaption(String(localized: .Settings.basedOn).withoutTrailingColon)
                            Text(.Settings.basedOnClipyDescription)
                                .font(.system(size: 12))
                                .foregroundStyle(Color(nsColor: palette.text2))
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        KauriButtonRow {
                            Button(.Settings.releases) {
                                openURL(URL(string: "https://github.com/VizzleTF/kauri/releases")!)
                            }
                            .buttonStyle(KauriButtonStyle(kind: .primary))
                            Button(.Settings.clipyOnGitHub) {
                                openURL(URL(string: "https://github.com/Clipy/Clipy")!)
                            }
                            .buttonStyle(KauriButtonStyle())
                        }
                        .padding(.top, 4)
                    }
                }
            }
        }
    }
}
