# Sets of kept-open apps (SET)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| SET-01 | Save a set | Apps are kept open; you choose "Save Kept-Open Apps as Set…" and enter a name | A set with that name holds those apps' bundle IDs | Empty name or no kept-open apps: Save is disabled |
| SET-02 | Same name | You save a set with the name of an existing set (case ignored) | The new set replaces the old one | No error expected |
| SET-03 | Apply a set | You choose a set, then Keep Open, a timed choice or Until I Quit It | Each app in the set gets that choice, unless its current rule lasts longer | No error expected |
| SET-04 | Longer rule wins | An app in the set has a longer rule | Its rule stays. Order: Keep Open, then until quit, then the later end time | No error expected |
| SET-05 | Auto-hide a set | You choose Auto-Hide for a set | Each app in the set goes back to auto-hide | No error expected |
| SET-06 | Delete a set | You choose Delete Set | The set is removed; rules do not change | No error expected |
| SET-07 | Restart | Upfront restarts | Sets stay | Unreadable saved sets: start with none, log an error |
| SET-08 | App not running | A set holds an app that is not running | It gets the rule and shows in grey (KEEP-07) | No error expected |
