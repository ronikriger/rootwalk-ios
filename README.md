# Rootwalk for iPhone

A code-cracking puzzle game powered by your steps. Apple Health steps become
bandwidth, and bandwidth pays for guesses on a daily 4-digit vault. The daily
code is the same as on the web prototype, so both open the same vault each day.

This is version 0.1, week 1 of the plan: the core loop. Game Center, the AI
guard mission and the store page come later.

## What's here

| Folder | What it holds |
| --- | --- |
| `RootwalkCore/` | The game rules as a Swift package: codes, scoring, bandwidth, streaks, story, share text. No UI, fully tested. |
| `App/` | The SwiftUI app: Health step reading, the street-and-roots scene, the breach screen and results. |
| `project.yml` | Recipe for the Xcode project (made with XcodeGen). |

## Run it on your iPhone

You need a Mac with Xcode 15 or later.

1. Install XcodeGen and make the project:
   ```bash
   brew install xcodegen
   ```
   ```bash
   cd rootwalk-ios && xcodegen
   ```
2. Open `Rootwalk.xcodeproj`.
3. Click the Rootwalk target, open **Signing & Capabilities**, choose your
   team, and change the bundle ID from `com.example.rootwalk` to your own,
   such as `com.yourname.rootwalk`.
4. Plug in your iPhone, pick it as the run destination and press Run.
5. On first launch, allow Rootwalk to read Steps.

The simulator works too. Add steps in the simulator's Health app, or use
**Test controls** at the bottom of the screen, which only appear in debug
builds.

If Xcode won't add the HealthKit capability with a free Apple ID, you'll need
the paid Apple Developer Program ($99 a year), which TestFlight needs anyway.

## Test the game rules

On a Mac or Linux with Swift installed:

```bash
cd RootwalkCore && swift test
```

The 17 tests cover the daily codes against the web prototype, rising guess
costs, steps that only go up, sniff and probe, notes, streaks, saving, and the
share card.

## Tuning

Every number lives in `RootwalkCore/Sources/RootwalkCore/Rules.swift`:
10 MB free a day, 100 steps per MB, guesses from 4 MB rising by 1, sniff 8 MB,
probe 20 MB, 8 guesses before the trace closes.

## Privacy

Rootwalk only reads your step count, never writes to Health, and keeps
everything on the phone in one file (`rootwalk.json` in Application Support).
