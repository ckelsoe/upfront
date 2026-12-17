# The menu bar panel (PANEL)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| PANEL-01 | Kept open section | Apps have active rules, running or not | They show first under "Kept open", by name; not running in grey (KEEP-07) | No error expected |
| PANEL-02 | Other apps | Running apps with no active rule | They show under "Hides when you leave", by name; the choice control is a chevron only | No error expected |
| PANEL-03 | Filter | You type in the filter field | Sets, kept-open and other apps whose name contains the text show; case and accents ignored | No match: "No apps match “text”." |
| PANEL-04 | Subtitle | N apps are kept open | 0: "Hides the app you switch away from."; 1: "1 app kept open"; N: "N apps kept open" | No error expected |
| PANEL-05 | VoiceOver and tooltip | A row's choice menu | Label is "App name, status"; a not-running app's tooltip is "Not running"; no bundle ID shows | No error expected |
| PANEL-06 | Footer | The panel is open | The footer holds only Settings… and Quit Upfront | No error expected |
| PANEL-07 | Filter field look | The panel is open | The field has a magnifying glass, a solid background, an edge with at least 3:1 contrast, the placeholder "Filter apps and sets", a clear button while it has text, and an accent edge while focused | No error expected |

With no filter text, the sections show in this order: Sets (if any), Kept open (if any), Hides when you leave. When a timed rule ends while the panel is open, its app moves to "Hides when you leave" at the next minute redraw. The filter does not take focus when the panel opens.
