//
//  SettingsControls.swift
//
//  Controls in the greekbot style: iOS switches tinted green, capsule buttons,
//  pop-ups and fields on the soft surface.
//

import SwiftUI

/// An iOS-style switch tinted green. The label is only for accessibility.
struct KauriSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        KauriSwitchBody(configuration: configuration)
    }
}

private struct KauriSwitchBody: View {
    let configuration: ToggleStyleConfiguration

    @Environment(\.isEnabled)
    private var isEnabled

    var body: some View {
        KauriSwitch(isOn: configuration.$isOn)
            .contentShape(Capsule())
            .onTapGesture {
                guard isEnabled else { return }
                configuration.isOn.toggle()
            }
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }
            }
    }
}

struct KauriSwitch: View {
    @Binding
    var isOn: Bool

    @Environment(\.palette)
    private var palette

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(Color(nsColor: isOn ? palette.switchOn : palette.track))
            Circle()
                .fill(.white)
                .shadow(color: .black.opacity(0.2), radius: 2, y: 2)
                .padding(2)
        }
        .frame(width: 46, height: 28)
        .animation(.easeOut(duration: 0.15), value: isOn)
    }
}

/// Capsule buttons: the main action filled with the accent, others on the soft surface,
/// destructive ones in red on a red tint.
struct KauriButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
        case destructive
    }

    var kind: Kind = .secondary
    var small = false

    func makeBody(configuration: Configuration) -> some View {
        KauriButtonBody(configuration: configuration, kind: kind, small: small)
    }
}

private struct KauriButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: KauriButtonStyle.Kind
    let small: Bool

    @Environment(\.palette)
    private var palette
    @Environment(\.isEnabled)
    private var isEnabled
    @State
    private var isHovered = false

    private var fill: NSColor {
        switch kind {
        case .primary:
            palette.accent
        case .secondary:
            isHovered || configuration.isPressed ? palette.softHover : palette.surface2
        case .destructive:
            palette.badSoft
        }
    }

    private var foreground: NSColor {
        switch kind {
        case .primary: palette.onAccent
        case .secondary: palette.text
        case .destructive: palette.bad
        }
    }

    var body: some View {
        configuration.label
            .font(.system(size: small ? 12 : 14, weight: .semibold))
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(Color(nsColor: foreground))
            .padding(.horizontal, small ? 12 : 16)
            .frame(height: small ? 28 : 36)
            .background(Capsule().fill(Color(nsColor: fill)))
            .contentShape(Capsule())
            .opacity(!isEnabled ? 0.45 : configuration.isPressed && kind != .secondary ? 0.8 : 1)
            .onHover { isHovered = $0 }
    }
}

extension View {
    /// A field or pop-up on the soft surface, radius 10.
    func kauriField(height: CGFloat = 32) -> some View {
        modifier(KauriField(height: height))
    }

    /// The system placeholder is too faint on the soft fill, so the hint is drawn in secondary text.
    func kauriPrompt(_ text: String, isShown: Bool) -> some View {
        modifier(KauriPrompt(text: text, isShown: isShown))
    }
}

private struct KauriPrompt: ViewModifier {
    let text: String
    let isShown: Bool

    @Environment(\.palette)
    private var palette

    func body(content: Content) -> some View {
        content.overlay(alignment: .leading) {
            if isShown {
                Text(verbatim: text)
                    .foregroundStyle(Color(nsColor: palette.text2))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

private struct KauriField: ViewModifier {
    let height: CGFloat

    @Environment(\.palette)
    private var palette

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 10)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: Palette.smallRadius, style: .continuous)
                    .fill(Color(nsColor: palette.surface2))
            )
    }
}

/// A pop-up of choices on the soft surface. The menu itself stays native.
struct SettingsPopUp<Value: Hashable>: View {
    struct Option {
        let value: Value
        let title: String
        var image: NSImage?
    }

    @Binding
    var selection: Value
    let options: [Option]

    @Environment(\.palette)
    private var palette

    private var title: String {
        options.first { $0.value == selection }?.title ?? ""
    }

    var body: some View {
        Menu {
            Picker(selection: $selection) {
                ForEach(options.indices, id: \.self) { index in
                    let option = options[index]
                    if let image = option.image {
                        Label {
                            Text(verbatim: option.title)
                        } icon: {
                            Image(nsImage: image)
                        }
                        .tag(option.value)
                    } else {
                        Text(verbatim: option.title).tag(option.value)
                    }
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Text(verbatim: title)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .kauriField()
    }
}

/// Segmented control for a single choice: the chosen segment lifts onto a surface.
struct KauriSegmented<Value: Hashable>: View {
    @Binding
    var selection: Value
    let options: [(value: Value, title: String)]

    @Environment(\.palette)
    private var palette

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let isOn = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    // every segment as wide as the widest title
                    ZStack {
                        ForEach(options.indices, id: \.self) { other in
                            Text(verbatim: options[other].title)
                                .font(.system(size: 13, weight: other == index && !isOn ? .medium : .semibold))
                                .opacity(other == index ? 1 : 0)
                                .accessibilityHidden(other != index)
                        }
                    }
                    .foregroundStyle(Color(nsColor: palette.text))
                    .padding(.horizontal, 14)
                    .frame(height: 30)
                    .background {
                        if isOn {
                            Capsule()
                                .fill(Color(nsColor: palette.segmentOn))
                                .shadow(color: .black.opacity(0.14), radius: 1.5, y: 1)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(Color(nsColor: palette.surface2)))
        .animation(.easeOut(duration: 0.12), value: selection)
    }
}

/// Buttons in a row, stacked when they do not fit the width.
struct KauriButtonRow<Content: View>: View {
    @ViewBuilder
    let content: () -> Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8, content: content)
            VStack(alignment: .leading, spacing: 8, content: content)
        }
    }
}
