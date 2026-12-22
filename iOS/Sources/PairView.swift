import SwiftUI
import TwinKeysCore

/// First screen: pairing code, Macs nearby, and the 4-digit code while the Mac asks for approval.
/// On a wide screen the samples stand beside the pairing instead of under it.
struct PairView: View {
    @EnvironmentObject var model: RemoteModel
    @State private var code = ""
    @State private var invalid = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 760
            let columns = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 56)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 36))
            ScrollView {
                columns {
                    pairing.frame(maxWidth: 460)
                    samples.frame(maxWidth: 460)
                }
                .padding(.horizontal, 24).padding(.vertical, 32)
                .frame(maxWidth: .infinity, minHeight: wide ? geo.size.height : nil)
            }
        }
    }

    private var pairing: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L.s("Connect to a Mac", "Mac とつなぐ")).font(.largeTitle.weight(.bold)).foregroundStyle(TK.text)
                .accessibilityAddTraits(.isHeader)
            Text(L.s("Enter the same pairing code as TwinKeys on your Mac.", "Mac の TwinKeys と同じ合言葉を入れてください。"))
                .font(.subheadline).foregroundStyle(TK.sub)
            TextField("K7MQ2-WX9TP", text: $code)
                .font(.title.weight(.bold)).lineLimit(1).minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .foregroundStyle(TK.text)
                .padding(14)
                .tkPanel(radius: 14, stroke: invalid ? TK.warn : TK.edge, lineWidth: 1.5)
                .onSubmit(save)
                .onAppear { code = model.pairingCode }
                .accessibilityLabel(L.s("Pairing code", "合言葉"))
            if invalid {
                Text(L.s("10 letters and digits (no 0, 1, I, L or O).", "10文字の英数字です（0・1・I・L・O は使いません）。"))
                    .font(.footnote).foregroundStyle(TK.warn)
            }
            Button(action: save) { Text(L.s("Save", "保存")).font(.headline).frame(maxWidth: .infinity) }
                .buttonStyle(TKButtonStyle(kind: .on, minHeight: 50))
            statusBox
            if !model.macs.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text(L.s("Macs nearby", "近くの Mac")).font(.subheadline).foregroundStyle(TK.sub).padding(.bottom, 4)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(model.macs) { mac in
                        HStack {
                            Text(mac.id).font(.headline).foregroundStyle(TK.text).lineLimit(2)
                            Spacer(minLength: 12)
                            Button { model.connect(mac) } label: { Text(L.s("Connect", "接続")).font(.subheadline.weight(.semibold)) }
                                .buttonStyle(TKButtonStyle(kind: .on, padding: 20))
                                .disabled(model.pairingCode.isEmpty)
                        }
                        .frame(minHeight: 64)
                        .overlay(alignment: .bottom) { TK.line.frame(height: TK.hairline) }
                    }
                }
                .padding(.top, 10)
            }
        }
    }

    /// Without a Mac (App Review, or a first look): fictional data, nothing is sent.
    /// Two samples: Live (scenes and clips) or QLab (cue list and GO). docs/design-qlab-demo.md 3.
    private var samples: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.s("No Mac needed to try", "Mac がなくても試せます")).font(.subheadline).foregroundStyle(TK.sub)
                .accessibilityAddTraits(.isHeader)
            // One above the other with the largest text sizes.
            let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            row {
                sampleButton(target: .live, title: L.s("Live sample", "Live のサンプル"), note: L.s("Scenes and clips", "シーンとクリップ"))
                sampleButton(target: .qlab, title: L.s("QLab sample", "QLab のサンプル"), note: L.s("Cue list and GO", "キューの一覧と GO"))
            }
            .fixedSize(horizontal: false, vertical: true)
            Text(L.s("Made-up data. Nothing is sent to a Mac.", "架空のデータです。Mac には何も送りません。"))
                .font(.footnote).foregroundStyle(TK.sub)
        }
    }

    private func sampleButton(target: QLabTarget, title: String, note: String) -> some View {
        Button { model.startTrial(target: target) } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline).foregroundStyle(TK.text)
                Text(note).font(.footnote).foregroundStyle(TK.sub)
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .buttonStyle(TKButtonStyle(radius: 14, minHeight: 90, padding: 16))
        .accessibilityLabel(title)
        .accessibilityHint(L.s("Opens the app with made-up data. \(note).", "架空のデータで開きます。\(note)。"))
    }

    private func save() {
        invalid = !model.savePairingCode(code)
        if !invalid { code = model.pairingCode }
    }

    @ViewBuilder private var statusBox: some View {
        switch model.phase {
        case let .waitingForApproval(c):
            VStack(alignment: .leading, spacing: 8) {
                Text(L.s("Allow this iPhone on the Mac", "Mac の画面で許可してください")).font(.headline).foregroundStyle(TK.text)
                Text(L.s("Check that the Mac shows the same number", "Mac に出ている番号と同じか確かめてください"))
                    .font(.subheadline).foregroundStyle(TK.sub)
                Text(c.map { String($0) }.joined(separator: " "))
                    .font(.system(size: 44, weight: .bold)).monospacedDigit().foregroundStyle(TK.text)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(L.s("Code \(c)", "番号 \(c)"))
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .tkPanel(radius: 14, fill: TK.key, stroke: TK.edge)
        case let .connecting(name):
            Label(L.s("Connecting to \(name)…", "\(name) に接続中…"), systemImage: "antenna.radiowaves.left.and.right").foregroundStyle(TK.sub)
        case .searching:
            Label(L.s("Looking for TwinKeys on this network…", "このネットワークで TwinKeys を探しています…"), systemImage: "magnifyingglass").foregroundStyle(TK.sub)
        case .denied:
            Label(L.s("The Mac did not allow this iPhone.", "Mac で許可されませんでした。"), systemImage: "xmark.octagon").foregroundStyle(TK.warn)
        case let .failed(why):
            Label(why == "code" ? L.s("The pairing code does not match the Mac.", "合言葉が Mac と違います。")
                                : L.s("Connection lost. Retrying…", "接続が切れました。つなぎ直しています…"),
                  systemImage: "exclamationmark.triangle").foregroundStyle(TK.warn)
        default:
            EmptyView()
        }
    }
}
