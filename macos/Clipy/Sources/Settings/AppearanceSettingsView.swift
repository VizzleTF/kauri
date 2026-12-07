import Sharing
import SwiftUI

struct AppearanceSettingsView: View {
    @Shared(.appLook)
    private var look

    var body: some View {
        SettingsPage(SettingsPane.appearance.title, lead: String(localized: .Settings.appearanceDescription)) {
            SettingsCard(.Settings.theme, note: .Settings.lookDescription) {
                SettingsRow(.Settings.look) {
                    KauriSegmented(
                        selection: Binding($look),
                        options: [
                            (.ledger, String(localized: .Settings.ledgerGlass)),
                            (.onyx, String(localized: .Settings.onyx))
                        ]
                    )
                }
            }
        }
    }
}
