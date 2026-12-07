//
//  PasteService.swift
//
//  Clipy
//  GitHub: https://github.com/clipy
//  HP: https://clipy-app.com
//
//  Created by Econa77 on 2016/11/23.
//
//  Copyright © 2015-2018 Clipy Project.
//

import Cocoa
import Dependencies
import Foundation
import Sauce
import Sharing

final class PasteService {

    // MARK: - Properties
    private var pasteMenu: NSMenuItem? = {
        NSApp.mainMenu?.items
            .flatMap { $0.submenu?.items ?? [] }
            .first { $0.action == #selector(NSText.paste(_:)) }
    }()
    private let lock = NSRecursiveLock(name: "com.clipy-app.Clipy.Pastable")
    /// The app a hot-key menu was opened over; the next paste waits until it is in front again.
    var target: NSRunningApplication?

    @Dependency(\.clipService)
    private var clipService

    @Shared(.pastesPlainTextWithModifier)
    private var pastesPlainTextWithModifier
    @Shared(.plainTextPasteModifier)
    private var plainTextPasteModifier
    @Shared(.deletesHistoryWithModifier)
    private var deletesHistoryWithModifier
    @Shared(.historyDeletionModifier)
    private var historyDeletionModifier
    @Shared(.pastesAndDeletesHistoryWithModifier)
    private var pastesAndDeletesHistoryWithModifier
    @Shared(.pasteAndDeleteHistoryModifier)
    private var pasteAndDeleteHistoryModifier
    @Shared(.pastesAutomatically)
    private var pastesAutomatically

    private var isPastePlainText: Bool {
        guard pastesPlainTextWithModifier else { return false }
        return isPressedModifier(plainTextPasteModifier)
    }
    private var isDeleteHistory: Bool {
        guard deletesHistoryWithModifier else { return false }
        return isPressedModifier(historyDeletionModifier)
    }
    private var isPasteAndDeleteHistory: Bool {
        guard pastesAndDeletesHistoryWithModifier else { return false }
        return isPressedModifier(pasteAndDeleteHistoryModifier)
    }

    // MARK: - Modifiers
    private func isPressedModifier(_ flag: Int) -> Bool {
        let flags = NSEvent.modifierFlags
        if flag == 0 && flags.contains(.command) {
            return true
        } else if flag == 1 && flags.contains(.shift) {
            return true
        } else if flag == 2 && flags.contains(.control) {
            return true
        } else if flag == 3 && flags.contains(.option) {
            return true
        }
        return false
    }
}

// MARK: - Copy
extension PasteService {
    func paste(id: PasteboardHistory.ID, content: PasteboardContent) {
        // Handling modifier actions
        let isPastePlainText = self.isPastePlainText
        let isPasteAndDeleteHistory = self.isPasteAndDeleteHistory
        let isDeleteHistory = self.isDeleteHistory
        guard isPastePlainText || isPasteAndDeleteHistory || isDeleteHistory else {
            copyToPasteboard(with: content)
            paste()
            return
        }

        // Increment change count for don't copy paste item
        if isPasteAndDeleteHistory {
            clipService.incrementChangeCount()
        }
        // Paste history
        if isPastePlainText {
            copyToPasteboard(with: content.stringValue ?? "")
            paste()
        } else if isPasteAndDeleteHistory {
            copyToPasteboard(with: content)
            paste()
        }
        // Delete clip
        if isDeleteHistory || isPasteAndDeleteHistory {
            clipService.delete(id: id)
        }
    }

    func copyToPasteboard(with string: String) {
        lock.lock(); defer { lock.unlock() }

        let pasteboard = NSPasteboard.general
        pasteboard.declareTypes([.string], owner: nil)
        pasteboard.setString(string, forType: .string)
    }

    private func copyToPasteboard(with content: PasteboardContent) {
        lock.lock(); defer { lock.unlock() }

        if isPastePlainText {
            copyToPasteboard(with: content.stringValue ?? "")
            return
        }

        let pasteboard = NSPasteboard.general
        content.writeObjects(to: pasteboard)
    }
}

// MARK: - Paste
extension PasteService {
    func paste() {
        let target = self.target
        self.target = nil
        guard pastesAutomatically else { return }
        // Check Accessibility Permission
        guard Accessibility.isAccessibilityEnabled(isPrompt: false) else {
            Accessibility.showAccessibilityAuthenticationAlert()
            return
        }
        let modifier = pasteMenu?.keyEquivalentModifierMask ?? .command
        let keyCode = Sauce.shared.keyCode(for: pasteMenu?.key ?? .v, modifiers: .cocoa(modifier))
        let modifierFlags = CGEventFlags(rawValue: UInt64(modifier.rawValue))
        Self.whenFrontmost(target, until: Date().addingTimeInterval(0.5)) {
            let source = CGEventSource(stateID: .combinedSessionState)
            // Disable local keyboard events while pasting
            source?.setLocalEventsFilterDuringSuppressionState([.permitLocalMouseEvents, .permitSystemDefinedEvents], state: .eventSuppressionStateSuppressionInterval)
            // Press paste keyboard shortcut
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
            keyDown?.flags = modifierFlags
            // Release paste keyboard shortcut
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
            keyUp?.flags = modifierFlags
            // Post Paste Command
            keyDown?.post(tap: .cgAnnotatedSessionEventTap)
            keyUp?.post(tap: .cgAnnotatedSessionEventTap)
            FocusTrace.snapshot("posted Cmd+V", after: [0.1, 0.5, 1.5])
        }
    }

    /// Runs `body` on the main queue once `app` is the frontmost app again, or at `deadline`.
    /// Cmd+V posted earlier would go to whichever process still has the key focus.
    private static func whenFrontmost(_ app: NSRunningApplication?, until deadline: Date, _ body: @escaping () -> Void) {
        DispatchQueue.main.async {
            guard let app, !app.isTerminated, Date() < deadline,
                  NSWorkspace.shared.frontmostApplication?.processIdentifier != app.processIdentifier else {
                body()
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                whenFrontmost(app, until: deadline, body)
            }
        }
    }
}

extension DependencyValues {
    var pasteService: PasteService {
        get { self[PasteServiceKey.self] }
        set { self[PasteServiceKey.self] = newValue }
    }

    private enum PasteServiceKey: DependencyKey {
        static let liveValue = PasteService()
    }
}

/// Opt-in focus diagnostics: `defaults write io.github.vizzletf.kauri focusTrace -bool true`,
/// then relaunch. Writes ~/Library/Logs/Kauri/focus.log.
enum FocusTrace {
    static let isEnabled = UserDefaults.standard.bool(forKey: "focusTrace")
    private static let start = Date()
    private static var observers: [NSObjectProtocol] = []
    private static let url: URL = {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Kauri")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("focus.log")
    }()

    static func setUp() {
        guard isEnabled else { return }
        log("trace on, macOS \(ProcessInfo.processInfo.operatingSystemVersionString), axTrusted=\(AXIsProcessTrusted())")
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                log("\(name.rawValue.replacingOccurrences(of: "NSWorkspace", with: "")) \(describe(app))")
            })
        }
    }

    /// Logs `event` with the current focus state, then again after each delay.
    static func snapshot(_ event: String, after delays: [TimeInterval] = []) {
        guard isEnabled else { return }
        log("\(event): \(state())")
        for delay in delays {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                log("\(event) +\(Int(delay * 1000))ms: \(state())")
            }
        }
    }

    static func log(_ message: String) {
        guard isEnabled else { return }
        let line = String(format: "%9.3f ", Date().timeIntervalSince(start)) + message + "\n"
        guard let data = line.data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    private static func describe(_ app: NSRunningApplication?) -> String {
        guard let app else { return "nil" }
        return "\(app.bundleIdentifier ?? app.localizedName ?? "?")[\(app.processIdentifier)]"
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private static func state() -> String {
        var parts = ["front=\(describe(NSWorkspace.shared.frontmostApplication))", "kauriActive=\(NSApp.isActive)"]
        let system = AXUIElementCreateSystemWide()
        if let app = attribute(system, kAXFocusedApplicationAttribute) {
            // swiftlint:disable:next force_cast
            let appElement = app as! AXUIElement
            var pid: pid_t = 0
            AXUIElementGetPid(appElement, &pid)
            parts.append("axApp=\(describe(NSRunningApplication(processIdentifier: pid)))")
            if let window = attribute(appElement, kAXFocusedWindowAttribute) {
                // swiftlint:disable:next force_cast
                let windowElement = window as! AXUIElement
                let title = attribute(windowElement, kAXTitleAttribute) as? String ?? ""
                let main = attribute(windowElement, kAXMainAttribute) as? Bool
                let focused = attribute(windowElement, kAXFocusedAttribute) as? Bool
                let subrole = attribute(windowElement, kAXSubroleAttribute) as? String ?? ""
                parts.append("axWindow=\"\(title.prefix(40))\" \(subrole) main=\(main.map(String.init) ?? "?") focused=\(focused.map(String.init) ?? "?")")
            } else {
                parts.append("axWindow=nil")
            }
            if let element = attribute(appElement, kAXFocusedUIElementAttribute) {
                // swiftlint:disable:next force_cast
                parts.append("axElement=\(attribute(element as! AXUIElement, kAXRoleAttribute) as? String ?? "?")")
            } else {
                parts.append("axElement=nil")
            }
        } else {
            parts.append("axApp=nil")
        }
        let windows = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? [])
            .prefix(4)
            .map { "\($0[kCGWindowOwnerName as String] ?? "?")@\($0[kCGWindowLayer as String] ?? "?")" }
        parts.append("top=[\(windows.joined(separator: ", "))]")
        return parts.joined(separator: " ")
    }
}
