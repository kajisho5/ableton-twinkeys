#if os(macOS)
import SwiftUI

enum SettingsPage: CaseIterable, Identifiable {
    case cueKeys, live, qlab, desk, remote, pairing, updates, general
    var id: Self { self }
    static let windowSize = CGSize(width: 860, height: 600)

    func title(_ t: Strings) -> String {
        switch self {
        case .cueKeys: return t.cueKeysSection
        case .live: return t.livePage
        case .qlab: return t.qlabSection
        case .desk: return t.deskSection
        case .remote: return t.remotePage
        case .pairing: return t.pairingTitle
        case .updates: return t.updatesSection
        case .general: return t.generalSection
        }
    }

    func subtitle(_ t: Strings) -> String {
        switch self {
        case .qlab: return t.qlabSubtitle
        case .desk: return t.deskSubtitle
        default: return ""
        }
    }
}

/// The list of pages on the left, the chosen page on the right.
struct SettingsFrame<Content: View>: View {
    let t: Strings
    @Binding var page: SettingsPage
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 4) {
                ForEach(SettingsPage.allCases) { p in item(p) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 14)
            .frame(width: 190)
            .background(Theme.sidebar)
            Rectangle().fill(Theme.separator).frame(width: 1)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(page.title(t)).font(.system(size: Theme.pageTitle, weight: .bold)).accessibilityAddTraits(.isHeader)
                    let sub = page.subtitle(t)
                    if !sub.isEmpty {
                        Text(sub).font(.system(size: Theme.body)).foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 20)
                .padding(.bottom, 12)
                content
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(Theme.windowBackground)
        .foregroundStyle(Theme.textPrimary)
    }

    private func item(_ p: SettingsPage) -> some View {
        let on = p == page
        return Button { page = p } label: {
            Text(p.title(t))
                .font(.system(size: 13.5, weight: on ? .bold : .regular))
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: Theme.buttonRadius).fill(on ? Theme.sidebarSelection : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? AccessibilityTraits.isSelected : AccessibilityTraits())
    }
}

/// Pages made of the usual grouped boxes.
struct SettingsForm<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        Form { content }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .font(.system(size: Theme.body))
    }
}

/// The console page has its own layout (a table), without the boxes.
struct DeskSettingsScroll: View {
    let state: ViewState
    let actions: DeskSettingsActions
    var body: some View {
        ScrollView {
            DeskSettingsPage(state: state, actions: actions)
                .padding(.horizontal, 26)
                .padding(.top, 4)
                .padding(.bottom, 24)
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var page: SettingsPage
    @State private var seconds: Double = 10

    init(model: AppModel, page: SettingsPage = .cueKeys) {
        self.model = model
        _page = State(initialValue: page)
    }

    private var t: Strings { model.state.t }

    var body: some View {
        SettingsFrame(t: t, page: $page) {
            switch page {
            case .cueKeys: SettingsForm { CueKeySettings(model: model) }
            case .live: SettingsForm { LiveSettings(model: model) }
            case .qlab: SettingsForm { QLabSettingsSection(state: model.state, actions: model.qlabActions) }
            case .desk: DeskSettingsScroll(state: model.state, actions: model.deskActions)
            case .remote: SettingsForm { RemoteSettings(model: model) }
            case .pairing:
                SettingsForm {
                    Section { PairingPanel(state: model.state, actions: model.actions).padding(.vertical, 4) }
                }
            case .updates: SettingsForm { updates }
            case .general: SettingsForm { general }
            }
        }
        .frame(width: SettingsPage.windowSize.width, height: SettingsPage.windowSize.height)
        .onAppear { seconds = model.settings.autoNoteOffSeconds }
    }

    private var updates: some View {
        Section {
            CheckLine(title: t.autoUpdate, help: t.autoUpdateHelp,
                      isOn: Binding(get: { model.state.autoUpdate }, set: { model.setAutoUpdate($0) }))
            HStack {
                Text(updateLine).font(.system(size: Theme.caption)).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button(t.checkNow) { model.checkForUpdates() }
                    .buttonStyle(TKButtonStyle())
                    .disabled(model.state.update == .checking)
            }
        }
    }

    @ViewBuilder private var general: some View {
        Section(t.menuBarSection) {
            CheckLine(title: t.launchAtLogin, help: t.launchAtLoginHelp,
                      isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
            Toggle(t.menuBarOnly, isOn: Binding(get: { model.settings.menuBarOnly }, set: { model.setMenuBarOnly($0) }))
                .toggleStyle(TKCheckboxStyle())
        }
        Section {
            Picker(t.language, selection: Binding(get: { model.language }, set: { model.setLanguage($0) })) {
                ForEach(AppLanguage.allCases) { l in Text(t.languageName(l)).tag(l) }
            }
            Text(t.languageNote)
                .font(.system(size: Theme.caption)).foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        Section {
            Stepper(value: $seconds, in: 0...120, step: 1) {
                Text(seconds == 0 ? t.autoNoteOffDisabled : t.autoNoteOff(Int(seconds)))
            }
            .onChange(of: seconds) { if $0 != model.settings.autoNoteOffSeconds { model.setAutoNoteOff($0) } }
            .accessibilityHint(t.autoNoteOffHint)
            Text(t.autoNoteOffHelp)
                .font(.system(size: Theme.caption)).foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var updateLine: String {
        let s = model.state
        var line = t.currentVersion(s.appVersion)
        switch s.update {
        case .checking: line += "  ·  " + t.updateChecking
        case .upToDate: line += "  ·  " + t.updateUpToDate
        case .failed: line += "  ·  " + t.updateFailed
        case let .downloading(v): line += "  ·  " + t.updateDownloading(v)
        case let .ready(v): line += "  ·  " + t.updateReady(v)
        case let .manual(v, _): line += "  ·  " + t.updateManual(v)
        case .idle: break
        }
        return line
    }
}
#endif
