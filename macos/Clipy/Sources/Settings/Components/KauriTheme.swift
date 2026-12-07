//
//  KauriTheme.swift
//
//  The greekbot design system shared with Tremithia and the Windows port: monochrome
//  accent, grey ground, flat cards, capsule buttons. Two looks, light and dark follow macOS.
//

import AppKit
import Sharing
import SwiftUI

enum AppLook: String, CaseIterable, Sendable {
    case ledger
    case onyx

    /// The look stored on this Mac, for AppKit windows that do not observe `@Shared`.
    static var current: AppLook {
        UserDefaults.standard.string(forKey: AppStorageKeys.appLook.rawValue).flatMap(AppLook.init) ?? .ledger
    }
}

extension SharedKey where Self == AppStorageKey<AppLook>.Default {
    /// Per device: not part of the synced settings.
    static var appLook: Self {
        Self[.appStorage(AppStorageKeys.appLook.rawValue), default: .ledger]
    }
}

/// Design tokens for one look in one appearance (as in Tremithia's styles.css).
struct Palette: Equatable {
    let look: AppLook
    let isDark: Bool

    private var isOnyx: Bool { look == .onyx }

    /// Picks a token: Ledger light, Ledger dark, Onyx light, Onyx dark.
    private func pick<T>(_ ledgerLight: T, _ ledgerDark: T, _ onyxLight: T, _ onyxDark: T) -> T {
        isOnyx ? (isDark ? onyxDark : onyxLight) : (isDark ? ledgerDark : ledgerLight)
    }

    var background: NSColor { pick(.hex(0xF2F2F7), .hex(0x000000), .hex(0xF2F2F4), .hex(0x000000)) }
    var surface: NSColor { pick(.hex(0xFFFFFF), .hex(0x1C1C1E), .hex(0xFFFFFF), .hex(0x111113)) }
    var surface2: NSColor { pick(.hex(0x767680, 0.12), .hex(0x767680, 0.26), .hex(0xEFEFF2), .hex(0x1F1F22)) }
    var text: NSColor { isDark ? .hex(0xFFFFFF) : .hex(0x000000) }
    var text2: NSColor { pick(.hex(0x636366), .hex(0xA1A1A8), .hex(0x636366), .hex(0x8A8A8E)) }
    var text3: NSColor { pick(.hex(0xB4B4B9), .hex(0x5A5A5F), .hex(0xC7C7CC), .hex(0x48484A)) }
    var separator: NSColor { pick(.hex(0x3C3C43, 0.18), .hex(0x787880, 0.36), .hex(0x000000, 0.08), .hex(0xFFFFFF, 0.08)) }
    var success: NSColor { isDark ? .hex(0x30D158) : .hex(0x1E7B34) }
    var bad: NSColor { isDark ? .hex(0xFF6961) : .hex(0xD70015) }
    var badSoft: NSColor { isDark ? .hex(0xFF6961, 0.18) : .hex(0xD70015, 0.1) }
    var switchOn: NSColor { isDark ? .hex(0x30D158) : .hex(0x34C759) }
    var track: NSColor { pick(.hex(0xE3E3E8), .hex(0x39393D), .hex(0xE4E4E8), .hex(0x2A2A2E)) }
    var hover: NSColor { isDark ? .hex(0xFFFFFF, 0.05) : .hex(0x000000, 0.05) }
    var softHover: NSColor { isDark ? .hex(0xFFFFFF, 0.14) : .hex(0x000000, 0.14) }
    var pill: NSColor { pick(.hex(0x000000, 0.07), .hex(0xFFFFFF, 0.12), .hex(0x000000), .hex(0xFFFFFF, 0.14)) }
    var segmentOn: NSColor { pick(.hex(0xFFFFFF), .hex(0x636366), .hex(0xFFFFFF), .hex(0x3A3A3E)) }
    var pillText: NSColor { isOnyx ? .hex(0xFFFFFF) : text }
    /// Onyx draws a hairline edge around every surface; Ledger cards sit flat.
    var edge: NSColor? { isOnyx ? (isDark ? .hex(0xFFFFFF, 0.07) : .hex(0x000000, 0.05)) : nil }
    /// Onyx's warm light at the top left of a window.
    var glow: NSColor? { isOnyx ? (isDark ? .hex(0xD6C4AA, 0.3) : .hex(0xBEA887, 0.2)) : nil }

    var accent: NSColor { isDark ? .white : .black }
    var onAccent: NSColor { isDark ? .black : .white }

    var cardRadius: CGFloat { isOnyx ? 18 : 20 }
    static let innerRadius: CGFloat = 14
    static let smallRadius: CGFloat = 10

    /// The palette for an AppKit appearance and the stored look.
    static func current(for appearance: NSAppearance = NSApp.effectiveAppearance) -> Palette {
        Palette(look: .current, isDark: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)
    }
}

extension NSColor {
    static func hex(_ rgb: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(
            srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: alpha
        )
    }

    /// A token that follows the drawing appearance and the stored look.
    static func kauri(_ token: @escaping (Palette) -> NSColor) -> NSColor {
        NSColor(name: nil) { appearance in token(.current(for: appearance)) }
    }
}

// MARK: - SwiftUI

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette(look: .ledger, isDark: false)
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

/// Puts the palette for the stored look and the current appearance into the environment.
struct KauriThemed: ViewModifier {
    @Shared(.appLook)
    private var look
    @Environment(\.colorScheme)
    private var colorScheme

    func body(content: Content) -> some View {
        content.environment(\.palette, Palette(look: look, isDark: colorScheme == .dark))
    }
}

/// The window ground: grey, with Onyx's warm glow at the top left.
struct KauriBackground: View {
    @Environment(\.palette)
    private var palette

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color(nsColor: palette.background)
                if let glow = palette.glow {
                    // radius 0.6 × 0.4 of the window, fading out at 62%
                    EllipticalGradient(
                        colors: [Color(nsColor: glow), Color(nsColor: glow.withAlphaComponent(0))],
                        startRadiusFraction: 0,
                        endRadiusFraction: 0.31
                    )
                    .frame(width: proxy.size.width * 1.2, height: proxy.size.height * 0.8)
                    .position(x: proxy.size.width * 0.22, y: -proxy.size.height * 0.08)
                }
            }
        }
        .clipped()
        .ignoresSafeArea()
    }
}
