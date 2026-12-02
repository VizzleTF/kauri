//
//  SyncSettingsTests.swift
//

import Foundation
import Testing
@testable import Clipy

struct SyncSettingsTests {
    @Test func recordsOnlyRealChanges() {
        #expect(SyncSettings.change(local: .int(30), recorded: nil, defaultValue: .int(30)) == nil)
        #expect(SyncSettings.change(local: .int(50), recorded: nil, defaultValue: .int(30)) == .int(50))
        #expect(SyncSettings.change(local: .int(30), recorded: .int(50), defaultValue: .int(30)) == .int(30))
        #expect(SyncSettings.change(local: .int(50), recorded: .int(50), defaultValue: .int(30)) == nil)
    }

    @Test func appliesOnlyValuesOfTheRightType() throws {
        let defaults = try #require(UserDefaults(suiteName: "SyncSettingsTests"))
        defer { defaults.removePersistentDomain(forName: "SyncSettingsTests") }
        let count = try #require(SyncSettings.entries.first { $0.field == "maximumHistoryCount" })
        #expect(SyncSettings.value(of: count, in: defaults) == .int(30))
        SyncSettings.apply(.string("x"), to: count, in: defaults)
        SyncSettings.apply(.int(-1), to: count, in: defaults)
        #expect(defaults.object(forKey: count.key.rawValue) == nil)
        SyncSettings.apply(.int(75), to: count, in: defaults)
        #expect(SyncSettings.value(of: count, in: defaults) == .int(75))
    }

    @Test func fieldNamesAreUnique() {
        #expect(Set(SyncSettings.entries.map(\.field)).count == SyncSettings.entries.count)
    }
}
