# Sets of kept-open apps (SET)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| SET-01 | Save a set | You click "Save as Set…" on the Kept open header and enter a name | The name field opens under that header; Save stores the kept-open apps | Empty name or no kept-open apps: Save is disabled |
| SET-02 | Same name | The name matches a set, case ignored | A note says "Replaces the set “Name”."; the button reads Replace; the new set replaces the old one | No error expected |
| SET-03 | Apply a set | In a set's menu, you choose Keep Open, a timed choice or Until I Quit It | Each app in the set gets that choice, unless its current rule lasts longer | No error expected |
| SET-04 | Longer rule wins | An app in the set has a longer rule | Its rule stays. Order: Keep Open, then until quit, then the later end time | No error expected |
| SET-05 | Auto-hide a set | You choose Auto-Hide for a set | Each app in the set goes back to auto-hide | No error expected |
| SET-06 | Delete a set | You choose Delete Set… | An alert asks "Delete the set “Name”?" with "Its apps keep their current choices."; Delete removes the set; rules do not change | No error expected |
| SET-07 | Restart | Upfront restarts | Sets stay | Unreadable saved sets: start with none, log an error |
| SET-08 | App not running | A set holds an app that is not running | It gets the rule and shows in grey (KEEP-07) | No error expected |
| SET-09 | Set row | Sets exist | Each set shows above the apps: name, app count, status "All kept open", "N of M kept open" or "Auto-hide" | No error expected |
| SET-10 | Set's apps | You click the set's disclosure | Its apps show below it, each with its own choice menu | Uninstalled app: bundle ID in grey |
| SET-11 | Add or remove an app | An app's menu, Sets submenu | Each set has a check mark when the app is in it; choosing it adds or removes the app | No error expected |
| SET-12 | Last app removed | You remove a set's only app | The set stays; its row says "No apps" and its choices are disabled; Delete Set… still works | No error expected |
| SET-13 | No change | You apply a choice to a set and no app changes | A note under the set row: "No change: each app already has this choice or a longer one." Some apps kept a longer rule: "N apps kept a longer choice." | Note clears at the next choice for that set |
