# Natural Scroll Toggle

A tiny macOS menu bar app that turns natural scrolling on and off with a single click — no logout required, no Accessibility permission needed.

It calls the same private `setSwipeScrollDirection` function in `PreferencePanesSupport.framework` that System Settings uses, writes the global `com.apple.swipescrolldirection` default, and posts the `SwipeScrollDirectionDidChangeNotification` so the change applies live.

> Note: macOS exposes natural scrolling as a single global setting, so this affects both the trackpad and a mouse if one is connected.

## Usage

- **Left-click** the menu bar icon → toggles natural scrolling instantly. The icon is filled when natural scrolling is ON, outlined when OFF.
- **Right-click** → menu showing current state, a "Launch at Login" toggle, and Quit.

## Build

Requires the Xcode command-line tools (`swiftc`). No Xcode project needed.

```sh
./build.sh                                    # produces NaturalScrollToggle.app
cp -R NaturalScrollToggle.app /Applications/  # install
open /Applications/NaturalScrollToggle.app    # launch
```

## Files

- `main.swift` — the app: the private-API bridge plus an `NSStatusItem` menu bar UI.
- `Info.plist` — bundle config (`LSUIElement` makes it menu-bar-only, no Dock icon).
- `build.sh` — compiles and ad-hoc-signs the `.app`.

## Uninstall

Quit from the right-click menu, toggle off "Launch at Login" first, then delete `/Applications/NaturalScrollToggle.app`.
