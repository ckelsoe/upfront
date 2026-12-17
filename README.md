# Upfront

Upfront keeps your Mac screen on the app you work in. When you switch apps, Upfront hides the app you left. The apps you choose stay open, always or for a set time.

A click on the Dock icon of the front app hides that app, as on the Windows taskbar.

## Why Upfront

On a Mac, each app you open stays on screen until you hide it, and old windows pile up behind your work. Upfront hides them for you. Pick the few apps you want next to your work, such as a terminal or a browser, and Upfront leaves them open. Need a reference app for an afternoon? Keep it open for 4 hours, and Upfront takes care of it after that.

## Features

- Hides the previous app when you switch apps. It hides only apps on the same display as the new app, so each display keeps its own work.
- Hides the front app when you click its Dock icon. When the app has no open window, the click opens or restores a window instead.
- Gives each app a keep-open choice in the menu bar panel:
  - **Auto-Hide**: the default.
  - **Keep Open**: until you change it.
  - **Keep Open Until I Quit It**: until the app quits. The panel shows "Kept open until quit".
  - **Keep Open for 1, 2 or 4 Hours**, or **Keep Open Until Midnight**. The panel shows the time left, for example "Kept open · 52m left".
- Lists your sets, then the kept-open apps, then the apps that hide. A filter finds an app or a set by name.
- Saves the kept-open apps as a named set, so one click gives a group of apps the same choice.
- In minimize mode, keeps the windows you pick open while the other windows of the app minimize.
- Hides an app like ⌘H does, or minimizes its windows into the Dock.
- Keeps your choices after a restart.
- Starts at login. It adds no icon to the Dock.
- Updates itself. It checks for a new version once a day and asks before it installs one, unless you turn on automatic install.
- Copies the "Never auto-hide" list from WinDock on first launch, if you used WinDock on this Mac.

## Requirements

- macOS 26 or later.
- The Accessibility permission. Upfront uses it to see Dock clicks and to hide or minimize apps.

## Install

1. Download the zip file from the [latest release](https://github.com/ckelsoe/upfront/releases/latest). Open it, move Upfront to the Applications folder, then open Upfront.
2. Quit WinDock or any other app that hides apps. When two such apps run, both hide apps.
3. When macOS asks, allow Upfront in the Accessibility settings. The **Allow…** button in the Upfront panel opens them for you.
4. Click the Upfront icon (two windows) in the menu bar, and choose the apps that stay open.

To build from source instead, install Xcode in the Applications folder, then run:

```sh
git clone https://github.com/ckelsoe/upfront.git
cd upfront
scripts/bundle.sh --install
```

## Use Upfront

Click the Upfront icon in the menu bar to open its panel.

| Part | What it does |
|---|---|
| Update row | Shows when the daily check finds a new version. Click **Show** to see the update. |
| On/off switch | Turns all hiding on or off. The line below it says how many apps are kept open. |
| Filter | Shows only the sets and apps whose name contains the text. Case and accents do not matter. |
| Sets | Shows each saved set with its number of apps and how many of them are kept open. Click the arrow to see the apps of a set. |
| Kept open | Shows each app with a keep-open choice, running or not. An app that is not running shows in grey. **Save as Set…** saves these apps under a name. |
| Hides when you leave | Shows the other running apps. Upfront hides each of them when you switch away. |
| Settings… | Opens the Settings window. |
| Quit Upfront | Stops the app until the next login or start. |

To change the choice of an app, click the status or the arrow at the right end of its row. In the menu, **Sets** adds the app to a set or removes it. A check mark shows each set that holds the app.

When a timed choice ends, Upfront hides the app within 30 seconds if a switch would hide it. That is, the app is behind the front app on the same display. If the app is in front or on another display, it stays on screen until you leave it.

An app kept open until you quit it goes back to auto-hide when it quits. If it is not running when Upfront starts, it also goes back to auto-hide.

To give every app in a set the same choice, click the status at the right end of the set's row. An app in the set keeps a choice that lasts longer. Keep Open lasts longest, then Until I Quit It, then the later end time. **Auto-Hide** applies to every app in the set. When an app keeps a longer choice, or when no app changes, a note under the set says so.

A set can hold apps that are not running: they get the choice and show in grey. An app that is no longer installed shows its bundle ID. A set with no apps stays until you delete it. **Delete Set…** asks first, and the apps of the set keep their choices. When you save a set with the name of another set, the panel says that the new set replaces it.

In minimize mode, the menu of a running app lists its windows. Choose a window, then **Keep This Window Open**. When you switch away from the app, its other windows minimize and that window stays. A click on the app's Dock icon still minimizes every window. A window choice ends when the window closes, the app quits or Upfront quits.

## Settings

| Setting | What it does |
|---|---|
| Hide the previous app when you switch apps | On by default. |
| Hide the front app when you click its Dock icon | On by default. |
| Hide method | **Hide the app (like ⌘H)**, the default, or **Minimize its windows into the Dock**. For minimize, Upfront offers to turn on the Dock setting "Minimize windows into application icon". When you click **Turn On**, the Dock restarts. |
| Start at login | Adds or removes the login item. On by default. |
| Permissions | Lists each permission Upfront uses, with its state and a button. **Accessibility**: "Allowed" with **Open Settings…**, or "Not allowed: Upfront cannot hide apps" with **Allow…**. **Login Items**: "Allowed", "Needs approval in Login Items", "Off: Start at login is off" or "Not found", with **Open Login Items…**. |
| Check for Updates… | Looks for a new version now. When the update window is already open, it brings that window to the front. The button is off only while Upfront checks or downloads in the background, with no window open. |
| Check for updates automatically | Turns the daily check on or off. |
| Download and install updates automatically | Off by default. When it is on, Upfront downloads each new version in the background and installs it when Upfront quits. It needs the daily check. |

## Updates

Upfront uses [Sparkle](https://sparkle-project.org) to update itself. Once a day, it reads a small file on GitHub that names the newest version. When a newer version is there, Upfront shows it and asks you to install it. When **Download and install updates automatically** is on, Upfront does not ask. It downloads the update in the background and installs it when Upfront quits, for example when you quit it, log out or restart. If Upfront runs for a long time, the update window opens so that you can install it.

On the second launch, Upfront asks whether to check for updates automatically. The same window has a checkbox to download and install updates automatically. That checkbox is off unless you turn it on. You can change both choices in Settings at any time. **Check for Updates…** works with the daily check on or off.

The update window from the daily check does not take focus. It waits behind your other windows, and the Upfront icon in the menu bar shows a dot. The panel shows the new version with a **Show** button, which brings the window to the front.

Each update is signed. Before Sparkle installs an update, it checks the update's signature and the Apple Developer ID of the new app.

A check reads one small file from GitHub, and GitHub redirects the request to its download servers. The request holds the Upfront and Sparkle versions and the standard headers that macOS adds, such as your preferred language. GitHub sees your IP address. To install an update, Upfront downloads its zip file from GitHub. Upfront sends nothing else: Sparkle's system profile stays off.

## Privacy

Upfront collects no data. It connects to the network only to check for and download updates, as [Updates](#updates) describes. It stores its settings, your keep-open choices and your sets in its macOS preferences. It changes one setting outside itself, the Dock setting above, and only when you click **Turn On**.

## Build from source

You need Xcode. Version 0.1.0 was built with Xcode 27.2.

```sh
scripts/bundle.sh            # test, build and sign into build.noindex/
scripts/bundle.sh --install  # also replace /Applications/Upfront.app and start it
```

`bundle.sh` signs with the first Developer ID Application identity in your keychain, or ad hoc when there is none. Set `CODESIGN_IDENTITY` to pick another identity. A stable signature keeps the Accessibility permission across rebuilds. After an ad hoc build, macOS asks for the permission again.

The code has two parts:

- `Sources/Core`: the keep-open rules, with tests in `Tests/CoreTests`.
- `Sources/Upfront`: the menu bar app, the Settings window and the Accessibility calls.

To see what Upfront does as you switch apps, stream its debug messages:

```sh
log stream --level debug --predicate 'subsystem == "dev.kelsoe.upfront"'
```

## Known limits

- macOS hides whole apps, so in hide mode a choice applies to every window of an app. To keep one window open, use minimize mode.
- Tests on Macs with 2 or more displays are still to come.

## Credits

Upfront grew from the idea of [WinDock](https://github.com/Songhoonma/WinDock), which makes the Mac Dock work like the Windows taskbar. Upfront is a new code base. Parts of its Accessibility code come from WinDock, © 2026 L2M Group Ltd., under the MIT license.

## License

MIT. See [LICENSE](LICENSE).
