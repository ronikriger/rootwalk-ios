# Rootwalk for iPhone

A code-cracking puzzle game powered by your steps. Apple Health steps become
bandwidth, and bandwidth pays for guesses on a daily 4-digit vault that's the
same for everyone.

"Hacking" is only the theme. The companies and characters are made up, and
nothing real is accessed.

## What's in the game

- **Daily vault** with sniff, probe, notes, streaks, ranks and a share card
- **Season 1**, a 28-message story that moves on each time you crack a vault
- **Guard missions**: talk your way past a guard played by Apple's on-device
  model (iOS 26 and an iPhone with Apple Intelligence)
- **Training**, free and unlimited
- **Rootwalk Plus**, a monthly subscription for past vaults and unlimited guards
- **Game Center** leaderboards and achievements, and optional reminders

## What's in the repo

| Folder | What it holds |
| --- | --- |
| `RootwalkCore/` | The game rules as a Swift package, with tests. No UI. |
| `App/` | The SwiftUI app. |
| `AppTests/` | Tests of the app's logic, and the screenshot maker. |
| `docs/APP_STORE.md` | Every step to TestFlight and the App Store, with IDs and store text in English, Hebrew and Portuguese. |
| `docs/PRIVACY.md` | The privacy policy the app links to. |
| `project.yml` | Recipe for the Xcode project (made with XcodeGen). |

## Run it on your iPhone

You need a Mac with Xcode 26 and an iPhone on iOS 17 or later.

1. Install XcodeGen and make the project:
   ```bash
   brew install xcodegen
   ```
   ```bash
   cd rootwalk-ios && xcodegen
   ```
2. Open `Rootwalk.xcodeproj`.
3. Click the Rootwalk target, open **Signing & Capabilities**, choose your
   team, and change the bundle ID from `com.example.rootwalk` to your own.
   Running `xcodegen` again resets both, so put them in `project.yml` to keep
   them.
4. Plug in your iPhone, pick it as the run destination and press Run.
5. On first launch, allow Rootwalk to read Steps.

In the simulator, use **Test controls** at the bottom of the screen to add
steps or skip a day. They only appear in debug builds.

If Xcode won't add a capability with a free Apple ID, you'll need the paid
Apple Developer Program ($99 a year), which TestFlight needs anyway.

## Tests

Every push builds the app and runs all tests on a Mac through GitHub Actions,
then updates the [screenshots](https://github.com/ronikriger/rootwalk-ios/tree/screenshots).
The game rules can also be tested on Linux:

```bash
cd RootwalkCore && swift test
```

## Tuning

Every number lives in `RootwalkCore/Sources/RootwalkCore/Rules.swift`.
