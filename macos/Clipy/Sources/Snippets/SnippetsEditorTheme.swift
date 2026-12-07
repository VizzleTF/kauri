//
//  SnippetsEditorTheme.swift
//
//  The snippets editor in the greekbot style: grey ground, surface cards,
//  the selected row under a pill, capsule toolbar buttons.
//

import AppKit
import KeyHolder
import SwiftUI

/// Draws the selection as a rounded pill instead of the accent-coloured bar.
final class KauriOutlineView: NSOutlineView {
    override func highlightSelection(inClipRect clipRect: NSRect) {
        Palette.current(for: effectiveAppearance).pill.setFill()
        for row in selectedRowIndexes {
            let rowRect = rect(ofRow: row).insetBy(dx: 6, dy: 1)
            guard rowRect.intersects(clipRect) else { continue }
            NSBezierPath(roundedRect: rowRect, xRadius: Palette.smallRadius, yRadius: Palette.smallRadius).fill()
        }
    }
}

/// A card: surface fill, the look's radius and, in Onyx, a hairline edge.
enum KauriCardLayer {
    static func apply(to view: NSView, palette: Palette) {
        view.wantsLayer = true
        guard let layer = view.layer else { return }
        layer.cornerRadius = palette.cardRadius
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        layer.backgroundColor = palette.surface.cgColor
        layer.borderWidth = palette.edge == nil ? 0 : 1
        layer.borderColor = palette.edge?.cgColor
    }
}

struct SnippetsEditorToolbar: View {
    struct Item: Identifiable {
        let id: Int
        let title: String
        let symbol: String
        let kind: KauriButtonStyle.Kind
        let action: () -> Void
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(items) { item in
                Button(action: item.action) {
                    Label(item.title, systemImage: item.symbol)
                }
                .buttonStyle(KauriButtonStyle(kind: item.kind))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .frame(maxHeight: .infinity)
        .modifier(KauriThemed())
    }
}

/// The window ground behind the editor, with Onyx's glow.
struct SnippetsEditorBackground: View {
    var body: some View {
        KauriBackground()
            .modifier(KauriThemed())
    }
}

/// Applies the tokens to the views of the editor's XIB and keeps the layer colours current.
@MainActor
final class SnippetsEditorStyle {
    private weak var window: NSWindow?
    private let outlineView: NSOutlineView
    private let textView: CPYPlaceHolderTextView
    private let folderSettingView: NSView
    private var appearanceObservation: NSKeyValueObservation?
    private var lookObservation: NSObjectProtocol?

    init(
        window: NSWindow,
        toolbarView: NSView,
        outlineView: NSOutlineView,
        textView: CPYPlaceHolderTextView,
        folderSettingView: NSView,
        folderTitleTextField: NSTextField,
        folderShortcutRecordView: RecordView
    ) {
        self.window = window
        self.outlineView = outlineView
        self.textView = textView
        self.folderSettingView = folderSettingView

        window.backgroundColor = .kauri(\.background)
        if let contentView = window.contentView {
            Self.pin(NSHostingView(rootView: SnippetsEditorBackground()), in: contentView, below: true)
        }
        Self.installToolbar(in: toolbarView)

        // the split view outlet is not connected in the XIB
        var ancestor = outlineView.superview
        while let view = ancestor, !(view is NSSplitView) { ancestor = view.superview }
        let splitView = ancestor as? CPYSplitView
        splitView?.separatorColor = .clear
        for (index, pane) in (splitView?.subviews ?? []).enumerated() {
            let isList = index == 0
            pane.subviews.forEach { Self.inset($0, in: pane, leading: isList ? 16 : 8, trailing: isList ? 8 : 16) }
        }

        outlineView.rowHeight = 30
        outlineView.backgroundColor = .kauri(\.surface)
        for scrollView in [outlineView.enclosingScrollView, textView.enclosingScrollView].compactMap({ $0 }) {
            scrollView.drawsBackground = false
            scrollView.contentView.drawsBackground = false
        }
        textView.backgroundColor = .kauri(\.surface)
        textView.textColor = .kauri(\.text)
        textView.insertionPointColor = .kauri(\.text)
        textView.textContainerInset = NSSize(width: 12, height: 14)
        textView.placeHolderColor = .kauri(\.text3)

        folderTitleTextField.textColor = .kauri(\.text)
        folderShortcutRecordView.backgroundColor = .kauri(\.surface2)
        folderShortcutRecordView.tintColor = .kauri(\.text)
        folderShortcutRecordView.borderWidth = 0
        folderShortcutRecordView.cornerRadius = Palette.smallRadius
        Self.styleFolderSettings(folderSettingView, title: folderTitleTextField)

        appearanceObservation = window.observe(\.effectiveAppearance) { [weak self] _, _ in
            DispatchQueue.main.async { self?.apply() }
        }
        lookObservation = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async { self?.apply() }
        }
        apply()
    }

    deinit {
        if let lookObservation {
            NotificationCenter.default.removeObserver(lookObservation)
        }
    }

    /// Layer colours do not follow the appearance by themselves.
    private func apply() {
        guard let window else { return }
        let palette = Palette.current(for: window.effectiveAppearance)
        for view in [outlineView.enclosingScrollView, textView.enclosingScrollView, folderSettingView].compactMap({ $0 }) {
            KauriCardLayer.apply(to: view, palette: palette)
        }
        (folderSettingView as? CPYDesignableView)?.backgroundColor = palette.surface
        outlineView.needsDisplay = true
    }

    private static func pin(_ view: NSView, in container: NSView, below: Bool = false) {
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view, positioned: below ? .below : .above, relativeTo: nil)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
    }

    /// Moves a pane's card in from the window edges and the divider.
    private static func inset(_ child: NSView, in pane: NSView, leading: CGFloat, trailing: CGFloat) {
        for constraint in pane.constraints {
            let childIsFirst = constraint.firstItem === child && constraint.secondItem === pane
            let childIsSecond = constraint.secondItem === child && constraint.firstItem === pane
            guard childIsFirst || childIsSecond else { continue }
            let sign: CGFloat = childIsFirst ? 1 : -1
            switch constraint.firstAttribute {
            case .leading, .left:
                constraint.constant = sign * leading
            case .trailing, .right:
                constraint.constant = -sign * trailing
            case .bottom:
                constraint.constant = -sign * 16
            default:
                break
            }
        }
    }

    private static func styleFolderSettings(_ view: NSView, title: NSTextField) {
        for subview in view.subviews {
            switch subview {
            case let line as CPYDesignableView:
                line.backgroundColor = .kauri(\.separator)
            case let label as NSTextField where label !== title:
                label.textColor = .kauri(\.text2)
            case let icon as NSImageView:
                icon.image = NSImage(systemSymbolName: "folder", accessibilityDescription: nil)
                icon.contentTintColor = .kauri(\.text2)
            case is NSTextField:
                break
            default:
                styleFolderSettings(subview, title: title)
            }
        }
    }

    private struct ToolbarStyle {
        let action: String
        let symbol: String
        let kind: KauriButtonStyle.Kind
    }

    /// Replaces the icon buttons of the XIB with capsule buttons that send the same actions.
    private static func installToolbar(in toolbarView: NSView) {
        let styles = [
            ToolbarStyle(action: "addSnippet", symbol: "plus", kind: .primary),
            ToolbarStyle(action: "addFolder", symbol: "folder.badge.plus", kind: .secondary),
            ToolbarStyle(action: "delete", symbol: "trash", kind: .destructive),
            ToolbarStyle(action: "changeStatus", symbol: "power", kind: .secondary),
            ToolbarStyle(action: "import", symbol: "square.and.arrow.down", kind: .secondary),
            ToolbarStyle(action: "export", symbol: "square.and.arrow.up", kind: .secondary)
        ]
        let groups = toolbarView.subviews
            .filter { $0.subviews.contains { $0 is NSButton } }
            .sorted { $0.frame.minX < $1.frame.minX }
        var items: [SnippetsEditorToolbar.Item] = []
        for (index, group) in groups.enumerated() {
            guard let button = group.subviews.compactMap({ $0 as? NSButton }).first,
                  let action = button.action,
                  let title = group.subviews.compactMap({ $0 as? NSTextField }).first?.stringValue else { continue }
            let name = NSStringFromSelector(action)
            let style = styles.first { name.hasPrefix($0.action) } ?? ToolbarStyle(action: name, symbol: "circle", kind: .secondary)
            items.append(.init(id: index, title: title, symbol: style.symbol, kind: style.kind) { [weak button] in
                guard let button else { return }
                NSApp.sendAction(action, to: button.target, from: button)
            })
        }
        toolbarView.subviews.forEach { $0.isHidden = true }
        pin(NSHostingView(rootView: SnippetsEditorToolbar(items: items)), in: toolbarView)
    }
}
