import SwiftUI
import TwinKeysCore

@main
struct TwinKeysRemoteApp: App {
    /// `-demo` shows fictional sample data (for screenshots and checks without a Mac).
    @StateObject private var model = RemoteModel(demo: ProcessInfo.processInfo.arguments.contains("-demo"))
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .onAppear {
                    model.startBrowsing()
                    WatchLink.shared.start(model)    // 2.3 Apple Watch (WatchLink.swift)
                    // `-landscape` turns the window sideways (iPhone screenshots on CI; an iPad ignores it,
                    // iOS/Shots turns that one).
                    if ProcessInfo.processInfo.arguments.contains("-landscape") {
                        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { _ in }
                        }
                    }
                }
                .onChange(of: scenePhase) { p in if p == .active { model.appBecameActive() } }
        }
    }
}

/// Texts in English and Japanese (follows the iPhone's language).
enum L {
    static let ja = Locale.preferredLanguages.first?.hasPrefix("ja") ?? false
    static func s(_ en: String, _ jp: String) -> String { ja ? jp : en }
}

extension Color {
    init(hex: String) {
        var v: UInt64 = 0x888888
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        if h.count == 6 { Scanner(string: h).scanHexInt64(&v) }
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Picks the layout from the space available (never from the device model or orientation name),
/// as Apple asks for iPhone Duo and resizable windows. `wide` is the iPad's main layout (sideways);
/// `medium` is an upright iPad or a smaller window.
enum LayoutClass {
    case narrowPortrait, narrowLandscape, medium, wide
    static func of(_ size: CGSize) -> LayoutClass {
        if size.width >= 1000 && size.width > size.height { return .wide }
        if size.width >= 600 && size.height >= 500 { return .medium }
        if size.width > size.height { return .narrowLandscape }
        return .narrowPortrait
    }
}

struct RootView: View {
    @EnvironmentObject var model: RemoteModel

    var body: some View {
        Group {
            // One MainView for every phase of a show: written once per phase, SwiftUI would rebuild it at
            // each drop and reconnect, which closes the switch-to-backup sheet under the finger.
            if model.showsMain { MainView() } else { PairView() }
        }
        .background(TK.ground.ignoresSafeArea())
        // Always dark, also with the iPhone in Light Mode: the app is used on dark stages.
        .preferredColorScheme(.dark)
        .tint(TK.text)
    }
}
