//
//  StringExtensionsTests.swift
//
//  Clipy
//  GitHub: https://github.com/clipy
//  HP: https://clipy-app.com
//
//  Created by Shunsuke Furubayashi on 2026/07/05.
//
//  Copyright © 2015-2026 Clipy Project.
//

import Dependencies
import Sharing
import Testing
@testable import Clipy

@Suite(.dependencies)
struct StringExtensionsTests {
    @Test
    func trimmedMenuTitleUsesFirstTrimmedLine() {
        @Shared(.maximumMenuItemTitleLength) var maximumMenuItemTitleLength = 20

        #expect("  First line\nSecond line  ".trimmedMenuTitle == "First line")
    }

    @Test
    func trimmedMenuTitleShortensLongTitles() {
        @Shared(.maximumMenuItemTitleLength) var maximumMenuItemTitleLength = 8

        #expect("Clipboard title".trimmedMenuTitle == "Clipb...")
    }

    @Test(arguments: [0, 1, 2, 3])
    func trimmedMenuTitleShortensToSymbolWhenMaxLengthIsThreeOrLess(maxLength: Int) {
        @Shared(.maximumMenuItemTitleLength) var maximumMenuItemTitleLength = maxLength

        #expect("Clipboard title".trimmedMenuTitle == "...")
    }

    @Test
    func fuzzyMatchFindsSubstringsAndTightSubsequences() {
        #expect("second clip".fuzzyMatchScore("scnd") != nil)
        #expect("docker compose up".fuzzyMatchScore("dkr cmp") != nil)
        #expect("Привет, мир".fuzzyMatchScore("МИР") != nil)
        #expect("first clip".fuzzyMatchScore("scnd") == nil)
        #expect(("s" + String(repeating: "x", count: 30) + "cnd").fuzzyMatchScore("scnd") == nil)
        #expect("anything".fuzzyMatchScore("  ") == nil)
    }

    @Test
    func fuzzyMatchRanksSubstringsAndWordStartsHigher() throws {
        let substring = try #require("my second clip".fuzzyMatchScore("second"))
        let subsequence = try #require("s-e-c-o-n-d".fuzzyMatchScore("second"))
        let wordStart = try #require("clip".fuzzyMatchScore("cl"))
        let inside = try #require("uncle".fuzzyMatchScore("cl"))
        #expect(substring > subsequence)
        #expect(wordStart > inside)
    }
}
