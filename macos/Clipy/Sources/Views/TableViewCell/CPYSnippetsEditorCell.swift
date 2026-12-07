//
//  CPYSnippetsEditorCell.swift
//
//  Clipy
//  GitHub: https://github.com/clipy
//  HP: https://clipy-app.com
//
//  Created by Econa77 on 2016/07/02.
//
//  Copyright © 2015-2018 Clipy Project.
//

import Foundation
import Cocoa

final class CPYSnippetsEditorCell: NSTextFieldCell {

    // MARK: - Properties
    var iconType = IconType.folder
    var isItemEnabled = false
    override var cellSize: NSSize {
        var size = super.cellSize
        size.width += 3.0 + 16.0
        return size
    }

    // MARK: - Enums
    enum IconType {
        case folder, none
    }

    // MARK: - Initialize
    required init(coder: NSCoder) {
        super.init(coder: coder)
        font = NSFont.systemFont(ofSize: 14)
    }

    override func copy(with zone: NSZone?) -> Any {
        guard let cell = super.copy(with: zone) as? CPYSnippetsEditorCell else { return super.copy(with: zone) }
        cell.iconType = iconType
        return cell
    }

    // MARK: - Draw
    override func draw(withFrame cellFrame: NSRect, in controlView: NSView) {
        let palette = Palette.current(for: controlView.effectiveAppearance)
        let foreground = !isItemEnabled ? palette.text3 : isHighlighted ? palette.pillText : palette.text
        if iconType == .folder {
            var imageFrame = NSRect.zero
            var remainder = NSRect.zero
            NSDivideRect(cellFrame, &imageFrame, &remainder, 15, .minX)
            imageFrame.origin.x += 4
            imageFrame.size = NSSize(width: 17, height: 14)
            imageFrame.origin.y = cellFrame.midY - imageFrame.height / 2
            let configuration = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
                .applying(.init(paletteColors: [isHighlighted ? palette.pillText : palette.text2]))
            NSImage(systemSymbolName: "folder", accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration)?
                .draw(in: imageFrame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        textColor = foreground
        super.draw(withFrame: cellFrame, in: controlView)
    }

    /// The outline view draws the selection pill; the cell draws no highlight of its own.
    override func highlightColor(withFrame cellFrame: NSRect, in controlView: NSView) -> NSColor? {
        nil
    }

    // MARK: - Frame
    override func select(withFrame aRect: NSRect, in controlView: NSView, editor textObj: NSText, delegate anObject: Any?, start selStart: Int, length selLength: Int) {
        textColor = Palette.current(for: controlView.effectiveAppearance).text
        super.select(withFrame: aRect, in: controlView, editor: textObj, delegate: anObject, start: selStart, length: selLength)
    }

    override func titleRect(forBounds theRect: NSRect) -> NSRect {
        drawingRect(forBounds: theRect)
    }

    override func drawingRect(forBounds theRect: NSRect) -> NSRect {
        var frame = theRect
        if iconType == .folder {
            frame.origin.x += 25
            frame.size.width -= 25
        }
        // centre the line of text in the row
        let lineHeight = ceil(NSLayoutManager().defaultLineHeight(for: font ?? .systemFont(ofSize: 14)))
        frame.origin.y += max(0, floor((frame.height - lineHeight) / 2))
        frame.size.height = min(frame.height, lineHeight)
        return frame
    }
}
