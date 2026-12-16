# Keep-open choices for an app (KEEP)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| KEEP-01 | Keep Open | You choose Keep Open | The app is kept open until you change it; the row says "Kept open" | No error expected |
| KEEP-02 | Timed choice | You choose Keep Open for 1, 2 or 4 Hours | The rule ends after that time; the row says "Kept open · 52m left", rounded up and updated each minute | No error expected |
| KEEP-03 | Until midnight | You choose Keep Open Until Midnight | The rule ends at the next local midnight | Calendar error: the rule ends in 24 hours |
| KEEP-04 | Auto-Hide | You choose Auto-Hide | The rule is removed; the row says "Auto-hide" | No error expected |
| KEEP-05 | Restart | Keepaway restarts | Rules that have not ended stay; ended rules are dropped | No error expected |
| KEEP-06 | Rule ends now | The rule's end time is now | The app is auto-hidden | No error expected |
| KEEP-07 | App not running | An app has a rule and is not running | The panel lists it in grey | No error expected |
