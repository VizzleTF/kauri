//
//  SettingsLayout.swift
//
//  Settings in the greekbot style: a large page title, then inset grouped cards with a
//  caps title, rows divided by a hairline that starts at the text.
//

import SwiftUI

enum SettingsMetrics {
    static let contentWidth: CGFloat = 600
    static let rowInset: CGFloat = 20
}

extension String {
    /// Settings strings were grid labels ending in a colon; cards show them without it.
    var withoutTrailingColon: String {
        var text = trimmingCharacters(in: .whitespaces)
        while let last = text.last, last == ":" || last == "：" {
            text.removeLast()
        }
        return text.trimmingCharacters(in: .whitespaces)
    }
}

extension LocalizedStringResource {
    var label: String {
        String(localized: self).withoutTrailingColon
    }
}

/// Page: large title, an optional lead paragraph, then the cards.
struct SettingsPage<Content: View>: View {
    private let title: String
    private let lead: String?
    private let content: Content

    @Environment(\.palette)
    private var palette

    init(_ title: String, lead: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.lead = lead
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color(nsColor: palette.text))
                .padding(.horizontal, 4)
                .padding(.bottom, lead == nil ? 18 : 6)
                .accessibilityAddTraits(.isHeader)
            if let lead {
                Text(verbatim: lead)
                    .font(.system(size: 13))
                    .foregroundStyle(Color(nsColor: palette.text2))
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 18)
            }
            VStack(alignment: .leading, spacing: 20) {
                content
            }
        }
        .frame(width: SettingsMetrics.contentWidth, alignment: .leading)
        .padding(.top, 20)
        .padding(.horizontal, 24)
        .padding(.bottom, 28)
    }
}

/// Inset card with an optional caps title and a note under the rows.
struct SettingsCard<Content: View>: View {
    private let title: String?
    private let note: String?
    private let content: Content

    @Environment(\.palette)
    private var palette

    init(_ title: LocalizedStringResource? = nil, note: LocalizedStringResource? = nil, @ViewBuilder content: () -> Content) {
        self.init(verbatim: title?.label, note: note.map { String(localized: $0) }, content: content)
    }

    init(verbatim title: String?, note: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.note = note
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                SettingsCaption(title)
                    .padding(.horizontal, SettingsMetrics.rowInset)
                    .padding(.top, 16)
                    .padding(.bottom, 4)
            }
            _VariadicView.Tree(SeparatedRows(separator: Color(nsColor: palette.separator))) {
                content
            }
            if let note {
                Text(verbatim: note)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(nsColor: palette.text2))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, SettingsMetrics.rowInset)
                    .padding(.top, 2)
                    .padding(.bottom, 16)
            } else if title != nil {
                Spacer().frame(height: 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kauriCard()
    }
}

/// Caps section title: 11/600, letter-spaced, secondary text.
struct SettingsCaption: View {
    private let text: String

    @Environment(\.palette)
    private var palette

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(verbatim: text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .kerning(11 * 0.07)
            .foregroundStyle(Color(nsColor: palette.text2))
            .accessibilityAddTraits(.isHeader)
    }
}

/// Puts a hairline between the rows of a card, starting at the row text.
private struct SeparatedRows: _VariadicView_UnaryViewRoot {
    let separator: Color

    @Environment(\.displayScale)
    private var displayScale

    @ViewBuilder
    func body(children: _VariadicView.Children) -> some View {
        let lastID = children.last?.id
        VStack(alignment: .leading, spacing: 0) {
            ForEach(children) { child in
                child
                if child.id != lastID {
                    separator
                        .frame(height: 1 / displayScale)
                        .padding(.leading, SettingsMetrics.rowInset)
                }
            }
        }
    }
}

/// Row: label (with an optional secondary line) on the left, control on the right.
struct SettingsRow<Control: View>: View {
    private let label: String
    private let detail: String?
    private let control: Control

    @Environment(\.palette)
    private var palette

    init(_ label: LocalizedStringResource, detail: LocalizedStringResource? = nil, @ViewBuilder control: () -> Control) {
        self.init(verbatim: label.label, detail: detail.map { String(localized: $0) }, control: control)
    }

    init(verbatim label: String, detail: String? = nil, @ViewBuilder control: () -> Control) {
        self.label = label
        self.detail = detail
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 14) {
            SettingsRowLabel(label: label, detail: detail)
            Spacer(minLength: 0)
            control
                .padding(.vertical, 8)
        }
        .padding(.horizontal, SettingsMetrics.rowInset)
        .frame(minHeight: detail == nil ? 52 : 62)
    }
}

struct SettingsRowLabel: View {
    let label: String
    let detail: String?

    @Environment(\.palette)
    private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: label)
                .font(.system(size: 14))
                .foregroundStyle(Color(nsColor: palette.text))
            if let detail {
                Text(verbatim: detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(nsColor: palette.text2))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 10)
    }
}

/// Row with a switch, and optionally a control before it that the switch turns on.
struct SettingsToggle<Accessory: View>: View {
    private let label: String
    private let detail: String?
    @Binding
    private var isOn: Bool
    private let accessory: Accessory

    init(
        _ label: LocalizedStringResource,
        detail: LocalizedStringResource? = nil,
        isOn: Binding<Bool>,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.label = label.label
        self.detail = detail.map { String(localized: $0) }
        self._isOn = isOn
        self.accessory = accessory()
    }

    var body: some View {
        HStack(spacing: 12) {
            SettingsRowLabel(label: label, detail: detail)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            accessory
                .fixedSize()
                .dependent(on: isOn)
            Toggle(isOn: $isOn) {
                Text(verbatim: label)
            }
            .toggleStyle(KauriSwitchStyle())
        }
        .padding(.horizontal, SettingsMetrics.rowInset)
        .frame(minHeight: detail == nil ? 52 : 62)
    }
}

extension SettingsToggle where Accessory == EmptyView {
    init(_ label: LocalizedStringResource, detail: LocalizedStringResource? = nil, isOn: Binding<Bool>) {
        self.init(label, detail: detail, isOn: isOn) { EmptyView() }
    }
}

/// Free-form content padded like a row (lists, button groups).
struct SettingsBlock<Content: View>: View {
    private let top: CGFloat
    private let bottom: CGFloat
    private let content: Content

    init(top: CGFloat = 14, bottom: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.top = top
        self.bottom = bottom
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SettingsMetrics.rowInset)
            .padding(.top, top)
            .padding(.bottom, bottom)
    }
}

extension View {
    /// A surface card with the look's radius and, in Onyx, a hairline edge.
    func kauriCard(radius: CGFloat? = nil) -> some View {
        modifier(KauriCard(radius: radius))
    }

    /// Rows that depend on a switch fade when it is off.
    func dependent(on isEnabled: Bool) -> some View {
        disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.45)
    }
}

private struct KauriCard: ViewModifier {
    let radius: CGFloat?

    @Environment(\.palette)
    private var palette

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius ?? palette.cardRadius, style: .continuous)
        content
            .background(shape.fill(Color(nsColor: palette.surface)))
            .clipShape(shape)
            .overlay {
                if let edge = palette.edge {
                    shape.strokeBorder(Color(nsColor: edge), lineWidth: 1)
                }
            }
    }
}
