<p align="center"><img src="docs/icon.png" width="128" alt="Moffo app icon"></p>

# Moffo

A tiny, squishy jelly that lives in your Mac menu bar. Think tamagotchi: feed it, play with it, give it a bath, put it to bed and let it study. Ignore it and it gets sick… and eventually dies.

Free and open source. Native SwiftUI, no dependencies. English and Italian.

<p align="center"><img src="docs/popover.png" width="320" alt="Moffo's window: the jelly playing, its stats and the action buttons"></p>
<p align="center"><img src="docs/moods.png" alt="Moffo's looks: egg, baby, child, studying, shiny adult, grumpy adult, sick, sleeping, gravestone"></p>

## Features

- Tap the egg 10 times to hatch it, then it grows: **baby** (day 1), **child** (days 2–3), **adult**
- The adult form depends on how well you cared for it: **shiny**, classic or **grumpy**
- Stats: **Fullness, Hygiene, Energy, Fun, Smarts, Health** and an overall **Happiness** index. Click the rings for details
- Actions: Feed, Play, Bath, Sleep/Wake, Study, Medicine. Each one takes a little time and energy, and pays off when it ends. A neglected stat recovers slowly, so hours of neglect take several actions to undo. Hover a button to see the numbers
- **Study**: Moffo studies for 3 minutes, then tells you a useful or curious fact
- Poops every ~4 hours. Too many poops or an empty stat make it sick, and a sick Moffo loses health until it dies
- Ignored, it lives about 2 days. While the Mac is off or asleep time runs at ¼ speed, so a weekend away is fine
- Asleep, its needs and sickness run at ¼ speed too, and at night (22:00–8:00) it doesn't wake up by itself: wake it, or it gets up at 8
- A small graveyard keeps your past Moffos
- macOS notifications when it needs you: they ring again more urgently if nobody comes, warn an hour before it gets sick, say how long it has left when its health is critical, and still arrive while Moffo is closed. While it sleeps only a critical Moffo calls, at most once an hour
- An optional "Open at login" checkbox
- At Christmas time (December 8 to January 6) Moffo wears a Santa hat, in the menu bar too. It snows, it plays with a snowman, bathes in snowflakes and eats panettone
- The menu bar icon changes with its mood and shows a progress ring while it's busy

## Requirements

- macOS 14 (Sonoma) or later
- Xcode or the Xcode Command Line Tools (Swift 5.9+) to build it

## Install

Download `Moffo.dmg` from the [latest release](https://github.com/andrearufo/moffo/releases/latest), open it and drag Moffo into Applications. Every push to `main` publishes a new release, and Moffo shows a banner in its window when one is out: download it and drag it over the old one.

The app is ad-hoc signed, not notarized. The first time macOS blocks it: open System Settings → Privacy & Security and click "Open Anyway". Apple Silicon only for now.

Or build it yourself:

```bash
git clone https://github.com/andrearufo/moffo.git
cd moffo
./scripts/build-app.sh
cp -R build/Moffo.app /Applications/
open /Applications/Moffo.app
```

To start Moffo at login, tick "Open at login" at the bottom of its window.

## Development

```bash
swift test                                   # simulation tests
./scripts/build-app.sh && open build/Moffo.app
```

Time warp for testing: `MOFFO_SPEED=60` makes one real minute last one Moffo hour.

```bash
pkill Moffo; MOFFO_SPEED=60 build/Moffo.app/Contents/MacOS/Moffo
```

Moffo keeps a diary of what it does (actions, sickness, time away, hourly stats, errors) in `~/Library/Logs/Moffo/moffo.log`: click "Log" in its window, or `tail -f ~/Library/Logs/Moffo/moffo.log`.

Reset Moffo (new egg, empty graveyard): `pkill Moffo; defaults delete dev.rufo.moffo`

Try another language: `defaults write dev.rufo.moffo AppleLanguages '(en)'` (remove it with `defaults delete dev.rufo.moffo AppleLanguages`). Translations live in `Resources/<lang>.lproj/Localizable.strings`.

All game rules live in [`Sources/MoffoCore/Pet.swift`](Sources/MoffoCore/Pet.swift), and the facts Moffo learns live in [`Facts.swift`](Sources/MoffoCore/Facts.swift).

## License

MIT
