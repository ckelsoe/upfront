# Hide the front app on a click of its Dock icon (DOCK)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| DOCK-01 | Click the front app's icon | The front app has a window on screen | The app hides 0.15 s after the click | If the hide fails, the log says false |
| DOCK-02 | Kept-open app | The front app has a keep-open rule | The app still hides: the click asks for it | No error expected |
| DOCK-03 | No window on screen | The front app's windows are all minimized or closed | No hide: macOS restores or opens a window | No error expected |
| DOCK-04 | Front app changes first | Another app comes to the front within 0.15 s | No hide | No error expected |
| DOCK-05 | Setting off | Keepaway is off, or "Hide the front app when you click its Dock icon" is off | No hide | No error expected |
| DOCK-06 | Dock name differs | The Dock shows another name than the app ("Visual Studio Code" and "Code") | The icon's file URL decides the match | No URL: the titles must match |
