import Sharing
import SwiftUI

struct BetaSettingsView: View {
    @Shared(.pastesPlainTextWithModifier)
    private var pastesPlainTextWithModifier
    @Shared(.plainTextPasteModifier)
    private var plainTextPasteModifier
    @Shared(.deletesHistoryWithModifier)
    private var deletesHistoryWithModifier
    @Shared(.historyDeletionModifier)
    private var historyDeletionModifier
    @Shared(.pastesAndDeletesHistoryWithModifier)
    private var pastesAndDeletesHistoryWithModifier
    @Shared(.pasteAndDeleteHistoryModifier)
    private var pasteAndDeleteHistoryModifier
    @Shared(.observesScreenshots)
    private var observesScreenshots

    var body: some View {
        SettingsPage(
            SettingsPane.beta.title,
            lead: String(localized: .Settings.betaFeatureSettingsMayNotBePreservedAfterAnUpdate)
        ) {
            SettingsCard(.Settings.modifierKeyActions, note: .Settings.holdTheSelectedKeyWhileChoosingAHistoryItemToPerformTheAction) {
                SettingsToggle(.Settings.pasteAsPlainText, isOn: Binding($pastesPlainTextWithModifier)) {
                    modifierKeyPicker(selection: Binding($plainTextPasteModifier))
                }
                SettingsToggle(.Settings.deleteFromHistory, isOn: Binding($deletesHistoryWithModifier)) {
                    modifierKeyPicker(selection: Binding($historyDeletionModifier))
                }
                SettingsToggle(.Settings.pasteAndDeleteFromHistory, isOn: Binding($pastesAndDeletesHistoryWithModifier)) {
                    modifierKeyPicker(selection: Binding($pasteAndDeleteHistoryModifier))
                }
            }

            SettingsCard(.Settings.screenshot) {
                SettingsToggle(.Settings.saveScreenshotsInHistory, isOn: Binding($observesScreenshots))
            }
        }
    }

    private func modifierKeyPicker(selection: Binding<Int>) -> some View {
        SettingsPopUp(
            selection: selection,
            options: [
                .init(value: 0, title: String(localized: .Settings.command)),
                .init(value: 1, title: String(localized: .Settings.shift)),
                .init(value: 2, title: String(localized: .Settings.control)),
                .init(value: 3, title: String(localized: .Settings.option))
            ]
        )
    }
}
