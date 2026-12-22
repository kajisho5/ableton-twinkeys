#if os(macOS)
import SwiftUI

/// Push button: at least 28 pt high, shows hover, pressed and focused states.
struct TKButtonStyle: ButtonStyle {
    enum Kind {
        case normal, primary
        /// Red: only for the button that stops the sound.
        case stop
    }
    var kind: Kind = .normal

    func makeBody(configuration: Configuration) -> some View {
        TKButtonBody(configuration: configuration, kind: kind)
    }
}

private struct TKButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: TKButtonStyle.Kind
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.buttonRadius)
        configuration.label
            .font(.system(size: Theme.body, weight: .semibold))
            .foregroundStyle(labelColor)
            .lineLimit(1)
            .padding(.horizontal, kind == .stop ? 16 : 14)
            .frame(minWidth: Theme.controlHeight, minHeight: kind == .stop ? 32 : Theme.controlHeight)
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(border, lineWidth: 1))
            // Keyboard focus ring (Full Keyboard Access / Tab navigation).
            .overlay(
                RoundedRectangle(cornerRadius: Theme.buttonRadius + 2)
                    .strokeBorder(Color(nsColor: .keyboardFocusIndicatorColor), lineWidth: 3)
                    .padding(-3)
                    .opacity(isFocused ? 1 : 0)
            )
            .contentShape(shape)
            .onHover { hovering = $0 }
    }

    private var active: Bool { isEnabled && (hovering || configuration.isPressed) }

    private var labelColor: Color {
        guard isEnabled else { return Theme.textSecondary }
        switch kind {
        case .normal: return Theme.textPrimary
        case .primary: return Theme.windowBackground
        case .stop: return Theme.stop
        }
    }

    private var fill: Color {
        guard isEnabled else { return Theme.windowBackground }
        switch kind {
        case .normal: return !active ? Theme.buttonBackground : configuration.isPressed ? Theme.buttonPressed : Theme.buttonHover
        case .primary: return Theme.textPrimary.opacity(!active ? 1 : configuration.isPressed ? 0.8 : 0.9)
        case .stop: return active ? Theme.stopHover : Theme.stopBackground
        }
    }

    private var border: Color {
        guard isEnabled else { return Theme.separator }
        switch kind {
        case .normal: return Theme.buttonBorder
        case .primary: return .clear
        case .stop: return Theme.stop
        }
    }
}

/// Text button inside a table row ("Remove"): no box, but a 28 pt high target.
struct TKTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: Theme.body))
            .foregroundStyle(configuration.isPressed ? Theme.textPrimary : Theme.textSecondary)
            .lineLimit(1)
            .padding(.horizontal, 4)
            .frame(minWidth: Theme.controlHeight, minHeight: Theme.controlHeight)
            .contentShape(Rectangle())
    }
}

/// On/off switch without the system's accent color. The label is for VoiceOver and the tooltip only.
struct TKSwitchStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(configuration.isOn ? Theme.textPrimary : Theme.separator)
                .overlay(Capsule().strokeBorder(configuration.isOn ? .clear : Theme.buttonBorder, lineWidth: 1))
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle()
                        .fill(configuration.isOn ? Theme.windowBackground : Theme.textSecondary)
                        .frame(width: 18, height: 18)
                        .padding(3)
                }
                .frame(width: 42, height: 24)
                .frame(minHeight: Theme.controlHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.5)
        // A system style here: this style would call itself again.
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.checkbox)
        }
    }
}

/// Checkbox without the system's accent color; the whole line is the target.
struct TKCheckboxStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: 15))
                    .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.textSecondary)
                configuration.label
                    .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            .frame(minHeight: Theme.controlHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // A system style here: this style would call itself again.
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.checkbox)
        }
    }
}

/// Every text field and pop-up button: the same height, fill and border.
struct TKFieldBox: ViewModifier {
    var focused = false
    var quiet = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.buttonRadius)
        content
            .padding(.horizontal, 8)
            .frame(minHeight: Theme.controlHeight)
            .background(shape.fill(quiet ? Color.clear : Theme.groupBackground))
            .overlay(shape.strokeBorder(focused ? Theme.textPrimary : quiet ? Theme.separator : Theme.buttonBorder,
                                        lineWidth: focused ? 2 : 1))
    }
}

/// The same for a field that has no focus state of its own.
private struct TKField: ViewModifier {
    @FocusState private var focused: Bool
    func body(content: Content) -> some View {
        content.textFieldStyle(.plain).focused($focused).modifier(TKFieldBox(focused: focused))
    }
}

extension View {
    func tkField() -> some View { modifier(TKField()) }
}

/// A key as it is printed on the keyboard.
struct KeyCap: View {
    let label: String
    var body: some View {
        Text(label)
            .font(.system(size: 12.5, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(minWidth: 28, minHeight: 26)
            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.groupBackground))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.buttonBorder, lineWidth: 1))
    }
}

/// ✓ or ×. The text next to it always says the same in words, so VoiceOver skips the mark.
struct StatusMark: View {
    let ok: Bool
    var size: CGFloat = 11
    var body: some View {
        Image(systemName: ok ? "checkmark" : "xmark")
            .font(.system(size: size, weight: .bold))
            .accessibilityHidden(true)
    }
}

/// One status line in Settings: the mark (none while nothing is wrong or known) and a sentence.
struct StatusLine: View {
    let text: String
    var tone: Tone = .normal
    var mark: Bool?
    var bold = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let mark { StatusMark(ok: mark) }
            Text(text).font(.system(size: Theme.body, weight: bold ? .semibold : .regular))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(tone.color)
        .accessibilityElement(children: .combine)
    }
}

extension Tone {
    var color: Color {
        switch self {
        case .normal: return Theme.textPrimary
        case .quiet: return Theme.textSecondary
        case .warning: return Theme.warning
        }
    }
}

/// Box in the main window: something needs attention (yellow, ×) or is good to know (no color).
struct Notice<Buttons: View>: View {
    let title: String
    var lines: [NoticeLine] = []
    var warning = true
    @ViewBuilder let buttons: Buttons

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.groupRadius)
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) { texts; Spacer(minLength: 0); buttonRow }
            VStack(alignment: .leading, spacing: 8) { texts; buttonRow }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(warning ? Theme.warningBackground : Theme.groupBackground))
        .overlay(shape.strokeBorder(warning ? Theme.warning : Theme.separator, lineWidth: 1))
    }

    private var buttonRow: some View { HStack(spacing: 8) { buttons } }

    private var texts: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if warning { StatusMark(ok: false, size: 12).foregroundStyle(Theme.warning) }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: Theme.cellText, weight: .bold))
                    .foregroundStyle(warning ? Theme.warning : Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line.text).font(.system(size: Theme.body))
                        .foregroundStyle(line.warning ? Theme.warning : warning ? Theme.textPrimary : Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct NoticeLine {
    var text: String
    var warning = false
}

/// 1 pt line between rows.
struct Hairline: View {
    var body: some View { Rectangle().fill(Theme.separator).frame(height: 1).accessibilityHidden(true) }
}

/// Opens the Settings window (macOS 13 has no SettingsLink).
struct SettingsButton<Label: View>: View {
    let open: () -> Void
    @ViewBuilder let label: Label
    var body: some View {
        if #available(macOS 14, *) {
            SettingsLink { label }
        } else {
            Button(action: open) { label }
        }
    }
}
#endif
