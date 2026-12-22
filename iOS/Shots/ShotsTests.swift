import XCTest

/// Turns the iPad sideways, opens the installed app on each screen and saves pictures into SHOTS_DIR
/// (a folder of the Mac that runs the simulator; xcodebuild passes TEST_RUNNER_SHOTS_DIR on as SHOTS_DIR).
final class ShotsTests: XCTestCase {
    private let screens: [(name: String, arguments: [String])] = [
        ("show", ["-demo", "-pane", "go"]),
        ("mixer", ["-demo", "-pane", "mixer"]),
        ("settings", ["-demo", "-pane", "settings"]),
        ("backup-lost", ["-demo", "-pane", "go", "-fault", "backup"]),
        ("main-lost", ["-demo", "-pane", "go", "-fault", "main"]),
        ("setdiff", ["-demo", "-pane", "go", "-setdiff"]),
        ("qlab-show", ["-demo", "-target", "qlab", "-pane", "go"]),
        ("pair", []),
    ]

    @MainActor func testSideways() throws {
        let dir = try XCTUnwrap(ProcessInfo.processInfo.environment["SHOTS_DIR"], "SHOTS_DIR is not set")
        XCUIDevice.shared.orientation = .landscapeLeft
        for language in ["en", "ja"] {
            for screen in screens {
                let app = XCUIApplication(bundleIdentifier: "io.github.kajisho5.twinkeys.remote")
                app.launchArguments = ["-AppleLanguages", "(\(language))"] + screen.arguments
                app.launch()
                Thread.sleep(forTimeInterval: 2)
                // The point of this test: the picture really is of a sideways iPad.
                let size = app.windows.firstMatch.frame.size
                XCTAssertGreaterThan(size.width, size.height, "\(screen.name) is not sideways")
                let png = XCUIScreen.main.screenshot().pngRepresentation
                try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("iPad-Pro-13-landscape-\(screen.name)-\(language).png"))
                app.terminate()
            }
        }
    }
}
