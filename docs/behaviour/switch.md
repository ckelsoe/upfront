# Hide the previous app on a switch (SWITCH)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| SWITCH-01 | Switch on one display | You switch from app A to app B | A hides | If the hide fails, A stays and the log says false |
| SWITCH-02 | Kept-open app | A has a keep-open rule that has not ended | A stays on screen | No error expected |
| SWITCH-03 | Other display | 2 or more displays, A and B on different displays | A stays on screen | No error expected |
| SWITCH-04 | New app has no window yet | 2 or more displays, B has no window when it activates | Keepaway checks again once after 0.2 s; A hides only when both are then on the same display | Still unknown: A stays |
| SWITCH-05 | System UI | B is Notification Center, Control Center, the Dock or Keepaway | Not a switch: A stays and stays the last app | No error expected |
| SWITCH-06 | Keepaway off | The on/off switch is off | Nothing hides; turning Keepaway on later does not hide an app from before | No error expected |
| SWITCH-07 | Setting off | "Hide the previous app when you switch apps" is off | Nothing hides on a switch | No error expected |
| SWITCH-08 | Rule ended while in front | A's timed rule ends while A is in front | A stays until you switch away, then hides | No error expected |
