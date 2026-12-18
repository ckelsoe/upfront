# Permissions: Accessibility and Login Items (PERM)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| PERM-01 | First launch | Upfront has no permission | macOS shows its permission prompt | No error expected |
| PERM-02 | No permission | Upfront has no permission | The panel shows a warning with Allow…, which opens the Accessibility settings | No error expected |
| PERM-03 | Grant while running | You turn on Upfront in the Accessibility settings | The warning clears about 1 s later, with no restart | No error expected |
| PERM-04 | Grant not seen | 1 s after the settings change, Upfront still reads no permission | Upfront restarts itself to read the permission | Restart fails: the log has an error |
| PERM-05 | Dock clicks after a grant | The permission arrives while Upfront runs | The Dock click monitor is added again, so Dock clicks work | No error expected |
| PERM-06 | Accessibility in Settings | You open Settings | The Permissions section shows Accessibility as "Allowed" with Open Settings…, or "Not allowed: Upfront cannot hide apps" with Allow…; both open the Accessibility settings, and Allow… also adds Upfront to that list | No error expected |
| PERM-07 | Login Items in Settings | You open Settings | The Permissions section shows Login Items as "Allowed", "Needs approval in Login Items", "Off: Start at login is off" or "Not found", with Open Login Items…; the state updates within 1 s of a change | No error expected |
| PERM-08 | Check while allowed | Upfront has the permission | Upfront stops its check each second. It reads the permission again when the Accessibility settings change, when the panel opens, and each second while Settings is open | No error expected |
