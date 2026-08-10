import SwiftUI
import AppKit

@main
struct WidgetSnapshotRenderer {
    static func main() throws {
        let app = PomodoroState()
        if app.alertsEnabled { app.toggleAlerts() }
        app.items = [FocusItem(title: "Write transformation brief", sessions: 2)]
        app.selectedItemID = app.items.first?.id
        let mode = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "quarter"
        switch mode {
        case "half": app.secondsRemaining = 12 * 60 + 30
        case "nearend": app.secondsRemaining = 2 * 60 + 30
        default: app.secondsRemaining = 18 * 60 + 42
        }
        app.widgetHovered = mode == "hover"

        let showcase = ZStack {
            Color(hex: 0x30385F)

            Canvas { context, size in
                var x: CGFloat = 0
                while x < size.width {
                    context.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(Color.arcadeCyan.opacity(0.06)))
                    x += 32
                }
                var y: CGFloat = 0
                while y < size.height {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(Color.arcadeCyan.opacity(0.06)))
                    y += 32
                }
            }

            DesktopWidgetView()
                .environmentObject(app)
        }
        .frame(width: 620, height: 420)

        let hosting = NSHostingView(rootView: showcase)
        hosting.frame = NSRect(x: 0, y: 0, width: 620, height: 420)
        hosting.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        hosting.layoutSubtreeIfNeeded()

        guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            fatalError("Could not create the widget preview")
        }
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            fatalError("Could not encode the widget preview")
        }
        try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
