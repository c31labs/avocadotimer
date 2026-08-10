import SwiftUI
import AppKit
import UserNotifications

// MARK: Data

enum FocusPhase: String, Codable {
    case focus
    case rest
}

enum CompletionSound: String, CaseIterable, Codable, Identifiable {
    case neonBrawler
    case goldenQuest
    case turboCircuit
    case pixelChampion
    case shadowDojo

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .neonBrawler: return "NEON BRAWLER"
        case .goldenQuest: return "GOLDEN QUEST"
        case .turboCircuit: return "TURBO CIRCUIT"
        case .pixelChampion: return "PIXEL CHAMPION"
        case .shadowDojo: return "SHADOW DOJO"
        }
    }

    var description: String {
        switch self {
        case .neonBrawler: return "SIDE SCROLLING VICTORY"
        case .goldenQuest: return "FANTASY HERO FANFARE"
        case .turboCircuit: return "ARCADE RACING BURST"
        case .pixelChampion: return "BRIGHT WIN SCREEN"
        case .shadowDojo: return "NINJA ARCADE STING"
        }
    }

    var filename: String {
        switch self {
        case .neonBrawler: return "NeonBrawler.wav"
        case .goldenQuest: return "GoldenQuest.wav"
        case .turboCircuit: return "TurboCircuit.wav"
        case .pixelChampion: return "PixelChampion.wav"
        case .shadowDojo: return "ShadowDojo.wav"
        }
    }

    var resourceName: String {
        String(filename.dropLast(4))
    }
}

struct FocusItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var sessions: Int = 0
    var isComplete: Bool = false
}

private struct SavedFocusData: Codable {
    var items: [FocusItem]
    var selectedItemID: UUID?
    var focusMinutes: Int
    var restMinutes: Int
    var sessionsToday: Int
    var sessionDate: String
    var alertsEnabled: Bool
    var completionSoundID: String?
}

final class PomodoroState: ObservableObject {
    @Published var items: [FocusItem] = []
    @Published var selectedItemID: UUID?
    @Published var focusMinutes = 25
    @Published var restMinutes = 5
    @Published var sessionsToday = 0
    @Published var alertsEnabled = true
    @Published var completionSound: CompletionSound = .neonBrawler

    @Published var phase: FocusPhase = .focus
    @Published var secondsRemaining = 25 * 60
    @Published var isRunning = false
    @Published var currentQuote = "Choose one task. Give it your whole attention."
    @Published var showingCelebration = false
    @Published var lastCompletedPhase: FocusPhase = .focus
    @Published var draftTitle = ""
    @Published var widgetHovered = false

    private var timer: Timer?
    private var targetEndDate: Date?
    private var activeSound: NSSound?
    private let storageKey = "AvocadoFocus.savedData.v1"

    private let quotes = [
        "Small, steady progress becomes remarkable work.",
        "Give this task your full attention. The rest can wait.",
        "One focused interval is a vote for the future you want.",
        "Protect the next few minutes. They belong to your goal.",
        "You do not need perfect conditions. Begin with what you have.",
        "Clarity grows when you stay with the work.",
        "The next useful action is enough for now.",
        "Your attention is powerful. Spend it with intention.",
        "A calm mind can still do ambitious work.",
        "Return to the task. Progress is waiting there.",
        "Make this interval count, then let yourself rest.",
        "Consistency turns ordinary minutes into meaningful results.",
        "Focus on the craft. The outcome will follow.",
        "You are building momentum one honest effort at a time.",
        "Let the noise fade. This work deserves your best attention.",
        "A finished step creates space for the next one.",
        "Be patient with the process and persistent with the practice.",
        "Your goal is closer because you showed up for this interval.",
        "Rest is part of excellent work. Take it without guilt.",
        "Breathe, reset, and return with purpose."
    ]

    init() {
        load()
        secondsRemaining = focusMinutes * 60
    }

    deinit {
        timer?.invalidate()
    }

    var activeItem: FocusItem? {
        items.first(where: { $0.id == selectedItemID })
    }

    var activeItemTitle: String {
        activeItem?.title ?? "Choose a task to begin"
    }

    var totalSeconds: Int {
        max(1, (phase == .focus ? focusMinutes : restMinutes) * 60)
    }

    var progress: Double {
        min(1, max(0, 1 - Double(secondsRemaining) / Double(totalSeconds)))
    }

    var timeText: String {
        let minutes = secondsRemaining / 60
        let seconds = secondsRemaining % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var phaseTitle: String {
        phase == .focus ? "FOCUS TIME" : "REST TIME"
    }

    var primaryButtonTitle: String {
        if isRunning { return "PAUSE" }
        if secondsRemaining < totalSeconds { return "RESUME" }
        return phase == .focus ? "START FOCUS" : "START REST"
    }

    var celebrationTitle: String {
        lastCompletedPhase == .focus ? "FOCUS COMPLETE" : "REST COMPLETE"
    }

    var nextPhaseButtonTitle: String {
        phase == .rest ? "START REST" : "START FOCUS"
    }

    func addItem(title: String) {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        let item = FocusItem(title: cleaned)
        items.insert(item, at: 0)
        selectedItemID = item.id
        save()
    }

    func selectItem(_ item: FocusItem) {
        selectedItemID = item.id
        save()
    }

    func toggleItemComplete(_ item: FocusItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isComplete.toggle()
        save()
    }

    func removeItem(_ item: FocusItem) {
        items.removeAll(where: { $0.id == item.id })
        if selectedItemID == item.id {
            selectedItemID = items.first(where: { !$0.isComplete })?.id ?? items.first?.id
        }
        save()
    }

    func setFocusMinutes(_ value: Int) {
        focusMinutes = min(120, max(5, value))
        if phase == .focus && !isRunning {
            secondsRemaining = focusMinutes * 60
        }
        save()
    }

    func setRestMinutes(_ value: Int) {
        restMinutes = min(60, max(1, value))
        if phase == .rest && !isRunning {
            secondsRemaining = restMinutes * 60
        }
        save()
    }

    func toggleAlerts() {
        alertsEnabled.toggle()
        if alertsEnabled { requestNotificationPermission() }
        save()
    }

    func setCompletionSound(_ sound: CompletionSound) {
        completionSound = sound
        save()
    }

    func previewCompletionSound() {
        playSound(completionSound)
    }

    func prepareNotifications() {
        requestNotificationPermission()
    }

    func toggleTimer() {
        isRunning ? pause() : start()
    }

    func start() {
        guard secondsRemaining > 0 else { return }
        isRunning = true
        targetEndDate = Date().addingTimeInterval(TimeInterval(secondsRemaining))
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func pause() {
        tick(updateCompletion: false)
        isRunning = false
        timer?.invalidate()
        timer = nil
        targetEndDate = nil
    }

    func resetCurrentPhase() {
        pause()
        secondsRemaining = totalSeconds
    }

    func skipToNextPhase() {
        pause()
        phase = phase == .focus ? .rest : .focus
        secondsRemaining = totalSeconds
    }

    func beginNextPhase() {
        showingCelebration = false
        start()
    }

    func dismissCelebration() {
        showingCelebration = false
    }

    private func tick(updateCompletion: Bool = true) {
        guard isRunning, let targetEndDate else { return }
        let remaining = max(0, Int(ceil(targetEndDate.timeIntervalSinceNow)))
        secondsRemaining = remaining
        if remaining == 0 && updateCompletion {
            completeCurrentPhase()
        }
    }

    private func completeCurrentPhase() {
        timer?.invalidate()
        timer = nil
        targetEndDate = nil
        isRunning = false

        let completedPhase = phase
        lastCompletedPhase = completedPhase
        if completedPhase == .focus {
            sessionsToday += 1
            if let selectedItemID,
               let index = items.firstIndex(where: { $0.id == selectedItemID }) {
                items[index].sessions += 1
            }
        }

        currentQuote = quotes.randomElement() ?? quotes[0]
        phase = completedPhase == .focus ? .rest : .focus
        secondsRemaining = totalSeconds
        showingCelebration = true
        save()

        if alertsEnabled {
            playSound(completionSound)
        }
        sendCompletionNotification()
    }

    private func requestNotificationPermission() {
        guard alertsEnabled else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func sendCompletionNotification() {
        guard alertsEnabled else { return }
        let content = UNMutableNotificationContent()
        content.title = lastCompletedPhase == .focus ? "Focus complete" : "Rest complete"
        content.body = currentQuote
        content.sound = UNNotificationSound(
            named: UNNotificationSoundName(rawValue: completionSound.filename)
        )
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    private func playSound(_ sound: CompletionSound) {
        activeSound?.stop()
        guard let url = Bundle.main.url(forResource: sound.resourceName, withExtension: "wav"),
              let player = NSSound(contentsOf: url, byReference: false) else {
            NSSound(named: NSSound.Name("Glass"))?.play()
            return
        }
        player.volume = 0.72
        activeSound = player
        player.play()
    }

    private static func dateKey() -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_AU")
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: Date())
    }

    private func save() {
        let data = SavedFocusData(
            items: items,
            selectedItemID: selectedItemID,
            focusMinutes: focusMinutes,
            restMinutes: restMinutes,
            sessionsToday: sessionsToday,
            sessionDate: Self.dateKey(),
            alertsEnabled: alertsEnabled,
            completionSoundID: completionSound.rawValue
        )
        if let encoded = try? JSONEncoder().encode(data) {
            UserDefaults.standard.set(encoded, forKey: storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode(SavedFocusData.self, from: data) else {
            items = [FocusItem(title: "Plan the day")]
            selectedItemID = items.first?.id
            return
        }
        items = saved.items
        selectedItemID = saved.selectedItemID
        focusMinutes = min(120, max(5, saved.focusMinutes))
        restMinutes = min(60, max(1, saved.restMinutes))
        alertsEnabled = saved.alertsEnabled
        completionSound = saved.completionSoundID.flatMap(CompletionSound.init(rawValue:)) ?? .neonBrawler
        sessionsToday = saved.sessionDate == Self.dateKey() ? saved.sessionsToday : 0
        if selectedItemID == nil || !items.contains(where: { $0.id == selectedItemID }) {
            selectedItemID = items.first?.id
        }
    }
}

// MARK: Visual system

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 8) & 0xff) / 255,
            blue: Double(hex & 0xff) / 255,
            opacity: opacity
        )
    }

    static let arcadeInk = Color(hex: 0x11152E)
    static let arcadePanel = Color(hex: 0x1B2142)
    static let arcadePanelLight = Color(hex: 0x242B52)
    static let arcadeCream = Color(hex: 0xFFF2C2)
    static let arcadeLime = Color(hex: 0xB8F03D)
    static let arcadeGreen = Color(hex: 0x57C95F)
    static let arcadeDeepGreen = Color(hex: 0x26885A)
    static let arcadePit = Color(hex: 0xF18F3B)
    static let arcadePitDark = Color(hex: 0xA84735)
    static let arcadePink = Color(hex: 0xFF5E9D)
    static let arcadeCyan = Color(hex: 0x4DE3E8)
    static let arcadeMuted = Color(hex: 0x8790BA)
}

private struct PixelPanel: ViewModifier {
    var accent: Color = .arcadeMuted

    func body(content: Content) -> some View {
        content
            .background(Color.arcadePanel)
            .overlay(
                Rectangle()
                    .stroke(Color.black.opacity(0.42), lineWidth: 5)
                    .padding(2)
            )
            .overlay(
                Rectangle()
                    .stroke(accent.opacity(0.62), lineWidth: 2)
            )
            .background(
                Rectangle()
                    .fill(Color.black.opacity(0.28))
                    .offset(x: 6, y: 6)
            )
    }
}

private extension View {
    func pixelPanel(accent: Color = .arcadeMuted) -> some View {
        modifier(PixelPanel(accent: accent))
    }
}

private struct ArcadeButtonStyle: ButtonStyle {
    var colour: Color = .arcadeLime

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .black, design: .monospaced))
            .tracking(1.3)
            .foregroundColor(.arcadeInk)
            .padding(.horizontal, 19)
            .frame(height: 43)
            .background(configuration.isPressed ? colour.opacity(0.72) : colour)
            .overlay(Rectangle().stroke(Color.arcadeCream.opacity(0.82), lineWidth: 2))
            .background(
                Rectangle()
                    .fill(Color.black.opacity(0.75))
                    .offset(x: configuration.isPressed ? 2 : 5, y: configuration.isPressed ? 2 : 5)
            )
            .offset(x: configuration.isPressed ? 3 : 0, y: configuration.isPressed ? 3 : 0)
    }
}

private struct SmallArcadeButtonStyle: ButtonStyle {
    var colour: Color = .arcadePanelLight
    var foreground: Color = .arcadeCream

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .tracking(0.8)
            .foregroundColor(foreground)
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background(configuration.isPressed ? colour.opacity(0.7) : colour)
            .overlay(Rectangle().stroke(Color.arcadeMuted.opacity(0.8), lineWidth: 1))
    }
}

struct PixelAvocadoView: View {
    let isRunning: Bool
    let countdownProgress: Double?
    let countdownLabel: String?

    private let columns = 25
    private let rows = 29
    private let bodyBounds: [(Int, Int)] = [
        (-1, -1), (-1, -1), (-1, -1),
        (11, 13), (10, 14), (9, 15), (8, 16), (8, 16),
        (7, 17), (6, 18), (6, 18), (5, 19), (5, 19),
        (4, 20), (4, 20), (3, 21), (3, 21), (2, 22),
        (2, 22), (2, 22), (2, 22), (3, 21), (3, 21),
        (4, 20), (4, 20), (5, 19), (6, 18), (8, 16),
        (10, 14)
    ]

    init(isRunning: Bool, countdownProgress: Double? = nil, countdownLabel: String? = nil) {
        self.isRunning = isRunning
        self.countdownProgress = countdownProgress
        self.countdownLabel = countdownLabel
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isRunning)) { timeline in
            GeometryReader { geometry in
                let pixel = floor(min(geometry.size.width / CGFloat(columns), geometry.size.height / CGFloat(rows)))
                let artWidth = pixel * CGFloat(columns)
                let artHeight = pixel * CGFloat(rows)
                let originX = (geometry.size.width - artWidth) / 2
                let originY = (geometry.size.height - artHeight) / 2

                Canvas { context, _ in
                    for row in 0..<rows {
                        for column in 0..<columns {
                            guard let colour = pixelColour(row: row, column: column) else { continue }
                            let rect = CGRect(
                                x: originX + CGFloat(column) * pixel,
                                y: originY + CGFloat(row) * pixel,
                                width: pixel + 0.5,
                                height: pixel + 0.5
                            )
                            context.fill(Path(rect), with: .color(colour))
                        }
                    }
                }
            }
            .offset(y: isRunning ? sin(timeline.date.timeIntervalSinceReferenceDate * 4.6) * 3 : 0)
        }
        .accessibilityLabel(countdownLabel == nil ? "A cheerful pixel art avocado" : "Avocado timer showing \(countdownLabel ?? "")")
    }

    private func pixelColour(row: Int, column: Int) -> Color? {
        if let leaf = leafRange(row: row), leaf.contains(column), !isBody(row: row, column: column) {
            let edge = column == leaf.lowerBound || column == leaf.upperBound || row == 0
            if edge { return Color(hex: 0x14534C) }
            return column >= 15 ? Color(hex: 0x35A967) : Color(hex: 0x62D766)
        }

        guard let range = bodyRange(row: row), range.contains(column) else { return nil }

        let boundary = !isBody(row: row - 1, column: column)
            || !isBody(row: row + 1, column: column)
            || !isBody(row: row, column: column - 1)
            || !isBody(row: row, column: column + 1)
        let edgeDepth = min(column - range.lowerBound, range.upperBound - column)

        var colour: Color
        if boundary {
            colour = Color(hex: 0x123F46)
        } else if edgeDepth == 1 {
            colour = column > 12 ? Color(hex: 0x248857) : Color(hex: 0x3DBD62)
        } else if column >= 18 {
            colour = Color(hex: 0x79D747)
        } else if column <= 8 && row <= 20 && (row + column) % 3 != 0 {
            colour = Color(hex: 0xD4F84F)
        } else {
            colour = Color(hex: 0xB7ED3D)
        }

        let dx = Double(column) - 12.0
        let dy = Double(row) - 20.0
        let pitDistance = (dx * dx) / 43.0 + (dy * dy) / 28.0
        if pitDistance <= 1 {
            if pitDistance > 0.70 {
                colour = Color(hex: 0xA94A34)
            } else if pitDistance <= 0.43, let countdownProgress {
                colour = isConsumed(dx: dx, dy: dy, progress: countdownProgress)
                    ? Color(hex: 0x743A3B)
                    : Color(hex: 0xFFE36A)
            } else if pitDistance <= 0.58, countdownProgress != nil {
                colour = Color(hex: 0xC45A35)
            } else if dx <= -2.5 && dy <= -1 {
                colour = Color(hex: 0xFFC660)
            } else if dx >= 3 || dy >= 3 {
                colour = Color(hex: 0xD96A36)
            } else {
                colour = Color(hex: 0xF29A3F)
            }
        }

        if row == 13 && (column == 9 || column == 10 || column == 15 || column == 16) {
            colour = .arcadeInk
        }
        if row == 15 && (column == 7 || column == 17) {
            colour = .arcadePink.opacity(0.82)
        }

        return colour
    }

    private func isConsumed(dx: Double, dy: Double, progress: Double) -> Bool {
        var angle = atan2(dx, -dy)
        if angle < 0 { angle += Double.pi * 2 }
        let elapsed = min(1, max(0, progress)) * Double.pi * 2
        return angle <= elapsed
    }

    private func bodyRange(row: Int) -> ClosedRange<Int>? {
        guard bodyBounds.indices.contains(row) else { return nil }
        let bounds = bodyBounds[row]
        guard bounds.0 >= 0 else { return nil }
        return bounds.0...bounds.1
    }

    private func isBody(row: Int, column: Int) -> Bool {
        bodyRange(row: row)?.contains(column) == true
    }

    private func leafRange(row: Int) -> ClosedRange<Int>? {
        switch row {
        case 0: return 14...16
        case 1: return 13...16
        case 2: return 12...15
        case 3: return 12...14
        default: return nil
        }
    }
}

private struct ScanlineOverlay: View {
    var body: some View {
        Canvas { context, size in
            var y: CGFloat = 0
            while y < size.height {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(Color.black.opacity(0.075)))
                y += 5
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: Main interface

struct ContentView: View {
    @EnvironmentObject private var app: PomodoroState

    var body: some View {
        ZStack {
            Color.arcadeInk.ignoresSafeArea()

            VStack(spacing: 0) {
                HeaderView()
                Rectangle().fill(Color.arcadeCyan.opacity(0.5)).frame(height: 2)

                HStack(spacing: 16) {
                    TaskPanel()
                        .frame(width: 300)
                    TimerPanel()
                        .frame(maxWidth: .infinity)
                    SettingsPanel()
                        .frame(width: 256)
                }
                .padding(18)
            }

            ScanlineOverlay()

            if app.showingCelebration {
                CelebrationOverlay()
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(10)
            }
        }
        .frame(minWidth: 940, minHeight: 650)
        .preferredColorScheme(.dark)
        .animation(.easeOut(duration: 0.18), value: app.showingCelebration)
        .onAppear { app.prepareNotifications() }
    }
}

private struct HeaderView: View {
    @EnvironmentObject private var app: PomodoroState

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_AU")
        formatter.dateFormat = "EEEE, d MMMM"
        return formatter.string(from: Date()).uppercased()
    }

    var body: some View {
        HStack(spacing: 14) {
            PixelAvocadoView(isRunning: app.isRunning)
                .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 2) {
                Text("AVOCADO FOCUS")
                    .font(.system(size: 20, weight: .black, design: .monospaced))
                    .tracking(3)
                    .foregroundColor(.arcadeCream)
                Text("WORKDAY CONSOLE 1984")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(2)
                    .foregroundColor(.arcadeCyan)
            }

            Spacer()

            Text(dateText)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundColor(.arcadeMuted)

            HStack(spacing: 7) {
                Rectangle()
                    .fill(app.isRunning ? Color.arcadeLime : Color.arcadePink)
                    .frame(width: 8, height: 8)
                Text(app.isRunning ? "TIMER ACTIVE" : "READY")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .tracking(1)
                    .foregroundColor(app.isRunning ? .arcadeLime : .arcadePink)
            }
            .padding(.leading, 18)
        }
        .padding(.horizontal, 20)
        .frame(height: 70)
        .background(Color.arcadePanel)
    }
}

private struct SectionHeading: View {
    let number: String
    let title: String
    let colour: Color

    var body: some View {
        HStack(spacing: 9) {
            Text(number)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundColor(.arcadeInk)
                .frame(width: 24, height: 20)
                .background(colour)
            Text(title)
                .font(.system(size: 12, weight: .black, design: .monospaced))
                .tracking(1.5)
                .foregroundColor(.arcadeCream)
            Spacer()
        }
    }
}

private struct TaskPanel: View {
    @EnvironmentObject private var app: PomodoroState

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(number: "01", title: "TASK QUEUE", colour: .arcadePink)

            HStack(spacing: 8) {
                TextField("Name your next focus", text: $app.draftTitle, onCommit: addItem)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundColor(.arcadeCream)
                    .padding(.horizontal, 11)
                    .frame(height: 39)
                    .background(Color.arcadeInk.opacity(0.72))
                    .overlay(Rectangle().stroke(Color.arcadeMuted.opacity(0.65), lineWidth: 1))

                Button(action: addItem) {
                    Text("+")
                        .font(.system(size: 23, weight: .black, design: .monospaced))
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.plain)
                .foregroundColor(.arcadeInk)
                .background(Color.arcadePink)
                .overlay(Rectangle().stroke(Color.arcadeCream.opacity(0.7), lineWidth: 1))
                .accessibilityLabel("Add task")
            }

            if app.items.isEmpty {
                VStack(spacing: 13) {
                    PixelAvocadoView(isRunning: false)
                        .frame(width: 76, height: 76)
                    Text("YOUR QUEUE IS CLEAR")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .tracking(1)
                        .foregroundColor(.arcadeMuted)
                    Text("Add a task above and give it one focused interval.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.arcadeMuted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        ForEach(app.items) { item in
                            TaskRow(item: item)
                        }
                    }
                    .padding(.trailing, 5)
                }
            }

            HStack {
                Text("SELECT A TASK BEFORE STARTING")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundColor(.arcadeMuted)
                Spacer()
                Text("\(app.items.filter { $0.isComplete }.count) DONE")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(.arcadeCyan)
            }
        }
        .padding(16)
        .pixelPanel(accent: .arcadePink)
    }

    private func addItem() {
        app.addItem(title: app.draftTitle)
        app.draftTitle = ""
    }
}

private struct TaskRow: View {
    @EnvironmentObject private var app: PomodoroState
    let item: FocusItem

    private var selected: Bool { app.selectedItemID == item.id }

    var body: some View {
        HStack(spacing: 9) {
            Button(action: { app.toggleItemComplete(item) }) {
                ZStack {
                    Rectangle()
                        .stroke(item.isComplete ? Color.arcadeLime : Color.arcadeMuted, lineWidth: 2)
                        .frame(width: 18, height: 18)
                    if item.isComplete {
                        Text("✓")
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundColor(.arcadeLime)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isComplete ? "Mark task open" : "Mark task complete")

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.system(size: 12, weight: selected ? .bold : .medium, design: .monospaced))
                    .foregroundColor(item.isComplete ? .arcadeMuted : .arcadeCream)
                    .strikethrough(item.isComplete, color: .arcadeMuted)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(item.sessions == 1 ? "1 SESSION" : "\(item.sessions) SESSIONS")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .tracking(0.7)
                    .foregroundColor(selected ? .arcadeCyan : .arcadeMuted)
            }

            Button(action: { app.removeItem(item) }) {
                Text("×")
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundColor(.arcadeMuted)
                    .frame(width: 20, height: 28)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove task")
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
        .background(selected ? Color.arcadePanelLight : Color.arcadeInk.opacity(0.42))
        .overlay(Rectangle().stroke(selected ? Color.arcadeCyan : Color.arcadeMuted.opacity(0.24), lineWidth: selected ? 2 : 1))
        .contentShape(Rectangle())
        .onTapGesture { app.selectItem(item) }
    }
}

private struct TimerPanel: View {
    @EnvironmentObject private var app: PomodoroState

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                SectionHeading(number: "02", title: "FOCUS TIMER", colour: .arcadeCyan)
                Text(app.phaseTitle)
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .tracking(1)
                    .foregroundColor(app.phase == .focus ? .arcadeLime : .arcadeCyan)
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .overlay(Rectangle().stroke(app.phase == .focus ? Color.arcadeLime : Color.arcadeCyan, lineWidth: 1))
            }
            .padding(16)

            Spacer(minLength: 2)

            PixelAvocadoView(isRunning: app.isRunning)
                .frame(width: 176, height: 176)

            Text(app.timeText)
                .font(.system(size: 65, weight: .black, design: .monospaced))
                .tracking(1)
                .foregroundColor(.arcadeCream)
                .monospacedDigit()
                .shadow(color: Color.arcadeCyan.opacity(0.32), radius: 8)
                .accessibilityLabel("\(app.secondsRemaining / 60) minutes and \(app.secondsRemaining % 60) seconds remaining")

            Text(app.activeItemTitle.uppercased())
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .tracking(1.1)
                .foregroundColor(.arcadePink)
                .lineLimit(1)
                .padding(.top, 2)

            SegmentedProgress(value: app.progress)
                .frame(height: 14)
                .padding(.horizontal, 34)
                .padding(.top, 15)

            HStack(spacing: 12) {
                Button(app.primaryButtonTitle) { app.toggleTimer() }
                    .buttonStyle(ArcadeButtonStyle(colour: app.phase == .focus ? .arcadeLime : .arcadeCyan))

                Button("RESET") { app.resetCurrentPhase() }
                    .buttonStyle(SmallArcadeButtonStyle())

                Button("SKIP") { app.skipToNextPhase() }
                    .buttonStyle(SmallArcadeButtonStyle())
            }
            .padding(.top, 20)

            Spacer(minLength: 10)

            HStack(alignment: .top, spacing: 10) {
                Text("✦")
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundColor(.arcadePit)
                Text(app.currentQuote)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.arcadeCream.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(13)
            .background(Color.arcadeInk.opacity(0.68))
            .overlay(Rectangle().stroke(Color.arcadePit.opacity(0.55), lineWidth: 1))
            .padding(16)
        }
        .pixelPanel(accent: .arcadeCyan)
    }
}

private struct SegmentedProgress: View {
    let value: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.arcadeInk)
                Rectangle()
                    .fill(Color.arcadeLime)
                    .frame(width: geometry.size.width * value)
                HStack(spacing: 0) {
                    ForEach(0..<20, id: \.self) { _ in
                        Rectangle()
                            .fill(Color.arcadePanel.opacity(0.72))
                            .frame(width: 2)
                        Spacer(minLength: 0)
                    }
                }
            }
            .overlay(Rectangle().stroke(Color.arcadeMuted.opacity(0.8), lineWidth: 1))
        }
    }
}

private struct SettingsPanel: View {
    @EnvironmentObject private var app: PomodoroState

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeading(number: "03", title: "CONTROLS", colour: .arcadeLime)

            TimeSetting(
                title: "FOCUS INTERVAL",
                value: app.focusMinutes,
                range: 5...120,
                colour: .arcadeLime,
                onChange: app.setFocusMinutes
            )
            .disabled(app.isRunning)
            .opacity(app.isRunning ? 0.62 : 1)

            TimeSetting(
                title: "REST INTERVAL",
                value: app.restMinutes,
                range: 1...60,
                colour: .arcadeCyan,
                onChange: app.setRestMinutes
            )
            .disabled(app.isRunning)
            .opacity(app.isRunning ? 0.62 : 1)

            Rectangle().fill(Color.arcadeMuted.opacity(0.25)).frame(height: 1)

            Text("TODAY")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .tracking(1.5)
                .foregroundColor(.arcadeMuted)

            HStack(spacing: 9) {
                StatBox(value: "\(app.sessionsToday)", label: "SESSIONS", colour: .arcadePink)
                StatBox(value: "\(app.sessionsToday * app.focusMinutes)", label: "MINUTES", colour: .arcadePit)
            }

            Text("SESSION TRACK")
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .tracking(1)
                .foregroundColor(.arcadeMuted)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 8), spacing: 7) {
                ForEach(0..<16, id: \.self) { index in
                    Rectangle()
                        .fill(index < app.sessionsToday ? Color.arcadeLime : Color.arcadeInk)
                        .frame(height: 15)
                        .overlay(Rectangle().stroke(Color.arcadeMuted.opacity(0.5), lineWidth: 1))
                }
            }

            Rectangle().fill(Color.arcadeMuted.opacity(0.25)).frame(height: 1)

            CompletionSoundSelector()

            Rectangle().fill(Color.arcadeMuted.opacity(0.25)).frame(height: 1)

            Button(action: app.toggleAlerts) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("SOUND AND ALERTS")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .tracking(0.8)
                            .foregroundColor(.arcadeCream)
                        Text("A quote appears after every interval")
                            .font(.system(size: 8, design: .monospaced))
                            .foregroundColor(.arcadeMuted)
                    }
                    Spacer()
                    ZStack(alignment: app.alertsEnabled ? .trailing : .leading) {
                        Rectangle()
                            .fill(app.alertsEnabled ? Color.arcadeGreen : Color.arcadeInk)
                            .frame(width: 38, height: 20)
                        Rectangle()
                            .fill(app.alertsEnabled ? Color.arcadeCream : Color.arcadeMuted)
                            .frame(width: 16, height: 16)
                            .padding(2)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Text("TIP")
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundColor(.arcadePink)
            Text("Choose one outcome for each interval. Keep it small, specific, and finishable.")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.arcadeMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .pixelPanel(accent: .arcadeLime)
    }
}

private struct CompletionSoundSelector: View {
    @EnvironmentObject private var app: PomodoroState

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("COMPLETION SOUND")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .tracking(1)
                    .foregroundColor(.arcadeMuted)
                Spacer()
                Text("CC0")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .foregroundColor(.arcadeCyan)
            }

            HStack(spacing: 8) {
                Menu {
                    ForEach(CompletionSound.allCases) { sound in
                        Button {
                            app.setCompletionSound(sound)
                        } label: {
                            Text(sound == app.completionSound ? "✓ \(sound.displayName)" : sound.displayName)
                        }
                    }
                } label: {
                    HStack(spacing: 7) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.completionSound.displayName)
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .tracking(0.5)
                                .foregroundColor(.arcadeCream)
                            Text(app.completionSound.description)
                                .font(.system(size: 7, weight: .bold, design: .monospaced))
                                .foregroundColor(.arcadeMuted)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("▾")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundColor(.arcadeCyan)
                    }
                    .padding(.horizontal, 9)
                    .frame(maxWidth: .infinity, minHeight: 39)
                    .background(Color.arcadeInk.opacity(0.7))
                    .overlay(Rectangle().stroke(Color.arcadeCyan.opacity(0.55), lineWidth: 1))
                }
                .menuStyle(.borderlessButton)
                .frame(maxWidth: .infinity)

                Button(action: app.previewCompletionSound) {
                    Text("▶")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundColor(.arcadeInk)
                        .frame(width: 39, height: 39)
                        .background(Color.arcadeCyan)
                        .overlay(Rectangle().stroke(Color.arcadeCream.opacity(0.7), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Preview selected sound")
            }
        }
    }
}

private struct TimeSetting: View {
    let title: String
    let value: Int
    let range: ClosedRange<Int>
    let colour: Color
    let onChange: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .tracking(1)
                .foregroundColor(.arcadeMuted)
            HStack(spacing: 8) {
                Button(action: { onChange(max(range.lowerBound, value - 1)) }) {
                    Text("−").frame(width: 31, height: 31)
                }
                .buttonStyle(.plain)
                .font(.system(size: 18, weight: .black, design: .monospaced))
                .foregroundColor(.arcadeCream)
                .background(Color.arcadeInk)
                .overlay(Rectangle().stroke(Color.arcadeMuted.opacity(0.6), lineWidth: 1))
                .disabled(value <= range.lowerBound)

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(value)")
                        .font(.system(size: 25, weight: .black, design: .monospaced))
                        .foregroundColor(colour)
                    Text("MIN")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .foregroundColor(.arcadeMuted)
                }
                .frame(maxWidth: .infinity)

                Button(action: { onChange(min(range.upperBound, value + 1)) }) {
                    Text("+").frame(width: 31, height: 31)
                }
                .buttonStyle(.plain)
                .font(.system(size: 18, weight: .black, design: .monospaced))
                .foregroundColor(.arcadeCream)
                .background(Color.arcadeInk)
                .overlay(Rectangle().stroke(Color.arcadeMuted.opacity(0.6), lineWidth: 1))
                .disabled(value >= range.upperBound)
            }
        }
    }
}

private struct StatBox: View {
    let value: String
    let label: String
    let colour: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 24, weight: .black, design: .monospaced))
                .foregroundColor(colour)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(label)
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .tracking(0.7)
                .foregroundColor(.arcadeMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(Color.arcadeInk.opacity(0.62))
        .overlay(Rectangle().stroke(colour.opacity(0.5), lineWidth: 1))
    }
}

private struct CelebrationOverlay: View {
    @EnvironmentObject private var app: PomodoroState

    var body: some View {
        ZStack {
            Color.arcadeInk.opacity(0.9).ignoresSafeArea()

            VStack(spacing: 17) {
                Text("✦  INTERVAL REPORT  ✦")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .tracking(2)
                    .foregroundColor(.arcadeCyan)

                PixelAvocadoView(isRunning: true)
                    .frame(width: 132, height: 132)

                Text(app.celebrationTitle)
                    .font(.system(size: 25, weight: .black, design: .monospaced))
                    .tracking(2)
                    .foregroundColor(.arcadeLime)

                Text(app.currentQuote)
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundColor(.arcadeCream)
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
                    .frame(maxWidth: 470)
                    .fixedSize(horizontal: false, vertical: true)

                Text(app.phase == .rest ? "Your rest interval is ready." : "Your next focus interval is ready.")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.arcadeMuted)

                HStack(spacing: 14) {
                    Button(app.nextPhaseButtonTitle) { app.beginNextPhase() }
                        .buttonStyle(ArcadeButtonStyle(colour: app.phase == .rest ? .arcadeCyan : .arcadeLime))
                    Button("LATER") { app.dismissCelebration() }
                        .buttonStyle(SmallArcadeButtonStyle())
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 52)
            .padding(.vertical, 38)
            .background(Color.arcadePanel)
            .overlay(Rectangle().stroke(Color.arcadeCream, lineWidth: 3))
            .overlay(Rectangle().stroke(Color.arcadePink, lineWidth: 2).padding(7))
            .background(
                Rectangle()
                    .fill(Color.black.opacity(0.8))
                    .offset(x: 10, y: 10)
            )
        }
    }
}

// MARK: Desktop companion

private struct DesktopWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { configure(view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { configure(nsView.window) }
    }

    private func configure(_ window: NSWindow?) {
        #if TEST_HARNESS
        return
        #else
        guard let window else { return }
        window.title = "Avocado Focus"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isMovableByWindowBackground = true
        window.standardWindowButton(.closeButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        #endif
    }
}

struct DesktopWidgetView: View {
    @EnvironmentObject private var app: PomodoroState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ZStack {
            Color.clear

            PixelAvocadoView(
                isRunning: app.isRunning,
                countdownProgress: app.progress,
                countdownLabel: app.timeText
            )
                .frame(width: 218, height: 232)
                .contentShape(Rectangle())
                .help("Hover for controls. Double click for the dashboard.")

            if app.widgetHovered {
                VStack {
                    Spacer()
                    HStack(spacing: 9) {
                        Button(action: app.toggleTimer) {
                            Text(app.isRunning ? "Ⅱ" : "▶")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundColor(.arcadeInk)
                                .frame(width: 31, height: 31)
                                .background(app.phase == .focus ? Color.arcadeLime : Color.arcadeCyan)
                                .overlay(Rectangle().stroke(Color.arcadeCream.opacity(0.7), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .help(app.isRunning ? "Pause timer" : "Start timer")

                        Text(app.phase == .focus ? "FOCUS" : "REST")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .tracking(1)
                            .foregroundColor(app.phase == .focus ? .arcadeLime : .arcadeCyan)
                            .frame(width: 52)

                        Button("SETUP") { showDashboard() }
                            .buttonStyle(SmallArcadeButtonStyle(colour: .arcadePanelLight, foreground: .arcadeCream))
                            .help("Open the full dashboard")
                    }
                    .padding(7)
                    .background(Color.arcadePanel)
                    .overlay(Rectangle().stroke(Color.arcadeCyan, lineWidth: 2))
                    .background(
                        Rectangle()
                            .fill(Color.black.opacity(0.55))
                            .offset(x: 5, y: 5)
                    )
                }
                .padding(.bottom, 3)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .frame(width: 250, height: 260)
        .background(DesktopWindowConfigurator())
        .contentShape(Rectangle())
        .onHover { app.widgetHovered = $0 }
        .onTapGesture(count: 2) { showDashboard() }
        .contextMenu {
            Button(app.isRunning ? "Pause timer" : "Start timer") { app.toggleTimer() }
            Button("Reset timer") { app.resetCurrentPhase() }
            Button("Skip interval") { app.skipToNextPhase() }
            Divider()
            Button("Open dashboard") { showDashboard() }
        }
        .popover(isPresented: $app.showingCelebration, arrowEdge: .trailing) {
            CompactCompletionCard(openDashboard: showDashboard)
                .environmentObject(app)
        }
        .animation(.easeOut(duration: 0.16), value: app.widgetHovered)
        .accessibilityLabel("Avocado Focus desktop timer")
    }

    private func showDashboard() {
        openWindow(id: "dashboard")
        NSApp.activate(ignoringOtherApps: true)
    }
}

private struct CompactCompletionCard: View {
    @EnvironmentObject private var app: PomodoroState
    let openDashboard: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            PixelAvocadoView(isRunning: true)
                .frame(width: 88, height: 92)

            Text(app.celebrationTitle)
                .font(.system(size: 18, weight: .black, design: .monospaced))
                .tracking(1.5)
                .foregroundColor(.arcadeLime)

            Text(app.currentQuote)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(.arcadeCream)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button(app.nextPhaseButtonTitle) { app.beginNextPhase() }
                    .buttonStyle(ArcadeButtonStyle(colour: app.phase == .rest ? .arcadeCyan : .arcadeLime))
                Button("LATER") { app.dismissCelebration() }
                    .buttonStyle(SmallArcadeButtonStyle())
            }

            Button("OPEN DASHBOARD") {
                app.dismissCelebration()
                openDashboard()
            }
            .buttonStyle(.plain)
            .font(.system(size: 9, weight: .black, design: .monospaced))
            .tracking(1)
            .foregroundColor(.arcadeCyan)
        }
        .padding(24)
        .frame(width: 340)
        .background(Color.arcadePanel)
        .overlay(Rectangle().stroke(Color.arcadePink, lineWidth: 2))
        .preferredColorScheme(.dark)
    }
}

// MARK: Application

#if !TEST_HARNESS
@main
struct AvocadoPomodoroApp: App {
    private let app: PomodoroState

    init() {
        app = PomodoroState()
    }

    var body: some Scene {
        WindowGroup("Avocado Focus", id: "widget") {
            DesktopWidgetView()
                .environmentObject(app)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 250, height: 260)
        .commands {
            CommandMenu("Focus") {
                Button(app.isRunning ? "Pause timer" : "Start timer") {
                    app.toggleTimer()
                }
                .keyboardShortcut(.return, modifiers: [.command])

                Button("Reset timer") {
                    app.resetCurrentPhase()
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }

        Window("Avocado Focus Dashboard", id: "dashboard") {
            ContentView()
                .environmentObject(app)
        }
        .defaultSize(width: 1080, height: 720)
        .windowResizability(.contentMinSize)
    }
}
#endif
