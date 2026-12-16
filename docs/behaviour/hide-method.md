# Hide or minimize (METHOD)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| METHOD-01 | Hide | Hide method is "Hide the app" (the default) | The app hides, as with ⌘H | Accessibility fails: NSRunningApplication.hide |
| METHOD-02 | Minimize | Hide method is "Minimize its windows into the Dock" | Every window of the app is minimized. Kept windows stay open on a switch or when a timed rule ends (WINDOW-02, WINDOW-08); a Dock click minimizes them too (WINDOW-05) | No windows: the app hides |
| METHOD-03 | Dock setting off | Minimize is on and "Minimize windows into application icon" is off | Settings offers Turn On; the click sets it and restarts the Dock | No error expected |
