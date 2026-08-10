import SwiftUI
import AppKit

@main
struct SnapshotRenderer {
    static func main() throws {
        let app = PomodoroState()
        if app.alertsEnabled { app.toggleAlerts() }

        app.items = [
            FocusItem(title: "Write transformation brief", sessions: 2),
            FocusItem(title: "Review delivery roadmap", sessions: 1),
            FocusItem(title: "Prepare team workshop", sessions: 0),
            FocusItem(title: "Clear priority messages", sessions: 1, isComplete: true)
        ]
        app.selectedItemID = app.items.first?.id
        app.sessionsToday = 4
        app.focusMinutes = 25
        app.restMinutes = 5
        app.secondsRemaining = 18 * 60 + 42
        app.currentQuote = "One focused interval is a vote for the future you want."
        if CommandLine.arguments.count > 2 && CommandLine.arguments[2] == "celebration" {
            app.lastCompletedPhase = .focus
            app.phase = .rest
            app.secondsRemaining = app.restMinutes * 60
            app.currentQuote = "Your goal is closer because you showed up for this interval."
            app.showingCelebration = true
        }

        let view = ContentView()
            .environmentObject(app)
            .frame(width: 1080, height: 720)

        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 1080, height: 720)
        hosting.layoutSubtreeIfNeeded()

        guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            fatalError("Could not create the preview bitmap")
        }
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            fatalError("Could not encode the preview")
        }
        try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
