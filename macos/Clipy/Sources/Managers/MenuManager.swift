//
//  MenuManager.swift
//
//  Clipy
//  GitHub: https://github.com/clipy
//  HP: https://clipy-app.com
//
//  Created by Econa77 on 2016/03/08.
//
//  Copyright © 2015-2018 Clipy Project.
//

import Carbon
import Cocoa
import Combine
import Dependencies
import Sharing

final class MenuManager: NSObject {

    // MARK: - Properties
    // Menus
    private var clipMenu: NSMenu?
    private var historyMenu: NSMenu?
    private var snippetMenu: NSMenu?
    // StatusMenu
    private lazy var statusBarItem: NSStatusItem = {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.toolTip = Bundle.main.appName
        item.menu = clipMenu
        return item
    }()
    // Icon Cache
    private let folderIcon = NSImage(resource: .iconFolder)
    private let snippetIcon = NSImage(resource: .iconText)
    private let kMaxKeyEquivalents = 10

    @Dependency(\.pasteboardHistoryRepository)
    private var pasteboardHistoryRepository
    @Dependency(\.snippetRepository)
    private var snippetRepository
    @Dependency(\.mainQueue)
    private var mainQueue
    @Dependency(\.pasteService)
    private var pasteService
    private var cancellables: Set<AnyCancellable> = []
    private var snippetFolderDetails = [SnippetFolderDetail]()

    @Shared(.statusItemDisplayMode)
    private var statusItemDisplayMode
    @Shared(.reordersClipsAfterPasting)
    private var reordersClipsAfterPasting
    @Shared(.showsClearHistoryMenuItem)
    private var showsClearHistoryMenuItem
    @Shared(.maximumHistoryCount)
    private var maximumHistoryCount
    @Shared(.showsIconsInMenu)
    private var showsIconsInMenu
    @Shared(.showsSnippetsAboveHistory)
    private var showsSnippetsAboveHistory
    @Shared(.inlineMenuItemLimit)
    private var inlineMenuItemLimit
    @Shared(.folderMenuItemLimit)
    private var folderMenuItemLimit
    @Shared(.maximumMenuItemTitleLength)
    private var maximumMenuItemTitleLength
    @Shared(.startsMenuItemTitlesAtZero)
    private var startsMenuItemTitlesAtZero
    @Shared(.marksMenuItemsWithNumbers)
    private var marksMenuItemsWithNumbers
    @Shared(.showsToolTipsOnMenuItems)
    private var showsToolTipsOnMenuItems
    @Shared(.showsImagesInMenu)
    private var showsImagesInMenu
    @Shared(.addsNumericKeyEquivalents)
    private var addsNumericKeyEquivalents
    @Shared(.maximumToolTipLength)
    private var maximumToolTipLength
    @Shared(.showsColorPreviewInMenu)
    private var showsColorPreviewInMenu
    @Shared(.thumbnailWidth)
    private var thumbnailWidth
    @Shared(.thumbnailHeight)
    private var thumbnailHeight

    // MARK: - Enum Values
    enum StatusType: Int {
        case none, black, white
    }

    // MARK: - Initialize
    override init() {
        super.init()
        folderIcon.isTemplate = true
        folderIcon.size = NSSize(width: 15, height: 13)
        snippetIcon.isTemplate = true
        snippetIcon.size = NSSize(width: 12, height: 13)
    }

    func setup() {
        bind()
    }

}

// MARK: - Popup Menu
extension MenuManager {
    func popUpMenu(_ type: MenuType) {
        let menu: NSMenu?
        switch type {
        case .main:
            menu = clipMenu
        case .history:
            menu = historyMenu
        case .snippet:
            menu = snippetMenu
        }
        guard let menu else { return }
        popUpOverFrontmostApp(menu)
    }

    func popUpSnippetFolder(_ folderDetail: SnippetFolderDetail) {
        let folderMenu = NSMenu(title: folderDetail.folder.title)
        // Folder title
        let labelItem = NSMenuItem(title: folderDetail.folder.title, action: nil)
        labelItem.isEnabled = false
        folderMenu.addItem(labelItem)
        // Snippets
        var index = firstIndexOfMenuItems()
        folderDetail.snippets
            .filter { $0.isEnabled }
            .forEach { snippet in
                let subMenuItem = makeSnippetMenuItem(snippet, listNumber: index)
                folderMenu.addItem(subMenuItem)
                index += 1
            }
        popUpOverFrontmostApp(folderMenu)
    }

    /// Pops up a hot-key menu and hands the activation back to the app that was in front.
    ///
    /// A menu of an inactive app takes the key focus without deactivating the frontmost app,
    /// and some windows (system panels, out-of-process views) never get it back. Kauri
    /// activates itself for the menu instead, so the app in front goes through a normal
    /// resign/become active round trip and restores its own key window and first responder.
    private func popUpOverFrontmostApp(_ menu: NSMenu) {
        let current = NSRunningApplication.current
        let target = NSWorkspace.shared.frontmostApplication
            .flatMap { $0.processIdentifier == current.processIdentifier ? nil : $0 }
        pasteService.target = target
        if target != nil {
            NSApp.activate(ignoringOtherApps: true)
        }
        let search = MenuSearch(menu: menu)
        search.start()
        let picked = menu.popUpHighlightingFirstItem(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        search.stop()
        if !picked {
            pasteService.target = nil
        }
        guard let target, !target.isTerminated, NSApp.isActive else { return }
        if #available(macOS 14.0, *) {
            NSApp.yieldActivation(to: target)
            target.activate(from: current, options: [])
        } else {
            target.activate(options: [])
        }
    }
}

// MARK: - Binding
private extension MenuManager {
    func bind() {
        pasteboardHistoryRepository.observeHistories()
            .receive(on: mainQueue)
            .sink { [weak self] _ in self?.createClipMenu() }
            .store(in: &cancellables)
        snippetRepository.observeFolderDetails()
            .receive(on: mainQueue)
            .sink { [weak self] folderDetails in
                self?.snippetFolderDetails = folderDetails
                self?.createClipMenu()
            }
            .store(in: &cancellables)
        // Menu icon
        $statusItemDisplayMode.changes(includingInitialValue: true)
            .receive(on: mainQueue)
            .sink { [weak self] key in
                self?.changeStatusItem(StatusType(rawValue: key) ?? .black)
            }
            .store(in: &cancellables)
        // Sort clips
        $reordersClipsAfterPasting.changes()
            .receive(on: mainQueue)
            .sink { [weak self] _ in
                self?.createClipMenu()
            }
            .store(in: &cancellables)
        // Observe change preference settings
        Publishers.MergeMany(
            [
                $showsClearHistoryMenuItem.changeEvents(),
                $maximumHistoryCount.changeEvents(),
                $showsIconsInMenu.changeEvents(),
                $showsSnippetsAboveHistory.changeEvents(),
                $inlineMenuItemLimit.changeEvents(),
                $folderMenuItemLimit.changeEvents(),
                $maximumMenuItemTitleLength.changeEvents(),
                $startsMenuItemTitlesAtZero.changeEvents(),
                $marksMenuItemsWithNumbers.changeEvents(),
                $showsToolTipsOnMenuItems.changeEvents(),
                $showsImagesInMenu.changeEvents(),
                $addsNumericKeyEquivalents.changeEvents(),
                $maximumToolTipLength.changeEvents(),
                $showsColorPreviewInMenu.changeEvents()
            ]
        )
        .throttle(for: .seconds(1), scheduler: mainQueue, latest: true)
        .sink { [weak self] in
            self?.createClipMenu()
        }
        .store(in: &cancellables)
    }
}

// MARK: - Menus
private extension MenuManager {
    func createClipMenu() {
        clipMenu = makeMainMenu(details: snippetFolderDetails)
        historyMenu = NSMenu(title: MenuType.history.rawValue)
        snippetMenu = NSMenu(title: MenuType.snippet.rawValue)

        addHistoryItems(historyMenu!)
        addSnippetItems(snippetMenu!, details: snippetFolderDetails)

        statusBarItem.menu = clipMenu
    }

    func makeSubmenuItem(
        itemOffset: Int,
        firstItemNumber: Int,
        maximumItemCount: Int,
        totalItemCount: Int
    ) -> NSMenuItem {
        let firstNumber = firstItemNumber + itemOffset
        let itemCount = min(maximumItemCount, totalItemCount - itemOffset)
        let menuItemTitle = MonospacedDigitFormatter.rangeTitle(
            firstNumber: firstNumber,
            lastNumber: firstNumber + itemCount - 1
        )
        let subMenuItem = makeSubmenuItem(menuItemTitle.string)
        subMenuItem.attributedTitle = menuItemTitle
        return subMenuItem
    }

    func makeSubmenuItem(_ title: String) -> NSMenuItem {
        let subMenu = NSMenu(title: "")
        let subMenuItem = NSMenuItem(title: title, action: nil)
        subMenuItem.submenu = subMenu
        subMenuItem.image = showsIconsInMenu ? folderIcon : nil
        return subMenuItem
    }
}

extension MenuManager {
    func makeMainMenu(details: [SnippetFolderDetail]) -> NSMenu {
        let menu = NSMenu(title: Bundle.main.appName ?? "")

        if showsSnippetsAboveHistory {
            addSnippetItems(menu, details: details)
            menu.addItem(NSMenuItem.separator())
        }
        addHistoryItems(menu)
        if !showsSnippetsAboveHistory {
            menu.addItem(NSMenuItem.separator())
            addSnippetItems(menu, details: details)
        }

        menu.addItem(NSMenuItem.separator())
        if showsClearHistoryMenuItem {
            menu.addItem(NSMenuItem(title: String(localized: "Clear History"), action: #selector(AppDelegate.clearAllHistory)))
        }
        menu.addItem(NSMenuItem(title: String(localized: "Edit Snippets"), action: #selector(AppDelegate.showSnippetEditorWindow)))
        menu.addItem(NSMenuItem(title: String(localized: "Settings…"), action: #selector(AppDelegate.showSettingsWindow), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: String(localized: "Quit Clipy"), action: #selector(AppDelegate.terminate)))
        return menu
    }
}

// MARK: - Clips
private extension MenuManager {
    func addHistoryItems(_ menu: NSMenu) {
        let placeInLine = inlineMenuItemLimit
        let placeInsideFolder = folderMenuItemLimit
        let maxHistory = maximumHistoryCount

        // History title
        let labelItem = NSMenuItem(title: String(localized: "History"), action: nil)
        labelItem.isEnabled = false
        menu.addItem(labelItem)

        // History
        let firstIndex = firstIndexOfMenuItems()
        var listNumber = firstIndex
        var subMenuCount = placeInLine
        var subMenuIndex = menu.numberOfItems + placeInLine

        let historyDetails = pasteboardHistoryRepository.fetchHistoryDetails(
            sortsByCreatedAt: !reordersClipsAfterPasting,
            includesThumbnailAsset: showsImagesInMenu || showsColorPreviewInMenu,
            limit: maxHistory
        )
        let currentSize = historyDetails.count
        var i = 0
        historyDetails.forEach { historyDetail in
            if placeInLine < 1 || placeInLine - 1 < i {
                // Folder
                if i == subMenuCount {
                    let subMenuItem = makeSubmenuItem(
                        itemOffset: subMenuCount,
                        firstItemNumber: firstIndex,
                        maximumItemCount: placeInsideFolder,
                        totalItemCount: currentSize
                    )
                    menu.addItem(subMenuItem)
                    listNumber = firstIndex
                }

                // Clip
                if let subMenu = menu.item(at: subMenuIndex)?.submenu {
                    let menuItem = makeClipMenuItem(historyDetail, index: i, listNumber: listNumber)
                    subMenu.addItem(menuItem)
                    listNumber += 1
                }
            } else {
                // Clip
                let menuItem = makeClipMenuItem(historyDetail, index: i, listNumber: listNumber)
                menu.addItem(menuItem)
                listNumber += 1
            }

            i += 1
            if i == subMenuCount + placeInsideFolder {
                subMenuCount += placeInsideFolder
                subMenuIndex += 1
            }
        }
    }

    func makeClipMenuItem(_ historyDetail: PasteboardHistoryDetail, index: Int, listNumber: Int) -> NSMenuItem {
        let history = historyDetail.history
        var keyEquivalent = ""
        if addsNumericKeyEquivalents && (index < kMaxKeyEquivalents) {
            var shortCutNumber = startsMenuItemTitlesAtZero ? index : index + 1
            if shortCutNumber == kMaxKeyEquivalents {
                shortCutNumber = 0
            }
            keyEquivalent = "\(shortCutNumber)"
        }

        let titleWithMark = MonospacedDigitFormatter.numberedTitle(history.typedTitle, listNumber: listNumber, showsNumber: marksMenuItemsWithNumbers)
        let menuItem = SearchableMenuItem(title: titleWithMark.string, action: #selector(AppDelegate.selectClipMenuItem(_:)), keyEquivalent: keyEquivalent)
        menuItem.attributedTitle = titleWithMark
        menuItem.representedObject = history.id
        menuItem.toolTip = history.toolTip
        menuItem.plainTitle = history.typedTitle
        menuItem.searchText = [history.title, history.ocrText].compactMap { $0 }.joined(separator: "\n")

        if showsImagesInMenu || showsColorPreviewInMenu,
           let thumbnailAsset = historyDetail.thumbnailAsset,
           let image = NSImage(data: thumbnailAsset.data),
           (thumbnailAsset.kind == .image && showsImagesInMenu) || (thumbnailAsset.kind == .colorCode && showsColorPreviewInMenu) {
            menuItem.image = image.aspectFitImage(CGFloat(thumbnailWidth), CGFloat(thumbnailHeight))
        }

        return menuItem
    }
}

// MARK: - Snippets
private extension MenuManager {
    func addSnippetItems(_ menu: NSMenu, details: [SnippetFolderDetail]) {
        guard !details.isEmpty else { return }

        // Snippet title
        let labelItem = NSMenuItem(title: String(localized: "Snippet"), action: nil)
        labelItem.isEnabled = false
        menu.addItem(labelItem)

        var subMenuIndex = menu.numberOfItems - 1
        let firstIndex = firstIndexOfMenuItems()
        details
            .filter { $0.folder.isEnabled }
            .forEach { detail in
                let folderTitle = detail.folder.title
                let subMenuItem = makeSubmenuItem(folderTitle)
                menu.addItem(subMenuItem)
                subMenuIndex += 1

                var i = firstIndex
                detail.snippets
                    .filter { $0.isEnabled }
                    .forEach { snippet in
                        let subMenuItem = makeSnippetMenuItem(snippet, listNumber: i)
                        if let subMenu = menu.item(at: subMenuIndex)?.submenu {
                            subMenu.addItem(subMenuItem)
                            i += 1
                        }
                    }
            }
    }

    func makeSnippetMenuItem(_ snippet: Snippet, listNumber: Int) -> NSMenuItem {
        let titleWithMark = MonospacedDigitFormatter.numberedTitle(snippet.title.trimmedMenuTitle, listNumber: listNumber, showsNumber: marksMenuItemsWithNumbers)
        let menuItem = SearchableMenuItem(title: titleWithMark.string, action: #selector(AppDelegate.selectSnippetMenuItem(_:)), keyEquivalent: "")
        menuItem.attributedTitle = titleWithMark
        menuItem.representedObject = snippet.id
        menuItem.toolTip = snippet.toolTip
        menuItem.plainTitle = snippet.title.trimmedMenuTitle
        menuItem.searchText = snippet.title + "\n" + snippet.content
        menuItem.image = showsIconsInMenu ? snippetIcon : nil

        return menuItem
    }
}

// MARK: - Status Item
private extension MenuManager {
    func changeStatusItem(_ type: StatusType) {
        switch type {
        case .black:
            let image = NSImage(resource: .statusbarMenuBlack)
            image.isTemplate = true
            statusBarItem.button?.image = image
            statusBarItem.isVisible = true
        case .white:
            let image = NSImage(resource: .statusbarMenuWhite)
            image.isTemplate = true
            statusBarItem.button?.image = image
            statusBarItem.isVisible = true
        case .none:
            statusBarItem.isVisible = false
        }
    }
}

// MARK: - Settings
private extension MenuManager {
    func firstIndexOfMenuItems() -> NSInteger {
        return startsMenuItemTitlesAtZero ? 0 : 1
    }
}

// MARK: - Search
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
private final class MenuSearch {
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
        let matches = searchable.enumerated()
            .compactMap { offset, item in item.searchText.fuzzyMatchScore(query).map { (offset: offset, item: item, score: $0) } }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.offset < $1.offset }
            .prefix(Self.maxResults)
        let header = NSMenuItem(title: String(localized: "Search: \(query)"), action: nil, keyEquivalent: "")
        header.isEnabled = false
        var items = [header]
        if matches.isEmpty {
            let empty = NSMenuItem(title: String(localized: "No matches"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            items.append(empty)
        }
        items += matches.map { match in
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

    private func show(_ items: [NSMenuItem]) {
        menu.removeAllItems()
        items.forEach { menu.addItem($0) }
    }
}

extension DependencyValues {
    var menuManager: MenuManager {
        get { self[MenuManagerKey.self] }
        set { self[MenuManagerKey.self] = newValue }
    }

    private enum MenuManagerKey: DependencyKey {
        static let liveValue = MenuManager()
    }
}
