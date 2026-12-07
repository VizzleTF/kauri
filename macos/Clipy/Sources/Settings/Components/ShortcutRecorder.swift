import KeyHolder
import Magnet
import SwiftUI

struct ShortcutRecorder: NSViewRepresentable {
    let keyCombo: KeyCombo?
    var clearButtonMode: RecordView.ClearButtonMode = .whenRecorded
    let didChange: (KeyCombo?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(didChange: didChange)
    }

    func makeNSView(context: Context) -> RecordView {
        let view = KauriRecordView()
        view.delegate = context.coordinator
        view.keyCombo = keyCombo
        view.backgroundColor = .kauri(\.surface2)
        view.tintColor = .kauri(\.text)
        view.borderColor = .clear
        view.borderWidth = 0
        view.cornerRadius = Palette.smallRadius
        view.clearButtonMode = clearButtonMode
        return view
    }

    func updateNSView(_ nsView: RecordView, context: Context) {
        context.coordinator.didChange = didChange
        nsView.clearButtonMode = clearButtonMode
        if !nsView.isRecording, nsView.keyCombo != keyCombo {
            nsView.keyCombo = keyCombo
        }
    }

    static func dismantleNSView(_ nsView: RecordView, coordinator: Coordinator) {
        nsView.endRecording()
        nsView.delegate = nil
    }

    final class Coordinator: NSObject, RecordViewDelegate {
        var didChange: (KeyCombo?) -> Void

        init(didChange: @escaping (KeyCombo?) -> Void) {
            self.didChange = didChange
        }

        func recordViewShouldBeginRecording(_ recordView: RecordView) -> Bool { true }

        func recordView(_ recordView: RecordView, canRecordKeyCombo keyCombo: KeyCombo) -> Bool { true }

        func recordView(_ recordView: RecordView, didChangeKeyCombo keyCombo: KeyCombo?) {
            didChange(keyCombo)
        }

        func recordViewDidEndRecording(_ recordView: RecordView) {}
    }
}

/// Draws the combo as soft key chips (the kbd style) in place of KeyHolder's glyph row.
private final class KauriRecordView: RecordView {
    private static let chipHeight: CGFloat = 22
    private static let inset: CGFloat = 6

    override func draw(_ dirtyRect: NSRect) {
        layer?.backgroundColor = backgroundColor.cgColor
        let clearButton = layoutClearButton()
        guard let keyCombo else {
            drawHint(isRecording ? String(localized: .Settings.pressAShortcut) : String(localized: .Settings.notSet))
            return
        }
        var labels = keyCombo.keyEquivalentModifierMaskString.map(String.init)
        labels.append(keyCombo.doubledModifiers ? "double tap" : keyCombo.keyEquivalent.uppercased())
        let font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.kauri(\.text)]
        let maxX = clearButton.map { $0.isHidden ? bounds.maxX : $0.frame.minX - 4 } ?? bounds.maxX
        var chipX = Self.inset
        let chipY = (bounds.height - Self.chipHeight) / 2
        for label in labels {
            let size = (label as NSString).size(withAttributes: attributes)
            let width = max(Self.chipHeight, ceil(size.width) + 14)
            guard chipX + width <= maxX else { break }
            let chip = NSRect(x: chipX, y: chipY, width: width, height: Self.chipHeight)
            drawChip(chip)
            let textRect = NSRect(
                x: chip.midX - size.width / 2,
                y: chip.midY - size.height / 2,
                width: size.width,
                height: size.height
            )
            (label as NSString).draw(in: textRect, withAttributes: attributes)
            chipX += width + 4
        }
    }

    private func drawChip(_ rect: NSRect) {
        if isRecording {
            NSColor.kauri(\.softHover).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6).fill()
            return
        }
        let edge = NSBezierPath(roundedRect: rect.insetBy(dx: 0.25, dy: 0.25), xRadius: 6, yRadius: 6)
        NSColor.kauri(\.surface).setFill()
        edge.fill()
        NSColor.kauri(\.separator).setStroke()
        edge.lineWidth = 0.5
        edge.stroke()
    }

    private func drawHint(_ text: String) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13),
            .foregroundColor: NSColor.kauri(\.text2)
        ]
        let size = (text as NSString).size(withAttributes: attributes)
        (text as NSString).draw(at: NSPoint(x: Self.inset + 6, y: (bounds.height - size.height) / 2), withAttributes: attributes)
    }

    // KeyHolder lays out its clear button while drawing, so it is placed here instead
    private func layoutClearButton() -> NSButton? {
        guard let button = subviews.lazy.compactMap({ $0 as? NSButton }).first else { return nil }
        let size: CGFloat = 16
        button.frame = NSRect(x: bounds.maxX - size - 8, y: (bounds.height - size) / 2, width: size, height: size)
        switch clearButtonMode {
        case .always: button.isHidden = false
        case .never: button.isHidden = true
        case .whenRecorded: button.isHidden = keyCombo == nil
        }
        return button
    }
}
