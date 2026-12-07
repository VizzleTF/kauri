import Dependencies
import KeyHolder
import Magnet
import Sharing
import SwiftUI

struct ShortcutSettingsView: View {
    @Dependency(\.hotKeyService)
    private var hotKeyService

    @Shared(.mainKeyCombo)
    private var mainKeyCombo
    @Shared(.historyKeyCombo)
    private var historyKeyCombo
    @Shared(.snippetKeyCombo)
    private var snippetKeyCombo
    @Shared(.editSnippetsKeyCombo)
    private var editSnippetsKeyCombo
    @Shared(.clearHistoryKeyCombo)
    private var clearHistoryKeyCombo
    @Shared(.settingsKeyCombo)
    private var settingsKeyCombo

    var body: some View {
        SettingsPage(SettingsPane.shortcuts.title) {
            SettingsCard {
                SettingsRow(.Settings.mainMenu) {
                    recorder(mainKeyCombo) { hotKeyService.change(with: .main, keyCombo: $0) }
                }
                SettingsRow(.Settings.history) {
                    recorder(historyKeyCombo) { hotKeyService.change(with: .history, keyCombo: $0) }
                }
                SettingsRow(.Settings.snippets) {
                    recorder(snippetKeyCombo) { hotKeyService.change(with: .snippet, keyCombo: $0) }
                }
            }

            SettingsCard(note: .Settings.toKeepSettingsAccessibleEvenIfYouCannotOpenTheMenuThisShortcutCanBeChangedButCannotBeRemoved) {
                SettingsRow(.Settings.clearHistory) {
                    recorder(clearHistoryKeyCombo) { hotKeyService.changeClearHistoryKeyCombo($0) }
                }
                SettingsRow(.Settings.editSnippets) {
                    recorder(editSnippetsKeyCombo) { hotKeyService.changeEditSnippetsKeyCombo($0) }
                }
                SettingsRow(.Settings.openSettings) {
                    recorder(settingsKeyCombo, clearButtonMode: .never) { hotKeyService.changeSettingsKeyCombo($0) }
                }
            }
        }
    }

    private func recorder(
        _ keyCombo: KeyCombo?,
        clearButtonMode: RecordView.ClearButtonMode = .whenRecorded,
        didChange: @escaping (KeyCombo?) -> Void
    ) -> some View {
        ShortcutRecorder(keyCombo: keyCombo, clearButtonMode: clearButtonMode, didChange: didChange)
            .frame(width: 240, height: 32)
    }
}
