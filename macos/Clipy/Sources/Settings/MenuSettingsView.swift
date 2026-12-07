import Sharing
import SwiftUI

struct MenuSettingsView: View {
    @Shared(.inlineMenuItemLimit)
    private var inlineMenuItemLimit
    @Shared(.folderMenuItemLimit)
    private var folderMenuItemLimit
    @Shared(.maximumMenuItemTitleLength)
    private var maximumMenuItemTitleLength
    @Shared(.allowsDuplicateHistory)
    private var allowsDuplicateHistory
    @Shared(.overwritesDuplicateHistory)
    private var overwritesDuplicateHistory
    @Shared(.showsIconsInMenu)
    private var showsIconsInMenu
    @Shared(.marksMenuItemsWithNumbers)
    private var marksMenuItemsWithNumbers
    @Shared(.startsMenuItemTitlesAtZero)
    private var startsMenuItemTitlesAtZero
    @Shared(.addsNumericKeyEquivalents)
    private var addsNumericKeyEquivalents
    @Shared(.showsSnippetsAboveHistory)
    private var showsSnippetsAboveHistory
    @Shared(.showsClearHistoryMenuItem)
    private var showsClearHistoryMenuItem
    @Shared(.showsClearHistoryAlert)
    private var showsClearHistoryAlert
    @Shared(.showsToolTipsOnMenuItems)
    private var showsToolTipsOnMenuItems
    @Shared(.maximumToolTipLength)
    private var maximumToolTipLength
    @Shared(.showsImagesInMenu)
    private var showsImagesInMenu
    @Shared(.thumbnailWidth)
    private var thumbnailWidth
    @Shared(.thumbnailHeight)
    private var thumbnailHeight
    @Shared(.showsColorPreviewInMenu)
    private var showsColorPreviewInMenu

    var body: some View {
        SettingsPage(SettingsPane.menu.title) {
            SettingsCard(note: .Settings.additionalHistoryIsGroupedIntoFoldersSetTo0ToGroupAllHistoryIntoFolders) {
                SettingsRow(.Settings.historyItemsShownAtTheTopLevel) {
                    SettingsNumberField(value: Binding($inlineMenuItemLimit), in: 0...100)
                }
                SettingsRow(.Settings.itemsPerFolder) {
                    SettingsNumberField(value: Binding($folderMenuItemLimit), in: 1...100)
                }
                SettingsRow(.Settings.maximumDisplayedTextLength) {
                    SettingsNumberField(value: Binding($maximumMenuItemTitleLength), in: 1...1000, unit: .Settings.characters)
                }
            }

            SettingsCard(.Settings.clipboardHistory) {
                SettingsToggle(.Settings.saveDuplicateClipboardContent, isOn: Binding($allowsDuplicateHistory))
                SettingsToggle(.Settings.replaceThePreviousEntry, isOn: Binding($overwritesDuplicateHistory))
                    .dependent(on: allowsDuplicateHistory)
            }

            SettingsCard(.Settings.menuItems) {
                SettingsToggle(.Settings.showIconsInMenuItems, isOn: Binding($showsIconsInMenu))
                SettingsToggle(.Settings.markMenuItemsWithNumbers, isOn: Binding($marksMenuItemsWithNumbers))
                SettingsToggle(.Settings.startNumberingAt0, isOn: Binding($startsMenuItemTitlesAtZero))
                    .dependent(on: marksMenuItemsWithNumbers)
                SettingsToggle(.Settings.useNumberKeysAsShortcuts, isOn: Binding($addsNumericKeyEquivalents))
                SettingsToggle(.Settings.showSnippetsAboveHistory, isOn: Binding($showsSnippetsAboveHistory))
            }

            SettingsCard(.Settings.clearHistory) {
                SettingsToggle(.Settings.addAMenuItemToClearClipboardHistory, isOn: Binding($showsClearHistoryMenuItem))
                SettingsToggle(.Settings.showAWarningBeforeClearingHistory, isOn: Binding($showsClearHistoryAlert))
                    .dependent(on: showsClearHistoryMenuItem)
            }

            SettingsCard(.Settings.tooltips) {
                SettingsToggle(.Settings.showTooltipsOnMenuItems, isOn: Binding($showsToolTipsOnMenuItems))
                SettingsRow(.Settings.maximumCharacters) {
                    SettingsNumberField(value: Binding($maximumToolTipLength), in: 1...10000, unit: .Settings.characters)
                }
                .dependent(on: showsToolTipsOnMenuItems)
            }

            SettingsCard(.Settings.previews) {
                SettingsToggle(.Settings.showImages, isOn: Binding($showsImagesInMenu)) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        SettingsNumberField(value: Binding($thumbnailWidth), in: 1...512, unit: .Settings.px, caption: .Settings.width)
                        SettingsNumberField(value: Binding($thumbnailHeight), in: 1...512, unit: .Settings.px, caption: .Settings.height)
                    }
                }
                SettingsToggle(.Settings.showColorCodePreview, isOn: Binding($showsColorPreviewInMenu))
            }
        }
    }
}
