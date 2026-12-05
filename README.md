# Brick

A personal iPhone app blocker, built on [Foqos](https://github.com/awaseem/foqos) by Ali Waseem
(MIT license). It adds Bambu Lab spool unlocking and a look modelled on the Brick app.

This repository is for private, personal use. It is not affiliated with Brick LLC, Bambu Lab or the
Foqos project. The name and look imitate a commercial product, so don't publish or distribute it.

## What it does

- **Brick device** locks a mode with one tap, with no tag or code. Timer modes still ask for their
  settings first.
- **Unbrick** with a QR code, a Bambu Lab spool, or the mode's own strategy.
- Light home screen while unlocked, near-black screen with a timer while Bricked.
- Matching Live Activity, Dynamic Island, blocked-app screen and app icon.

Foqos profiles are called "modes" on the home screen. The original Foqos features (schedules,
breaks, insights, widgets and so on) are still there.

## Setup

1. Install the app (see [Building](#building)) and allow Screen Time access.
2. Create a mode and choose the apps and websites to block.
3. Set up at least one way to unbrick (QR code or spool) before you lock.
4. To see the Live Activity, turn on **Live Activity** in the mode's settings and tap **Allow** if
   iOS asks.

## Unbricking with a QR code

Use **Unbrick with QR code** on the home screen. The Camera app won't open these codes in Brick.

- By default the mode's own code works. Create it from the actions menu on the mode's edit screen
  (**Generate QR code**), then print it or keep it on another device.
- To use your own QR code or barcode, register it under **Physical Unlocks** in the mode's settings.
  Once a mode has any physical unlock item, the home screen button accepts only its registered QR
  codes.

## Unbricking with a Bambu Lab spool

Bambu spool tags are MIFARE Classic, which apps can't read through Core NFC. A Shortcuts NFC
automation can recognise them, so Shortcuts does the scanning and runs a Brick action.

1. In **Shortcuts → Automation → + → NFC**, tap **Scan**, hold the iPhone to the spool tag and
   name it.
2. Choose **Run Immediately** and turn **Notify When Run** off.
3. Add the action **Lock or Unlock with Spool** (listed under Brick) and pick a mode.
4. A spool usually has a tag on each side with a different ID. Make a second automation if you want
   both sides to work.

The action starts the mode if it is off and stops it if it is on. It refuses to replace a different
active mode and respects Hard Mode. With **Require Foqos to Stop** on, it can start the mode but
reports an error instead of stopping it.

## Limitations

- Shortcuts doesn't pass the tag's ID to the app, so the spool check exists only in the automation.
  Running the action by hand unlocks without the spool.
- A mode using the **Manual** strategy can be unbricked with **Unbrick device** and no scan. Use the
  **QR Code** strategy if you want a scan to be required.
- With the QR Code strategy, register a code under **Physical Unlocks**. Without one, a session
  started by the spool can be ended by scanning any code through **Unbrick device**.
- Keep **Emergency Unblock** on, or another way out, in case a code or spool is lost.
- The `foqos.app` universal link is removed from this build, so those links don't open the app.
- iOS draws a blue edge around dark buttons on the blocked-app screen. The button is light to hide
  it.

## Building

Requirements: a Mac with Xcode, and a paid Apple Developer account (NFC and Family Controls aren't
available to free personal teams).

```bash
git clone git@github.com:matthberendt/brick.git
cd brick
open foqos.xcodeproj
```

Select the `foqos` scheme and your iPhone, then Run. To build under a different Apple team, change
the development team in the project and replace `com.zu557fpjcf.foqos` in the bundle identifiers,
app group, entitlements and source files.

Run the unit tests (set the destination to a simulator you have):

```bash
make test TEST_DESTINATION='platform=iOS Simulator,name=iPhone 18 Pro'
```

The `make app-release` and `make mac-release` targets are inherited from Foqos and are not set up
for this repository.

## Changes from Foqos

| Area | File |
| --- | --- |
| Spool action for Shortcuts | `Foqos/Intents/ToggleSpoolProfileIntent.swift` |
| Spool toggle, QR lock/unlock, scan-free lock | `Foqos/Utils/StrategyManager.swift` |
| Home and locked screens | `Foqos/Views/PuckHomeView.swift` |
| Live Activity and Dynamic Island | `FoqosWidget/FoqosWidgetLiveActivity.swift` |
| Blocked-app screen | `FoqosShieldConfig/ShieldConfigurationExtension.swift` |
| Icon | `Foqos/foqos-icon.icon` |
| Tests | `foqosTests/FoqosControlTests.swift` |

Internal names (targets, schemes, folders) still say Foqos. To pull in upstream updates:

```bash
git remote add upstream https://github.com/awaseem/foqos.git
git fetch upstream
git merge upstream/main
```

## License

Foqos is released under the MIT License. The original copyright notice is kept in
[LICENSE](LICENSE).
