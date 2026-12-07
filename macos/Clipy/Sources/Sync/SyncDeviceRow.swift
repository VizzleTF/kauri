//
//  SyncDeviceRow.swift
//
//  One device in the Sync pane's device card.
//

import SwiftUI

struct SyncDeviceRow: View {
    let device: KauriSync.DeviceRow
    let remove: () -> Void

    @Environment(\.palette)
    private var palette

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: device.isThisDevice ? "laptopcomputer" : "desktopcomputer")
                .foregroundStyle(Color(nsColor: palette.text2))
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(verbatim: device.name)
                .font(.system(size: 14))
                .foregroundStyle(Color(nsColor: palette.text))
            if device.isThisDevice {
                Text(.Settings.thisMac)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(nsColor: palette.text2))
            }
            if !device.isPostQuantum {
                Text(.Settings.notPostQuantum)
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
            }
            Spacer(minLength: 0)
            if !device.isThisDevice {
                Button(.Settings.removeDeviceButton, action: remove)
                    .buttonStyle(KauriButtonStyle(kind: .destructive, small: true))
            }
        }
        .padding(.horizontal, SettingsMetrics.rowInset)
        .frame(minHeight: 52)
    }
}
