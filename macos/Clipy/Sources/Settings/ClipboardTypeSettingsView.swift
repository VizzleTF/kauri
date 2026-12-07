import Sharing
import SwiftUI

struct ClipboardTypeSettingsView: View {
    @Shared(.pasteboardTypeSettings) private var pasteboardTypeSettings
    @Shared(.ignoresConcealedPasteboardTypes) private var ignoresConcealedPasteboardTypes
    @Shared(.ignoresUniversalClipboard) private var ignoresUniversalClipboard

    var body: some View {
        SettingsPage(SettingsPane.clipboardType.title) {
            SettingsCard(.Settings.saveToHistory) {
                SettingsToggle(.Settings.plainText, isOn: Binding($pasteboardTypeSettings[.string]))
                SettingsToggle(.Settings.richTextFormatRtf, isOn: Binding($pasteboardTypeSettings[.rtf]))
                SettingsToggle(.Settings.richTextFormatDirectoryRtfd, isOn: Binding($pasteboardTypeSettings[.rtfd]))
                SettingsToggle(.Settings.pdf, isOn: Binding($pasteboardTypeSettings[.pdf]))
                SettingsToggle(.Settings.files, isOn: Binding($pasteboardTypeSettings[.filenames]))
                SettingsToggle(.Settings.url, isOn: Binding($pasteboardTypeSettings[.url]))
                SettingsToggle(.Settings.images, isOn: Binding($pasteboardTypeSettings[.tiff]))
                SettingsToggle(.Settings.html, isOn: Binding($pasteboardTypeSettings[.html]))
            }

            SettingsCard {
                SettingsToggle(
                    .Settings.doNotSaveContentMarkedAsConfidentialToHistory,
                    detail: .Settings.someAppsSuchAsPasswordManagersMarkSensitiveContentAsConfidential,
                    isOn: Binding($ignoresConcealedPasteboardTypes)
                )
                SettingsToggle(
                    .Settings.doNotSaveUniversalClipboardContentToHistory,
                    detail: .Settings.contentCopiedOnOtherAppleDevicesWillNotBeSavedToHistory,
                    isOn: Binding($ignoresUniversalClipboard)
                )
            }
        }
    }
}
