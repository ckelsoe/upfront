# Keep-open choices for an app (KEEP)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| KEEP-01 | Keep Open | You choose Keep Open | The app is kept open until you change it; the row says "Kept open" | No error expected |
| KEEP-02 | Timed choice | You choose Keep Open for 1, 2 or 4 Hours | The rule ends after that time; the row says "Kept open · 52m left", rounded up and updated each minute | No error expected |
| KEEP-03 | Until midnight | You choose Keep Open Until Midnight | The rule ends at the next local midnight | Calendar error: the rule ends in 24 hours |
| KEEP-04 | Auto-Hide | You choose Auto-Hide | The rule is removed; a running app moves to "Hides when you leave" (PANEL-02), and an app that is not running leaves the list | No error expected |
| KEEP-05 | Restart | Upfront restarts | Rules that have not ended stay; ended rules are dropped | No error expected |
| KEEP-06 | Rule ends now | The rule's end time is now | The app is auto-hidden | No error expected |
| KEEP-07 | App not running | An app has a rule and is not running | The panel lists it in grey | No error expected |
| KEEP-08 | Until quit | You choose "Keep Open Until I Quit It" | The app is kept open; the row says "Kept open until quit" | No error expected |
| KEEP-09 | App quits | An app with an until-quit rule quits (its last running copy) | The rule is removed; the app leaves the list, because it is not running | No error expected |
| KEEP-10 | Restart with until-quit | Upfront starts and an until-quit app is not running | The rule is removed | No error expected |
| KEEP-11 | Other choice replaces until-quit | An until-quit app gets any other choice | The new choice applies and quitting no longer changes it | No error expected |
| KEEP-12 | Timed rule ends, app not in front | The rule ends; the app runs, is not hidden, not in front, and is on the front app's display | The app hides (or minimizes) within 30 s of the end | Hide fails: logged |
| KEEP-13 | Timed rule ends, app on another display | As KEEP-12, but on another display | The app stays; the rule is removed (SWITCH-03 applies later) | No error expected |
| KEEP-14 | Timed rule ends, nothing to do | The app is in front, hidden or not running, or hiding is off | No hide now; the rule is removed (SWITCH-08 still applies) | No error expected |
| KEEP-15 | Mac asleep at the end | The rule ends while the Mac sleeps | KEEP-12 to 14 apply within 30 s after wake | No error expected |
