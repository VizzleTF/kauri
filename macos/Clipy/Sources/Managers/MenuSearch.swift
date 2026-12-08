//
//  MenuSearch.swift
//
//  Kauri
//

import Carbon
import Cocoa

/// A history clip or snippet: the menu search matches its full content.
final class SearchableMenuItem: NSMenuItem {
    var plainTitle = ""
    var searchText = ""
}

/// Typing in an open hot-key menu fuzzy-searches its clips and snippets.
///
/// Menu tracking never hands keys to NSEvent monitors, so a Carbon handler on the event
/// dispatcher sees raw key downs before the menu does. It takes text, Backspace and, while
/// searching, Escape; arrows, Return and the rest stay with the menu.
final class MenuSearch {
    private static let maxResults = 50
    private let menu: NSMenu
    private let originalItems: [NSMenuItem]
    private let searchable: [SearchableMenuItem]
    private let keyEquivalents: Set<String>
    private var query = ""
    private var handler: EventHandlerRef?

    init(menu: NSMenu) {
        self.menu = menu
        originalItems = menu.items
        searchable = Self.collect(menu.items)
        keyEquivalents = Set(searchable.map(\.keyEquivalent).filter { !$0.isEmpty })
    }

    private static func collect(_ items: [NSMenuItem]) -> [SearchableMenuItem] {
        items.flatMap { item -> [SearchableMenuItem] in
            if let submenu = item.submenu { return collect(submenu.items) }
            return (item as? SearchableMenuItem).map { [$0] } ?? []
        }
    }

    func start() {
        guard !searchable.isEmpty else { return }
        var specs = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventRawKeyDown)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventRawKeyRepeat))
        ]
        let status = InstallEventHandler(GetEventDispatcherTarget(), { _, eventRef, userData in
            guard let eventRef, let userData else { return OSStatus(eventNotHandledErr) }
            let search = Unmanaged<MenuSearch>.fromOpaque(userData).takeUnretainedValue()
            return search.handle(eventRef) ? noErr : OSStatus(eventNotHandledErr)
        }, specs.count, &specs, Unmanaged.passUnretained(self).toOpaque(), &handler)
        if status != noErr { handler = nil }
    }

    func stop() {
        if let handler { RemoveEventHandler(handler) }
        handler = nil
        if !query.isEmpty {
            query = ""
            show(originalItems)
        }
    }

    private func handle(_ eventRef: EventRef) -> Bool {
        guard let event = NSEvent(eventRef: UnsafeRawPointer(eventRef)) else { return false }
        if !event.modifierFlags.isDisjoint(with: [.command, .control]) { return false }
        switch Int(event.keyCode) {
        case kVK_Delete:
            guard !query.isEmpty else { return false }
            query.removeLast()
            update()
            return true
        case kVK_Escape:
            guard !query.isEmpty else { return false }
            query = ""
            update()
            return true
        default:
            break
        }
        // arrows and function keys are private-use characters, Return and Tab are controls
        guard let text = event.characters, !text.isEmpty,
              text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) && !(0xF700...0xF8FF).contains($0.value) })
        else { return false }
        // before a search starts, a digit still picks its numbered clip and space stays the menu's
        if query.isEmpty && (keyEquivalents.contains(text) || text.allSatisfy(\.isWhitespace)) { return false }
        query += text
        update()
        return true
    }

    private func update() {
        guard !query.isEmpty else {
            show(originalItems)
            return
        }
        // searchable is in menu order (newest clip first), so a stable sort keeps recency on ties
        var scored: [(item: SearchableMenuItem, score: Int)] = []
        for item in searchable {
            if let score = item.searchText.fuzzyMatchScore(query) {
                scored.append((item: item, score: score))
            }
        }
        let matches = stableSortedByScore(scored).prefix(Self.maxResults)
        let header = NSMenuItem(title: String(localized: "Search: \(query)"), action: nil, keyEquivalent: "")
        header.isEnabled = false
        var items = [header]
        if matches.isEmpty {
            let empty = NSMenuItem(title: String(localized: "No matches"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            items.append(empty)
        }
        items += matches.map { match -> NSMenuItem in
            let item = NSMenuItem(title: match.item.plainTitle, action: match.item.action, keyEquivalent: "")
            item.target = match.item.target
            item.representedObject = match.item.representedObject
            item.toolTip = match.item.toolTip
            item.image = match.item.image
            return item
        }
        show(items)
        if items.count > 1 { menu.highlightIfPossible(items[1]) }
    }

    private func stableSortedByScore(_ scored: [(item: SearchableMenuItem, score: Int)]) -> [(item: SearchableMenuItem, score: Int)] {
        let order = scored.indices.sorted { lhs, rhs in
            scored[lhs].score != scored[rhs].score ? scored[lhs].score > scored[rhs].score : lhs < rhs
        }
        return order.map { scored[$0] }
    }

    private func show(_ items: [NSMenuItem]) {
        menu.removeAllItems()
        items.forEach { menu.addItem($0) }
    }
}
