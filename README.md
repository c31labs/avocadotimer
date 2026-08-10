# Avocado Focus

Avocado Focus is a native, offline macOS focus timer built around a small floating avocado companion. The avocado remains on the desktop while you work. Its pit contains a circular countdown that is gradually consumed clockwise as the current interval passes.

The complete dashboard stays hidden until it is needed. Open it to manage tasks, configure focus and rest intervals, review daily progress, and control notifications.

![Avocado Focus desktop companion](docs/avocado-focus-preview.png)

## Current release

Version 1.5

## Features

* Transparent floating desktop companion
* Detailed mid 1990s inspired 16 bit avocado artwork
* Modern transparent application icon with no background or frame
* Circular pixel countdown embedded in the avocado pit
* Animated avocado while an interval is active
* Compact controls revealed on hover
* Full dashboard opened from the avocado
* Multiple named tasks with individual session counts
* Configurable focus intervals from 5 to 120 minutes
* Configurable rest intervals from 1 to 60 minutes
* Pause, resume, reset, and skip controls
* Daily completed session and focused minute totals
* Motivational quote after every focus and rest interval
* Five selectable original 1990s arcade inspired completion cues
* Sound preview control inside the dashboard
* Optional macOS notification and selected sound at interval completion
* Automatic local persistence using `UserDefaults`
* No accounts, analytics, network requests, or cloud services

## Desktop controls

Move the pointer over the avocado to reveal the compact control strip.

* Select the play or pause control to manage the current interval.
* Select `Setup` to open the complete dashboard.
* Double click the avocado to open the dashboard directly.
* Control click the avocado to access start, pause, reset, skip, and dashboard actions.
* Drag the avocado to position it anywhere on the desktop.

The companion floats above ordinary windows and can appear across macOS spaces. The dashboard can be closed independently without stopping the timer.

## Dashboard

The dashboard contains three areas.

### Task queue

Add a task or topic, select the current task, mark work complete, remove old tasks, and review the number of completed focus sessions assigned to each task.

### Focus timer

Start or pause the active interval, reset it, skip to the next phase, review the selected task, and see the current motivational message.

### Controls and progress

Adjust focus and rest lengths, review the current day, see completed sessions, inspect the session track, choose and preview a completion sound, and enable or disable sound and notifications.

## Completion sound collection

The dashboard offers five original chiptune cues.

* `Neon Brawler`, a side scrolling victory cue
* `Golden Quest`, a fantasy hero fanfare
* `Turbo Circuit`, an arcade racing burst
* `Pixel Champion`, a bright win screen cue
* `Shadow Dojo`, a ninja arcade sting

These cues were composed specifically for Avocado Focus. They evoke broad arcade genres without copying melodies or recordings from commercial games. The five WAV recordings are released under [Creative Commons CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/) and may be reused freely.

![Avocado Focus dashboard with completion sound selector](docs/dashboard-preview.png)

## Requirements

* macOS 13 or later
* Apple Silicon or Intel Mac
* Swift 5 or later
* Xcode Command Line Tools

The supplied build script compiles for the architecture of the Mac running it. The release has been developed and validated on Apple Silicon.

## Build the application

Clone the repository and run the build script from the repository root.

```bash
git clone https://github.com/c31labs/avocadotimer.git
cd avocadotimer
./Scripts/build_app.sh
```

The finished archive is created at:

```text
dist/Avocado Focus.zip
```

Open the archive, drag `Avocado Focus.app` into Applications, then open it. The build is signed locally with an ad hoc signature. It is not notarised with an Apple Developer ID. If macOS requests confirmation, Control click the application, choose `Open`, then choose `Open` again.

An alternative output directory can be supplied as the first argument.

```bash
./Scripts/build_app.sh /path/to/output
```

## Run the verification test

```bash
./Scripts/test.sh
```

The test exercises the timer boundary, focus to rest transition, completion quote, selected task session tracking, configurable interval lengths, task name cleanup, and next interval controls.

## Keyboard shortcuts

* Command Return starts or pauses the timer.
* Command R resets the current interval.
* Command Q quits the application.

## Project structure

```text
Sources/
    AvocadoPomodoro.swift        Application state, artwork, widget, dashboard, and app scenes
Resources/
    Info.plist                   macOS bundle metadata
    PkgInfo                      Application package marker
Scripts/
    build_app.sh                 Reproducible application and archive build
    test.sh                      Logic verification runner
    make_icon.swift              Procedural 16 bit application icon renderer
    make_icns.swift              Native ICNS container builder
    make_sounds.swift            Reproducible original chiptune cue generator
Tests/
    logic_test.swift             Timer and task behaviour verification
Tools/
    dashboard_snapshot.swift     Dashboard visual rendering harness
    widget_snapshot.swift        Desktop companion visual rendering harness
docs/
    avocado-focus-preview.png    Current desktop companion preview
    dashboard-preview.png        Dashboard and completion sound selector preview
LICENSE                          Complete CC BY-NC-ND 4.0 legal code
NOTICE.md                        Copyright holder and project licence notice
```

The five generated WAV files and their separate CC0 legal code are stored under `Resources/Sounds`.

## Architecture

`PomodoroState` is the single observable state model. It owns tasks, timer configuration, the active phase, countdown state, completed sessions, notification preferences, and persistence.

The timer records a target completion date and recalculates remaining time from the system clock. This approach allows the countdown to recover accurately when the application is backgrounded or the Mac wakes from sleep.

`PixelAvocadoView` draws the avocado procedurally on a 25 by 29 pixel grid. The pit countdown is calculated from elapsed interval progress. A darker sector grows clockwise from the top of the pit until the interval completes.

`DesktopWidgetView` provides the transparent floating companion. `DesktopWindowConfigurator` bridges to AppKit to create the clear, movable, cross space floating window.

`ContentView` contains the complete dashboard. Both windows share the same `PomodoroState`, so changes appear immediately in either interface.

Tasks and settings are encoded as JSON and stored locally under the `AvocadoFocus.savedData.v1` user defaults key. No project data leaves the Mac.

## Notifications

The application requests notification permission when alerts are enabled. A system notification contains the current motivational quote when an interval ends. The same quote appears inside the application.

Disabling alerts prevents future notification requests and completion notifications. The visual completion message remains available.

## Release history

### Version 1.5

Replaced the framed application icon with a transparent, background free pixel avocado and a subtle block shadow that remains legible on light and dark desktops.

### Version 1.4

Added five selectable original arcade style completion cues, dashboard previews, local sound preference persistence, and custom notification sounds.

### Version 1.3

Replaced the numeric pit display with a circular countdown that is consumed clockwise.

### Version 1.2

Upgraded the avocado to denser 16 bit artwork with richer shading, highlights, facial detail, and a matching application icon.

### Version 1.1

Changed the default experience from the full dashboard to a transparent floating avocado companion with dashboard access on demand.

### Version 1.0

Introduced task tracking, configurable intervals, rest phases, daily progress, notifications, sound, persistence, and motivational completion quotes.

## Licence

Copyright © 2026 Manuel Re and C31 Labs.

This project is licensed under the [Creative Commons Attribution NonCommercial NoDerivatives 4.0 International licence](https://creativecommons.org/licenses/by-nc-nd/4.0/).

You may share unchanged copies with appropriate attribution. Commercial use is not permitted. Modified versions and adaptations may not be distributed. Review [LICENSE](LICENSE) for the complete legal code and [NOTICE.md](NOTICE.md) for the project specific notice.

This licence intentionally restricts commercial use and distribution of derivative works. Do not redistribute modified source or binaries without separate written permission from the copyright holders.

The five generated WAV recordings under `Resources/Sounds` are an explicit exception. They are dedicated under CC0 1.0 Universal as described in that directory.
