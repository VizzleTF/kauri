//
//  StringExtensions.swift
//
//  Clipy
//  GitHub: https://github.com/clipy
//  HP: https://clipy-app.com
//
//  Created by Shunsuke Furubayashi on 2026/07/05.
//
//  Copyright © 2015-2026 Clipy Project.
//

import AppKit
import Sharing

extension String {
    var trimmedMenuTitle: String {
        @Shared(.maximumMenuItemTitleLength) var maximumMenuItemTitleLength

        var title = trimmingCharacters(in: .whitespacesAndNewlines)
        let firstLineEnd = title.firstIndex(where: \.isNewline) ?? title.endIndex
        title = String(title[..<firstLineEnd])

        let shortenSymbol = "..."
        let maxMenuItemTitleLength = Swift.max(maximumMenuItemTitleLength, shortenSymbol.count)
        guard title.count > maxMenuItemTitleLength else {
            return title
        }
        return String(title.prefix(maxMenuItemTitleLength - shortenSymbol.count)) + shortenSymbol
    }
}

extension String {
    /// Fuzzy match for the menu search; nil when the text does not match, higher is closer.
    ///
    /// Every word of the query must occur in the text, as a substring or as a subsequence with
    /// small gaps ("dkcmp" finds "docker compose"). Same scoring as the Windows FuzzyMatch.
    func fuzzyMatchScore(_ query: String) -> Int? {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map(Array.init)
        guard !words.isEmpty else { return nil }
        let hay = Array(lowercased().prefix(10_000))
        var total = 0
        for word in words {
            guard let score = Self.fuzzyWordScore(word, in: hay) else { return nil }
            total += score
        }
        return total
    }

    private static func isWordStart(_ hay: [Character], _ index: Int) -> Bool {
        index == 0 || !(hay[index - 1].isLetter || hay[index - 1].isNumber)
    }

    private static func fuzzyWordScore(_ word: [Character], in hay: [Character]) -> Int? {
        let count = word.count
        if let start = firstRange(of: word, in: hay) {
            return 1000 + count * 10 + (isWordStart(hay, start) ? 200 : 0) - Swift.min(start, 500) / 5
        }
        // tightest window that holds the word as a subsequence: scan forward to complete a
        // match, then back from its end to its latest possible start
        var bestSpan = Int.max, bestStart = 0, from = 0
        while from < hay.count {
            var matched = 0, pos = from
            while pos < hay.count && matched < count {
                if hay[pos] == word[matched] { matched += 1 }
                pos += 1
            }
            if matched < count { break }
            let end = pos - 1
            var start = end, remaining = count - 1
            while true {
                if hay[start] == word[remaining] {
                    if remaining == 0 { break }
                    remaining -= 1
                }
                start -= 1
            }
            if end - start + 1 < bestSpan {
                bestSpan = end - start + 1
                bestStart = start
            }
            from = start + 1
        }
        guard bestSpan != Int.max, bestSpan <= count * 4 + 8 else { return nil }
        return 500 + count * 10 - (bestSpan - count) * 5 + (isWordStart(hay, bestStart) ? 50 : 0) - Swift.min(bestStart, 500) / 5
    }

    private static func firstRange(of word: [Character], in hay: [Character]) -> Int? {
        guard word.count <= hay.count else { return nil }
        for start in 0...(hay.count - word.count) where hay[start..<start + word.count].elementsEqual(word) {
            return start
        }
        return nil
    }
}
