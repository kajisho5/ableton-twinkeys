#if os(macOS)
import AppKit
import SwiftUI
import TwinKeysCore

/// Settings > Cue Keys (docs/design/cuekeys-settings-*.svg).
struct CueKeySettings: View {
    @ObservedObject var model: AppModel
    @State private var adding = false
    private var t: Strings { model.state.t }

    var body: some View {
        sendReceive
        Section {
            if !model.state.cueKeys.isEmpty {
                HStack(spacing: 12) {
                    Text(t.cueKeyColumn).frame(width: 84, alignment: .leading)
                    Text(t.cueMemoColumn).frame(maxWidth: .infinity, alignment: .leading)
                    Text(t.cueMidiColumn).frame(width: 84, alignment: .leading)
                    Color.clear.frame(width: 28, height: 1)
                }
                .font(.system(size: Theme.caption, weight: .semibold)).foregroundStyle(Theme.textSecondary)
                .accessibilityHidden(true)
                ForEach(model.state.cueKeys) { k in row(k) }
            }
            HStack(spacing: 12) {
                Button(t.addCueKey) { adding = true }
                    .buttonStyle(TKButtonStyle(kind: .primary))
                    .disabled(CueKey.freeNote(in: model.state.cueKeys) == nil)
                Button(t.addLettersAndDigits) { model.addCueKeys(CueKey.alphanumericKeyCodes) }
                    .buttonStyle(TKButtonStyle())
                    .disabled(CueKey.freeNote(in: model.state.cueKeys) == nil
                              || CueKey.alphanumericKeyCodes.allSatisfy { c in model.state.cueKeys.contains { $0.keycode == c } })
            }
            Text(CueKey.freeNote(in: model.state.cueKeys) == nil ? t.cueKeysFull : t.addCueKeyHint)
                .font(.system(size: Theme.caption)).foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sheet(isPresented: $adding) { AddCueKeySheet(model: model, onClose: { adding = false }) }
        Section {
            CheckLine(title: t.blockCueKeys, help: t.blockCueKeysHelp,
                      isOn: Binding(get: { model.state.blockCueKeys }, set: { model.setBlockCueKeys($0) }))
            if model.state.blockCueKeys && model.state.accessibility != .granted {
                Button(t.openAccessibilitySettings) { model.actions.openAccessibilitySettings() }
                    .buttonStyle(TKButtonStyle())
            }
        }
        permissions
    }

    /// What this Mac does (moved here from the main window).
    private var sendReceive: some View {
        Section(t.sendReceiveTitle) {
            CheckLine(title: t.sendMyKeys, help: t.sendMyKeysHint,
                      isOn: Binding(get: { model.state.sendKeys }, set: { model.actions.setSendKeys($0) }))
            CheckLine(title: t.receiveNotes, help: t.receiveNotesHint,
                      isOn: Binding(get: { model.state.receiveNotes }, set: { model.actions.setReceiveNotes($0) }))
            CheckLine(title: t.keyCapture, help: model.state.keyLine.text,
                      warning: model.state.keyLine.tone == .warning,
                      isOn: Binding(get: { model.state.keyCapture }, set: { model.actions.setKeyCapture($0) }))
                .help(t.keyCaptureHelp)
        }
    }

    /// What macOS allows on this Mac.
    private var permissions: some View {
        let s = model.state
        return Section(t.permissionsTitle) {
            switch s.inputMonitoring {
            case .granted: StatusLine(text: t.inputMonitoringAllowed, mark: true)
            case .denied: StatusLine(text: t.inputMonitoringNotAllowed, tone: .warning, mark: false)
            case .unknown: StatusLine(text: t.inputMonitoringChecking, tone: .quiet)
            }
            if s.inputMonitoring != .granted {
                HStack(spacing: 8) {
                    Button(t.checkAgain, action: model.actions.recheckPermissions).buttonStyle(TKButtonStyle())
                    Button(t.openSystemSettings, action: model.actions.openInputMonitoringSettings).buttonStyle(TKButtonStyle())
                        .accessibilityHint(t.openSystemSettingsHint)
                }
            }
            switch s.localNetwork {
            case .peersVisible: StatusLine(text: t.localNetworkVisible, mark: true)
            case .searching: StatusLine(text: t.localNetworkSearching, tone: .quiet)
            case .denied: StatusLine(text: t.localNetworkNotAllowed, tone: .warning, mark: false)
            }
            if s.blockCueKeys && !s.cueKeys.isEmpty && s.sendKeys {
                let ok = s.accessibility == .granted
                StatusLine(text: ok ? t.accessibilityAllowed : t.accessibilityNotAllowed, tone: ok ? .normal : .warning, mark: ok)
            }
        }
    }

    private func row(_ k: CueKey) -> some View {
        HStack(spacing: 12) {
            KeyCap(label: k.label)
                .frame(width: 84, alignment: .leading)
            MemoField(text: k.memo, placeholder: t.memoPlaceholder) { model.setCueMemo($0, for: k.keycode) }
                .accessibilityLabel(t.memoFor(k.label))
            Text("ch \(model.settings.midiChannel) · \(noteName(k.note))")
                .font(.system(size: Theme.caption)).monospacedDigit().foregroundStyle(Theme.textSecondary)
                .frame(width: 84, alignment: .leading)
            Button { model.removeCueKey(k.keycode) } label: { Image(systemName: "minus.circle") }
                .buttonStyle(TKTextButtonStyle())
                .frame(width: 28)
                .help(t.removeCueKey(k.label))
                .accessibilityLabel(t.removeCueKey(k.label))
        }
    }
}

/// A checkbox with a line of explanation under its name.
struct CheckLine: View {
    let title: String
    let help: String
    var warning = false
    let isOn: Binding<Bool>

    var body: some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(help).font(.system(size: Theme.caption)).foregroundStyle(warning ? Theme.warning : Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(TKCheckboxStyle())
    }
}

/// A text field that saves when editing ends (not on every keystroke).
private struct MemoField: View {
    let text: String
    let placeholder: String
    let onCommit: (String) -> Void
    @State private var value = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $value)
            .textFieldStyle(.plain)
            .focused($focused)
            .modifier(TKFieldBox(focused: focused))
            .onAppear { value = text }
            .onChange(of: text) { if !focused { value = $0 } }
            .onChange(of: focused) { if !$0 { onCommit(value) } }
            .onDisappear { if value != text { onCommit(value) } }     // Settings closed while typing
            .onSubmit { onCommit(value) }
    }
}

/// "Press the key to add" (docs/design/cuekeys-add-*.svg). While it is open, TwinKeys' own
/// key handling is paused so the key reaches this sheet and plays nothing.
struct AddCueKeySheet: View {
    @ObservedObject var model: AppModel
    let onClose: () -> Void
    @State private var monitor: Any?
    @State private var message: String?
    @State private var added: [String] = []
    private var t: Strings { model.state.t }

    var body: some View {
        VStack(spacing: 14) {
            Text(t.pressKeyToAdd).font(.system(size: 15, weight: .bold))
            Image(systemName: "keyboard")
                .font(.system(size: 26))
                .frame(width: 140, height: 44)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.groupBackground))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.buttonBorder, lineWidth: 1))
                .accessibilityHidden(true)
            Text(message ?? t.pressKeyHint)
                .font(.system(size: Theme.caption))
                .foregroundStyle(message == nil ? Theme.textSecondary : Theme.warning)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !added.isEmpty {
                StatusLine(text: t.addedKeys(added.joined(separator: "  ")), mark: true, bold: true)
            }
            HStack {
                Spacer()
                Button(t.done, action: close).buttonStyle(TKButtonStyle(kind: .primary))
            }
        }
        .padding(20)
        .frame(width: 400)
        .background(Theme.windowBackground)
        .foregroundStyle(Theme.textPrimary)
        .onAppear(perform: begin)
        .onDisappear(perform: end)
    }

    private func begin() {
        model.setRecordingCueKey(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
            // Only keys typed into this sheet; shortcuts (⌃⌘P All Notes Off, ⌘Q…) keep working.
            guard event.window?.isSheet == true, mods.isEmpty else { return event }
            // Every key (Esc too) is a candidate; Cancel is clicked with the mouse.
            let code = event.keyCode
            if let existing = model.state.cueKeys.first(where: { $0.keycode == code }) {
                message = t.keyAlreadyUsed(existing.label)
                return nil
            }
            if KeyNames.isModifier(code) { return nil }
            guard CueKey.freeNote(in: model.state.cueKeys) != nil else { message = t.cueKeysFull; return nil }
            model.addCueKey(code)
            // Stay open: several keys can be added one after another.
            message = nil
            added.append(KeyNames.label(for: code))
            return nil
        }
    }

    private func end() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        model.setRecordingCueKey(false)
    }

    private func close() { end(); onClose() }
}
#endif
