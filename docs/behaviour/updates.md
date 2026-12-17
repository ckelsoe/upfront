# Updates (UPDATE)

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| UPDATE-01 | Manual check, newer version | Settings > Check for Updates…; feed lists a higher `CFBundleVersion` | Sparkle's update window comes to the front; Install replaces the app and relaunches it | Feed or download fails: Sparkle's error alert; the app keeps running |
| UPDATE-02 | Manual check, up to date | Same, feed has no higher version | "You're up to date" | No error expected |
| UPDATE-03 | Permission | Second launch, the person has not chosen | Sparkle asks once whether to check automatically; the answer is kept | No error expected |
| UPDATE-04 | Automatic checks switch | Settings toggle | Shows and changes the automatic-check setting | No error expected |
| UPDATE-05 | Scheduled check finds an update | Another app is in front | The update window waits behind other windows without taking focus; the menu bar icon shows a dot and the panel shows the new version with a Show button; no gentle-reminder warning in the log | No error expected |
| UPDATE-06 | Release feed | `scripts/release.sh` | The release has `appcast.xml` beside the zip; its item links to this tag's zip and its signature verifies | Missing key or tool: the script stops before `gh release create` |
| UPDATE-07 | Automatic install switch | Settings toggle, or Sparkle's second-launch checkbox | Shows and changes automatic download and install; off until the person turns it on; when on, an update installs without asking | No error expected |
| UPDATE-08 | Reminder cleared | The person clicks Show in the panel or brings the update window forward, or the update session ends | The update window comes to the front; the dot and the panel row go away | No error expected |
