<!-- bmad:context -->
<!-- Verified 2026-12-26 against 2f3c8fb98f62b2ca5fda0257e85927ab19a3c6ad. Managed by bmad-project-context; edits inside this block are replaced on refresh. Keep anything you want preserved outside the markers. -->

## Upfront

A macOS 26 menu bar app that hides the app you switch away from. Swift 6.2 package with no Xcode project: SwiftUI, AppKit and the Accessibility API. Behaviour specs are in `docs/behaviour/`, user docs in `README.md`.

## Policy

- Keep plans, tickets and private notes out of this public repo; they go in the parent workspace's `_bmad-output/upfront/`. Only README, LICENSE, AGENTS.md, CLAUDE.md, `docs/`, `release-notes/`, `design/` (icon sources), code and its tool settings (`.github/`, `.swift-format`) go here.
- Keep the WinDock MIT notice in `LICENSE` and the credit line in `Sources/Upfront/Accessibility.swift`: that code is ported.

## Where things are

- Put decision logic in `Sources/Core/` with a Swift Testing test in `Tests/CoreTests/`; the app target cannot be unit tested.
- Accessibility and window server calls go in `Sources/Upfront/Accessibility.swift`; event handling in `Engine.swift`.
- Each behaviour has an ID in `docs/behaviour/<feature>.md`. A test that covers a row cites its ID in the test name.

## Running and verifying

- Run `scripts/bundle.sh` to test, build and sign. For tests alone, run `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test`: `xcode-select` points to the Command Line Tools, and a bare `swift test` fails to build there.
- Before each push, run the checks CI runs, with `DEVELOPER_DIR` set as above: `swift format lint --strict -r Sources Tests Package.swift`, `swift build -Xswiftc -warnings-as-errors` and `swift test`. `swift format -i -r Sources Tests Package.swift` fixes format findings. After a change in `.github/workflows/`, also run `uvx zizmor --offline .github/workflows`, which CI's zizmor job matches.
- Run `scripts/release.sh` only while the owner is at the Mac: it reads the Sparkle key with `op`, which waits for a 1Password approval.
- Ask before `scripts/bundle.sh --install`: it quits and replaces the app in `/Applications` on the owner's desktop.
- Check the UI in the Atlas helper login, but test hiding on the real Mac: the helper has no Accessibility permission for Upfront.
- Watch decisions with `/usr/bin/log stream --level debug --predicate 'subsystem == "dev.kelsoe.upfront"'`. In zsh, a bare `log` is a builtin.

## Conventions that differ from defaults

- The app target uses MainActor default isolation. Observer callbacks enter it with `MainActor.assumeIsolated`.
- Read settings from UserDefaults at each event through `SettingsKey`; views bind the same keys with `@AppStorage`. Never copy a setting into engine state.
- Sign with the Developer ID, as `bundle.sh` does by default. An ad hoc signature loses the Accessibility permission on each build.

## Known pitfalls

- A `ScrollView` in the `MenuBarExtra` window has no height of its own. Size it from its measured content, as `AppListView` does.
- Do not read `.now` in a panel view's body. Each redraw would give every row a new time, so each keystroke in the filter would redraw every row. The panel's `now` changes once a minute, when it opens and when the rules change.

<!-- /bmad:context -->

## Updates (Sparkle)

- Sparkle is a dependency of the `Upfront` target only. Keep `Core` and its tests free of it. Its tools (`generate_appcast`, `sign_update`) are in `.build/artifacts/sparkle/Sparkle/bin/` after a build.
- `scripts/bundle.sh` embeds `Sparkle.framework` with `ditto`, deletes its XPC services (the app is not sandboxed) and adds the rpath `@executable_path/../Frameworks`. It signs `Autoupdate`, `Updater.app`, the framework, then the app, with one identity and without `--deep`. Keep that order.
- Sparkle compares `CFBundleVersion`, which `bundle.sh` sets to the commit count. Release from a full clone: a shallow clone gives a low count.
- The EdDSA private key is `SPARKLE_ED_PRIVATE_KEY` in the 1Password Environment `code-signing`. `release.sh` reads it with `op` and pipes it to the tools. It uses the service account token in the login Keychain item `kelsoe-code-signing`, so no 1Password prompt opens. Never write the key to a file, the Keychain or the repo. `SUPublicEDKey` in `scripts/Info.plist` is its public key.
- Each release carries its own `appcast.xml` with one item. `SUFeedURL` points at `releases/latest/download/`, so drafts and pre-releases never reach users.
- `Updates` mirrors Sparkle's settings through KVO; Sparkle keeps them in Upfront's preferences, so do not add `SettingsKey` entries for them. Its user-driver delegate records a version that a scheduled check found, for the menu bar dot and the panel row.
