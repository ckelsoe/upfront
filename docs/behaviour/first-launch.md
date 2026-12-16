# Login item and WinDock import (LAUNCH)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| LAUNCH-01 | Login item | First launch | Keepaway adds its login item once; later launches respect a login item you turned off | Failure: the log has an error |
| LAUNCH-02 | WinDock import | First launch, WinDock's "Never auto-hide" list has apps | Each app gets a Keep Open rule, once; existing rules are not changed | No error expected |
| LAUNCH-03 | No WinDock | First launch, no WinDock settings | Nothing is copied | No error expected |
