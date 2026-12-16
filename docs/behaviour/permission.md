# The Accessibility permission (PERM)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| PERM-01 | First launch | Keepaway has no permission | macOS shows its permission prompt | No error expected |
| PERM-02 | No permission | Keepaway has no permission | The panel shows a warning with Allow…, which opens the Accessibility settings | No error expected |
| PERM-03 | Grant while running | You turn on Keepaway in the Accessibility settings | The warning clears about 1 s later, with no restart | No error expected |
| PERM-04 | Grant not seen | 1 s after the settings change, Keepaway still reads no permission | Keepaway restarts itself to read the permission | Restart fails: the log has an error |
| PERM-05 | Dock clicks after a grant | The permission arrives while Keepaway runs | The Dock click monitor is added again, so Dock clicks work | No error expected |
