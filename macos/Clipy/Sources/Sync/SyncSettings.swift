//
//  SyncSettings.swift
//
//  The settings that sync between devices (docs/sync.md §4.2, kind
//  `settings`): one record, one field per setting, each with its own HLC.
//

import Foundation

enum SyncSettings {
    /// The one settings record of a chain has this local ID.
    static let localID = "settings"

    struct Entry {
        let field: String
        let key: AppStorageKeys
        let defaultValue: JSONValue
    }

    /// Field names are shared with the Windows client. Shortcuts, excluded
    /// apps, paste permissions and other per-device settings never sync.
    static let entries: [Entry] = [
        .init(field: "maximumHistoryCount", key: .maxHistorySize, defaultValue: .int(30)),
        .init(field: "inlineMenuItemLimit", key: .numberOfItemsPlaceInline, defaultValue: .int(0)),
        .init(field: "folderMenuItemLimit", key: .numberOfItemsPlaceInsideFolder, defaultValue: .int(10)),
        .init(field: "maximumMenuItemTitleLength", key: .maxMenuItemTitleLength, defaultValue: .int(20)),
        .init(field: "marksMenuItemsWithNumbers", key: .menuItemsAreMarkedWithNumbers, defaultValue: .bool(true)),
        .init(field: "startsMenuItemTitlesAtZero", key: .menuItemsTitleStartWithZero, defaultValue: .bool(false)),
        .init(field: "addsNumericKeyEquivalents", key: .addNumericKeyEquivalents, defaultValue: .bool(false)),
        .init(field: "showsSnippetsAboveHistory", key: .showsSnippetsAboveHistory, defaultValue: .bool(false)),
        .init(field: "showsIconsInMenu", key: .showIconInTheMenu, defaultValue: .bool(true)),
        .init(field: "showsToolTipsOnMenuItems", key: .showToolTipOnMenuItem, defaultValue: .bool(true)),
        .init(field: "maximumToolTipLength", key: .maxLengthOfToolTip, defaultValue: .int(200)),
        .init(field: "showsImagesInMenu", key: .showImageInTheMenu, defaultValue: .bool(true)),
        .init(field: "thumbnailWidth", key: .thumbnailWidth, defaultValue: .int(100)),
        .init(field: "thumbnailHeight", key: .thumbnailHeight, defaultValue: .int(32)),
        .init(field: "showsColorPreviewInMenu", key: .showColorPreviewInTheMenu, defaultValue: .bool(true)),
        .init(field: "showsClearHistoryMenuItem", key: .addClearHistoryMenuItem, defaultValue: .bool(true)),
        .init(field: "showsClearHistoryAlert", key: .showAlertBeforeClearHistory, defaultValue: .bool(true)),
        .init(field: "reordersClipsAfterPasting", key: .reorderClipsAfterPasting, defaultValue: .bool(true)),
        .init(field: "allowsDuplicateHistory", key: .copySameHistory, defaultValue: .bool(true)),
        .init(field: "overwritesDuplicateHistory", key: .overwriteSameHistory, defaultValue: .bool(true))
    ]

    /// The sync.json switch for clipboard history, synced like a setting.
    static let historyField = "syncsHistory"

    static func value(of entry: Entry, in defaults: UserDefaults) -> JSONValue {
        guard defaults.object(forKey: entry.key.rawValue) != nil else { return entry.defaultValue }
        switch entry.defaultValue {
        case .bool: return .bool(defaults.bool(forKey: entry.key.rawValue))
        default: return .int(Int64(defaults.integer(forKey: entry.key.rawValue)))
        }
    }

    /// Writes a remote value if it has the type of the setting.
    static func apply(_ value: JSONValue, to entry: Entry, in defaults: UserDefaults) {
        switch (entry.defaultValue, value) {
        case let (.bool, .bool(flag)):
            if defaults.object(forKey: entry.key.rawValue) == nil || defaults.bool(forKey: entry.key.rawValue) != flag {
                defaults.set(flag, forKey: entry.key.rawValue)
            }
        case let (.int, .int(number)) where number >= 0 && number <= Int64(Int32.max):
            if defaults.object(forKey: entry.key.rawValue) == nil || defaults.integer(forKey: entry.key.rawValue) != Int(number) {
                defaults.set(Int(number), forKey: entry.key.rawValue)
            }
        default:
            break
        }
    }

    /// The value to record for a local setting, or nil if the record already
    /// has it. A default value never overrides a field that is not there yet,
    /// so a device that joins with untouched settings takes the others'.
    static func change(local: JSONValue, recorded: JSONValue?, defaultValue: JSONValue) -> JSONValue? {
        if let recorded { return recorded == local ? nil : local }
        return local == defaultValue ? nil : local
    }
}
