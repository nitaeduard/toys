# Toys

Small macOS toys in a single Xcode project. Currently the main one is **Snowfall**.

## Snowfall

A menu-bar app (❄︎) that makes it snow over your desktop. Snow falls over every window, piles up on window tops, desktop widgets, the Dock and desktop icons, and falls off when they move.

<p align="center">
  <img src="docs/images/snowfall.jpg" alt="Snowfall: snow piled on Xcode and Safari windows, desktop widgets and the Dock, with icicles and a snowman" width="900">
</p>

- **Piles that follow shapes:** snow builds up along the top of each window and hugs its rounded corners. On desktop icons it follows the icon's real outline. Once a pile is full, extra snow hangs over the front edge until a chunk breaks off.
- **Cascades:** snow knocked off a window tumbles down and can land on the windows below. A bare surface catches most of it; where snow already lies, most of it tumbles on.
- **Moving things shake it off:** moving, resizing, closing, minimising or hiding a window drops its snow. When a window comes to the front, it shakes its snow off as well. Switching Spaces keeps each window's snow for when you come back.
- **Ice and icicles:** snow that lies undisturbed for a couple of minutes starts packing into pale blue ice from the bottom up, and is mostly ice after about 10 minutes. Flakes blown against the side of a window stop there and melt. Their water freezes into icicles at that window's top corners. Ice and icicles break off as shards when the window moves or comes to the front.
- **Ground and Dock:** snow collects in drifts along the bottom of each screen. With Dock snow on, falling snow settles on top of the Dock. Snow knocked off the Dock when you hover over it falls off the screen.
- **Snow helpers:** someone comes to clear a screen's ground snow when it gets deeper than half the Dock's height anywhere, or covers more than 70% of the screen's width. Each visit is one of six helpers, picked at random:
  - an elf who shovels the snow back over its shoulder
  - a snowplough that pushes a growing mound of snow off the far edge, beacon flashing
  - a penguin that belly-slides across, then waddles back
  - a kid with a snowblower that blows the snow high into the air
  - a reindeer that kicks the snow aside as it trots across
  - a snowman builder who rolls the snow into a ball and leaves a snowman behind. A screen keeps up to two snowmen. They stay until you clear the snow, and they slowly melt in the thaw.
- **Thaw:** during the day, icicles drip and get shorter, and snowmen slowly melt. The snow on window tops, the Dock and the ground stays. Optionally, it snows less by day and more at night.
- **Off switch:** turn the snow off from the menu (or Option-click ❄︎) and back on with one click, without quitting. While it's off the snow is hidden, Snowfall uses no CPU, and ❄︎ is dimmed.
- **Battery-friendly:** the animation pauses while the screens sleep, the Mac is locked, you switch to another user, or Low Power Mode is on, and optionally whenever the Mac runs on battery. The snow that's already there stays visible, and the ❄︎ menu says why it's paused.

### Menu

| Item | What it does |
|---|---|
| Turn Snow Off / Turn Snow On (⌘S while the menu is open) | Hides the snow and stops all animation and polling, or brings it back. The snow comes back as you left it; snow on windows that moved meanwhile falls off. ❄︎ is dimmed while it's off, and the choice is kept across launches. **Option-click ❄︎** does the same without opening the menu |
| Paused: … | Shown only while the snow is paused, with the reasons: on battery power, Low Power Mode, screen locked, screens asleep or switched to another user. On battery power, it opens Settings, where you can turn off Pause on battery power |
| Clear Snow | Removes all the snow at once. Unavailable while the snow is off |
| Send a Helper | Sends one of the checked helpers to clear the bottom of every screen now. Shows "Send the Elf" when the elf is the only helper (or none are checked). Unavailable while the snow is off |
| Snow on Dock & Desktop Icons | Turns snow on the Dock and desktop icons on or off. Needs the Accessibility permission |
| Settings… (⌘,) | Opens the Settings window |
| Quit Snowfall | Quits Snowfall |

### Settings

Changes take effect right away and are kept across launches. **Restore Defaults** puts everything back, except the Snow switch and Launch at login.

| Setting | Default | What it does |
|---|---|---|
| Snow | On | The same switch as Turn Snow Off / On in the menu |
| Amount | Normal | Light, Normal, Heavy or Blizzard: 0.4×, 1×, 2× or 3.5× the usual number of flakes. The density still follows your screens' area, and the total is capped at 2000 flakes. When you change it, flakes come in or leave gradually |
| Shake snow off a window when it comes to the front | On | When off, bringing a window to the front leaves its snow where it is. Moving, resizing, closing, minimising and hiding still drop it |
| Ice and icicles | On | When off, no ice or icicles form, and any that are there go |
| Freezes | Middle | How soon snow starts packing into ice and how fast icicles grow, from 4× slower to 4× faster |
| Thaw during the day | On | Icicles drip and get shorter, losing about half their length in 8 minutes in the middle of the day, and snowmen slowly melt. The snow itself stays. Nothing melts at night |
| Lighter snow by day, heavier at night | Off | About 0.6× the chosen amount by day and 1.3× at night, easing in and out around the start and end of the day |
| Daytime | Fixed hours, 08:00–18:00 | Used by the two settings above. **Sunrise to sunset** asks once for your location and then uses the real sunrise and sunset times for your location. Until it has your location, or if you don't allow it, it uses the fixed hours |
| Snow helpers | All on, come on their own | Which helpers can come, and whether they come by themselves when the ground snow gets deep. When they don't, they only come from the menu |
| Pause on battery power | Off | Also pauses while the Mac runs on battery |
| Launch at login | Off | Adds Snowfall to **System Settings › General › Login Items**. If macOS asks for approval there, the window shows a button that opens it |

### Permissions

Snowfall asks for your location only if you choose **Sunrise to sunset** as daytime. It uses the location only to work out sunrise and sunset times.

Windows and desktop widgets need no permission: Snowfall only reads their positions. The Dock and desktop icons aren't windows, so their frames come from the Accessibility API. Snowfall asks for that permission once on first launch. You can grant it later in **System Settings › Privacy & Security › Accessibility**, or from the menu.

## Building

Requires **Xcode 27**. The project uses Xcode 27's new project format (`Toys.xcodeproj/project.xcproj`), which older Xcode versions can't open. It targets macOS 26.7.3 or later.

1. Set up signing (one time). Copy the example config and fill in your team ID and bundle ID prefix:

   ```bash
   cp Config/Local.example.xcconfig Config/Local.xcconfig
   ```

   `Config/Local.xcconfig` is git-ignored, so your signing details stay out of the repo.

2. Build and launch Snowfall:

   ```bash
   Scripts/build-snowfall.sh
   ```

   The script finds an Xcode 27 install even if `xcode-select` points to an older one. It builds the Release configuration into `build/DerivedData`, quits any running Snowfall, and opens the new build. Pass `Debug` to build that configuration instead.

### Tests

The `SnowfallTests` target uses Swift Testing. It covers the snow model: pile shapes and capacity, sliding and draping, catching falling snow, and which parts of a pile are hidden behind surfaces in front. It also covers the settings (defaults, clamping, storage), how the pause reasons combine with the off switch and how the menu explains them, the snow amount, ice speed, the icicle thaw, helper picking, and the day cycle (daylight, warmth, and sunrise and sunset against published times). The model sources are compiled straight into the test bundle, so the tests don't launch the app.

```bash
DEVELOPER_DIR=/path/to/Xcode27.app/Contents/Developer xcodebuild -project Toys.xcodeproj -scheme SnowfallTests -destination 'platform=macOS' test
```

## Layout

```
Snowfall/            the menu-bar app
  main.swift           app entry point
  AppDelegate.swift    menu, overlay windows per screen, frame loop, polling, pausing, applying settings
  World.swift          the simulation: flakes, falling clumps, cascades, ground, drips, window tracking
  Helpers.swift        the snow helpers and snowmen
  SnowView.swift       rendering: cached pile tiles, flake/clump/drop and elf sprites, helper layers
  HelperSprites.swift  drawings of the other helpers, snowmen, the snowball and water drops
  Settings.swift       settings in UserDefaults, location for sunrise/sunset, launch at login
  SettingsWindow.swift the Settings window (SwiftUI)
  AXScanner.swift      Dock, desktop icon and widget frames via Accessibility
  IconShapes.swift     measures the outline of each desktop icon or thumbnail
SnowfallModel/       snow model shared by the app and the tests
  Pile.swift           surfaces and their snow height maps, ice, icicles and their thaw
  FlakeDensity.swift   how many flakes for the screens' area and the snow amount
  SnowSettings.swift   the settings as plain values: defaults, clamping, storage; the helpers
  PauseState.swift     pause reasons (off switch, sleep, lock, power) and what they add up to
  DayCycle.swift       daytime, warmth for the thaw, day/night snowfall, sunrise and sunset
SnowfallTests/       Swift Testing tests for the model
MyApp/               "Toys" target: still the Xcode SwiftUI template, a placeholder
Config/              xcconfig for local signing (example committed, real one git-ignored), Snowfall.entitlements
Scripts/             build-snowfall.sh
```

### How Snowfall works

- Each screen gets a transparent, click-through, borderless overlay window. It floats above normal windows on every Space.
- Window frames and their front-to-back order come from `CGWindowListCopyWindowInfo`, checked 5 times a second.
- Dock, desktop icon and widget frames come from the Accessibility API on a background queue.
- Every surface gets a pile: a height map of snow along its top edge, one column per 3 points. Columns hidden behind something in front aren't drawn and can't catch snow.
- Frames are driven by the display link. Piles are drawn into cached tiles that only redraw when their snow changes. Newly landed snow is batched, so a tile redraws at most 8 times a second; snow knocked off or covered by a window shows at once. Flakes, falling clumps, drops, the helpers and snowmen are pre-rendered sprites.
- Turning the snow off is one more pause reason, and it wins over the others: while it's set, waking the screens or unlocking can't restart the snow. Paused or off, the display link and every timer (window list, Accessibility, time of day) stop; off also hides the overlay windows.
- Settings are applied once when they change, never read per frame. The time of day is checked every 30 seconds. The thaw runs with the ice, every 2 seconds, and only touches icicles, so it rarely causes a redraw.

## Debugging

Snowfall logs Accessibility and pause state changes:

```bash
log stream --predicate 'process == "Snowfall"'
```

At launch it also writes the Accessibility trees it reads to `~/Library/Logs/Snowfall-diagnostics.txt`. They're used to calibrate surface shapes.
