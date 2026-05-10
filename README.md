# HideThemApps

A personal project to clean up the menu bar — mainly built because MacBooks with a notch eat into the menu bar space and hide icons behind it, which drives me crazy.

HideThemApps lets you push icons off into a "hidden zone" on the left side of the menu bar separator so they're out of the way until you need them. One click to collapse, one click to bring them back.

## How it works

- Sits in your menu bar as an eye icon — click it to open the panel
- Lists all your running menu bar apps split into two zones: hidden (left of the separator) and visible (right)
- Toggle the hidden zone on/off with the switch — icons collapse off-screen when on
- To move an app into the hidden zone, `Cmd+drag` its icon to the left of the `▌` separator in the menu bar

No private APIs, no Screen Recording permission needed. Just Accessibility access so it can discover what's running.

## Requirements

- macOS 15 or later
- Accessibility permission (the app will prompt you)

## Build

```bash
make bundle   # builds and signs HideThemApps.app
make run      # builds and launches it
```

Requires Swift and Xcode command line tools.
