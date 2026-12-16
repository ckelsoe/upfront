# Login item and WinDock import (LAUNCH)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| LAUNCH-01 | Login item | First launch | Upfront adds its login item once; later launches respect a login item you turned off | Failure: the log has an error |
| LAUNCH-02 | WinDock import | First launch, WinDock's "Never auto-hide" list has apps | Each app gets a Keep Open rule, once; existing rules are not changed | No error expected |
| LAUNCH-03 | No WinDock | First launch, no WinDock settings | Nothing is copied | No error expected |
| LAUNCH-04 | Keepaway settings | First launch of Upfront, settings of Keepaway (its name before 0.2) exist | The on/off switch, hide settings, keep-open rules and the WinDock import flag are copied, once | No Keepaway settings: nothing is copied |
