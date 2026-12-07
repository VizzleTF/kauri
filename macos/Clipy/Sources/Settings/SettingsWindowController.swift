//
//  SettingsWindowController.swift
//
//  The Settings window: a sidebar of panes with a pill on the current one,
//  cards on the grey ground.
//

import AppKit
import SwiftUI

@MainActor
final class SettingsNavigation: ObservableObject {
    @Published
    var pane: SettingsPane = .general
}

@MainActor
final class SettingsWindowController: NSWindowController {
    static let sidebarWidth: CGFloat = 232
    static let size = NSSize(width: sidebarWidth + SettingsMetrics.contentWidth + 48, height: 640)

    private let navigation = SettingsNavigation()

    init() {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        window.title = String(localized: .Settings.settings)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        let host = NSHostingController(rootView: SettingsRootView(navigation: navigation))
        host.sizingOptions = []
        window.contentViewController = host
        window.setContentSize(Self.size)
        window.center()
        window.setFrameAutosaveName("KauriSettingsWindow")
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func show(_ pane: SettingsPane? = nil) {
        if let pane {
            navigation.pane = pane
        }
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsRootView: View {
    @ObservedObject
    var navigation: SettingsNavigation

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: $navigation.pane)
                .frame(width: SettingsWindowController.sidebarWidth)
            ScrollView {
                navigation.pane.content
                    .padding(.top, 18)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(navigation.pane)
        }
        .frame(width: SettingsWindowController.size.width)
        .frame(minHeight: SettingsWindowController.size.height, maxHeight: .infinity)
        .background(KauriBackground())
        .modifier(KauriThemed())
    }
}

private struct SettingsSidebar: View {
    @Binding
    var selection: SettingsPane

    @Environment(\.palette)
    private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(.Settings.settings)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color(nsColor: palette.text))
                .padding(.leading, 12)
                .padding(.top, 44)
                .padding(.bottom, 14)
                .accessibilityAddTraits(.isHeader)
            ForEach(SettingsPane.allCases, id: \.self) { pane in
                SidebarRow(pane: pane, isSelected: pane == selection) {
                    selection = pane
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 24)
    }
}

private struct SidebarRow: View {
    let pane: SettingsPane
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.palette)
    private var palette
    @State
    private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: pane.symbol)
                    .font(.system(size: 14))
                    .frame(width: 18)
                    .foregroundStyle(Color(nsColor: isSelected ? palette.pillText : palette.text2))
                    .accessibilityHidden(true)
                Text(verbatim: pane.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(Color(nsColor: isSelected ? palette.pillText : palette.text))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(
                RoundedRectangle(cornerRadius: Palette.smallRadius, style: .continuous)
                    .fill(Color(nsColor: isSelected ? palette.pill : isHovered ? palette.hover : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
