import Foundation

@main
struct LogicTest {
    static func main() {
        let app = PomodoroState()
        if app.alertsEnabled { app.toggleAlerts() }

        app.items = [FocusItem(title: "Test focus session")]
        app.selectedItemID = app.items[0].id
        app.setFocusMinutes(5)
        app.setRestMinutes(1)
        app.secondsRemaining = 1
        app.start()
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))

        precondition(!app.isRunning, "Timer should stop at the interval boundary")
        precondition(app.phase == .rest, "A completed focus interval should prepare a rest interval")
        precondition(app.showingCelebration, "A quote card should appear after every interval")
        precondition(app.sessionsToday >= 1, "A completed focus interval should update daily progress")
        precondition(app.items[0].sessions == 1, "The selected task should receive the completed session")
        precondition(app.secondsRemaining == 60, "The configured rest interval should be ready")

        app.beginNextPhase()
        precondition(app.isRunning, "The next interval should start from the quote card")
        app.pause()

        app.addItem(title: "  Second task  ")
        precondition(app.items.first?.title == "Second task", "Task names should be cleaned when added")

        app.setCompletionSound(.shadowDojo)
        precondition(app.completionSound == .shadowDojo, "The selected completion sound should update")
        let restored = PomodoroState()
        precondition(restored.completionSound == .shadowDojo, "The selected completion sound should persist")

        let legacyData = Data("""
        {"items":[],"selectedItemID":null,"focusMinutes":25,"restMinutes":5,"sessionsToday":0,"sessionDate":"20000101","alertsEnabled":true}
        """.utf8)
        UserDefaults.standard.set(legacyData, forKey: "AvocadoFocus.savedData.v1")
        let migrated = PomodoroState()
        precondition(migrated.completionSound == .neonBrawler, "Existing saved data should receive the default completion sound")

        print("PASS: timer transition, quote card, task tracking, settings, sound selection, persistence, migration, and next interval controls")
    }
}
