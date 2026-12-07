import Sharing
import SwiftUI

struct GeneralSettingsView: View {
    @Shared(.isLaunchAtLogin)
    private var isLaunchAtLogin
    @Shared(.pastesAutomatically)
    private var pastesAutomatically
    @Shared(.maximumHistoryCount)
    private var maximumHistoryCount
    @Shared(.reordersClipsAfterPasting)
    private var reordersClipsAfterPasting
    @Shared(.clearsHistoryOnQuit)
    private var clearsHistoryOnQuit
    @Shared(.clearsHistoryPeriodically)
    private var clearsHistoryPeriodically
    @Shared(.historyClearInterval)
    private var historyClearInterval
    @Shared(.statusItemDisplayMode)
    private var statusItemDisplayMode

    var body: some View {
        SettingsPage(SettingsPane.general.title) {
            SettingsCard(.Settings.behavior) {
                SettingsToggle(.Settings.launchOnLogin, isOn: Binding($isLaunchAtLogin))
                SettingsToggle(.Settings.pasteAutomaticallyAfterSelection, isOn: Binding($pastesAutomatically))
                SettingsRow(.Settings.menuBarIcon) {
                    SettingsPopUp(
                        selection: Binding($statusItemDisplayMode),
                        options: [
                            .init(value: 1, title: String(localized: .Settings.standard), image: NSImage(resource: .statusbarMenuBlack)),
                            .init(value: 2, title: String(localized: .Settings.reversed), image: NSImage(resource: .statusbarMenuWhite)),
                            .init(value: 0, title: String(localized: .Settings.hidden))
                        ]
                    )
                }
            }

            SettingsCard(.Settings.history) {
                SettingsRow(.Settings.historyLimit) {
                    SettingsNumberField(value: Binding($maximumHistoryCount), in: 1...1000)
                }
                SettingsRow(.Settings.sortHistoryBy) {
                    SettingsPopUp(
                        selection: Binding($reordersClipsAfterPasting),
                        options: [
                            .init(value: false, title: String(localized: .Settings.dateCreated)),
                            .init(value: true, title: String(localized: .Settings.lastUsed))
                        ]
                    )
                }
            }

            SettingsCard(.Settings.automaticHistoryDeletion, note: .Settings.historyClearIntervalDescription) {
                SettingsToggle(.Settings.clearHistoryWhenClipyQuits, isOn: Binding($clearsHistoryOnQuit))
                SettingsToggle(.Settings.clearHistoryPeriodically, isOn: Binding($clearsHistoryPeriodically))
                SettingsRow(.Settings.interval) {
                    SettingsPopUp(
                        selection: Binding($historyClearInterval),
                        options: HistoryClearInterval.allCases.map { .init(value: $0, title: String(localized: $0.title)) }
                    )
                }
                .dependent(on: clearsHistoryPeriodically)
            }
        }
    }
}
