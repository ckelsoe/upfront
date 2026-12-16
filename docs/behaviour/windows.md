# Keep one window open in minimize mode (WINDOW)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| WINDOW-01 | Window list | Minimize mode; you open a running app's menu | The menu lists the app's windows by title, each with "Keep This Window Open" | No title: "Untitled Window" |
| WINDOW-02 | Switch away | An auto-hide app has a kept window; you switch away (SWITCH-01) | Its other windows minimize; the kept window stays | No error expected |
| WINDOW-03 | All windows kept | Every window of the app is kept | Nothing minimizes | No error expected |
| WINDOW-04 | Hide mode | Hide method is "Hide the app" | No window choices show; window rules are ignored | No error expected |
| WINDOW-05 | Dock click | You click the front app's Dock icon | All its windows minimize (DOCK-02) | No error expected |
| WINDOW-06 | Window or app closes | A kept window closes or its app quits | The window rule is gone | No error expected |
| WINDOW-07 | Upfront restarts | Upfront restarts | Window rules are gone; they last only while Upfront runs | No error expected |
| WINDOW-08 | Timed rule ends | KEEP-12 in minimize mode, app has a kept window | Only the other windows minimize | No error expected |
