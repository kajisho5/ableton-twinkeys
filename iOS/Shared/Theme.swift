import SwiftUI

// The look decided in docs/design-review-2026-12.md (drawings: docs/design/review-2026-12/all-*.png).
// The screen is the script of the show. No colour while all is well: yellow is for what a person must
// notice, red only for the buttons that stop the sound. Track colours stay as thin lines.
// One place for the colours and the parts; compiled into the iPhone app and the Apple Watch app
// (iOS/Shared), so it uses SwiftUI only. Always dark: it is made for a dark stage.

enum TK {
    /// Background.
    static let ground = Color(tkRGB: 0x14161A)
    /// The row of the scene playing now, quiet buttons, cards.
    static let face = Color(tkRGB: 0x1D2025)
    /// What is pressed most (GO, cue keys) and what is selected.
    static let key = Color(tkRGB: 0x2A2E35)
    /// Thin lines.
    static let line = Color(tkRGB: 0x3A3F47)
    /// The edge of GO and of a clip that plays.
    static let edge = Color(tkRGB: 0x59606A)
    /// Names and numbers (15:1 on the ground).
    static let text = Color(tkRGB: 0xF1EFEA)
    /// Explanations (7.6:1 on the ground).
    static let sub = Color(tkRGB: 0xA3A8B0)
    /// Rows already played, buttons that cannot be pressed (5.3:1 on the ground).
    static let faint = Color(tkRGB: 0x868C95)
    /// No answer, not delivered, muted: a person must notice.
    static let warn = Color(tkRGB: 0xF2B33D)
    /// The ground of a warning.
    static let warnGround = Color(tkRGB: 0x33290F)
    /// Text on a button filled with `warn` (9.8:1).
    static let warnInk = Color(tkRGB: 0x1B1500)
    /// All Notes Off, PANIC. Nothing else is red.
    static let stop = Color(tkRGB: 0xEF5B5B)
    static let stopGround = Color(tkRGB: 0x3A1A1C)

    static let hairline: CGFloat = 1
    static let radius: CGFloat = 10
}

extension Color {
    /// 0xRRGGBB.
    init(tkRGB v: UInt32) {
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

// MARK: - Parts

/// "✓ Main" or, in yellow, "✕ Backup": the state in shape and words first, colour last.
struct MacState: View {
    let name: String
    let ok: Bool
    var style: Font.TextStyle = .subheadline
    var quiet = false
    /// What VoiceOver says instead of "connected" / "no answer".
    var spoken: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: ok ? "checkmark" : "xmark").font(.system(style, weight: .bold)).imageScale(.small)
            Text(name).font(.system(style, weight: quiet && ok ? .regular : .semibold))
        }
        .foregroundStyle(ok ? (quiet ? TK.sub : TK.text) : TK.warn)
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(spoken ?? (ok ? L.s("connected", "つながっています") : L.s("no answer", "応答なし")))
    }
}

/// How far the scene or cue has played (0...1).
struct TimeBar: View {
    var value: Double
    var height: CGFloat = 5

    var body: some View {
        let v = value.isFinite ? min(1, max(0, value)) : 0
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(TK.line)
                Capsule().fill(TK.text).frame(width: g.size.width * v)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

extension View {
    func tkPanel(radius: CGFloat = TK.radius, fill: Color = TK.face, stroke: Color = TK.line, lineWidth: CGFloat = TK.hairline) -> some View {
        background(RoundedRectangle(cornerRadius: radius).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(stroke, lineWidth: lineWidth))
    }

    /// The ground of the GO key.
    func goKey(enabled: Bool, radius: CGFloat) -> some View {
        tkPanel(radius: radius, fill: enabled ? TK.key : TK.face, stroke: enabled ? TK.edge : TK.line, lineWidth: enabled ? 1.5 : TK.hairline)
    }

    /// The ground of All Notes Off and PANIC.
    func stopKey(radius: CGFloat = TK.radius) -> some View {
        tkPanel(radius: radius, fill: TK.stopGround, stroke: TK.stop, lineWidth: 1.5)
    }
}

/// `.plain`: quiet button. `.on`: selected. `.stop`: All Notes Off. `.warn`: the one button of a warning.
struct TKButtonStyle: ButtonStyle {
    enum Kind { case plain, on, stop, warn }
    var kind: Kind = .plain
    var radius: CGFloat = TK.radius
    var minHeight: CGFloat = 44
    var padding: CGFloat = 14

    func makeBody(configuration: Configuration) -> some View {
        KeyBody(configuration: configuration, style: self)
    }

    /// A view of its own, so that `isEnabled` is read where the button is.
    private struct KeyBody: View {
        let configuration: ButtonStyleConfiguration
        let style: TKButtonStyle
        @Environment(\.isEnabled) private var isEnabled

        private var colors: (text: Color, fill: Color, line: Color) {
            guard isEnabled else { return (TK.faint, TK.face, TK.line) }
            switch style.kind {
            case .plain: return (TK.text, TK.face, TK.line)
            case .on: return (TK.text, TK.key, TK.edge)
            case .stop: return (TK.stop, TK.stopGround, TK.stop)
            case .warn: return (TK.warnInk, TK.warn, TK.warn)
            }
        }

        var body: some View {
            configuration.label
                .foregroundStyle(colors.text)
                .padding(.horizontal, style.padding)
                .frame(minHeight: style.minHeight)
                .tkPanel(radius: style.radius, fill: colors.fill, stroke: colors.line, lineWidth: style.kind == .stop ? 1.5 : TK.hairline)
                .opacity(configuration.isPressed ? 0.7 : 1)
                .contentShape(RoundedRectangle(cornerRadius: style.radius))
        }
    }
}
