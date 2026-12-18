<p align="center"><img src="docs/AppIcon.png" width="160" alt="KeyLink icon"></p>

# KeyLink

> 🧟 Frankenstein-style: **brand-new hands**, old body.

A menu bar app that makes external keyboards behave on your Mac:

- **Apple keyboards newer than macOS**: brightness, volume, playback and Mission Control work again.
- **Other brands (Windows or Linux keyboards)**: a preset is guessed from the manufacturer, then the top row, ⌃ ⌥ ⌘ and a few other keys can be changed.

By Lucas Aymard · version 0.1.0 · prototype, no warranty · interface in English and French · not affiliated with Apple.

🇬🇧 **English** · 🇫🇷 [Français](README.fr.md)

## Install

1. Download **KeyLink-x.y.z.dmg** from the [latest release](https://github.com/lucasaym/keylink/releases/latest) and open it.
2. Drag **KeyLink** to Applications and open it.
3. Click **Turn On** in the panel to open it at login: macOS forgets the fix when it restarts.

**First launch.** The app isn't notarized by Apple yet, so macOS blocks it once:
- macOS 15 Sequoia or later: open the app, click *Done*, then go to *System Settings › Privacy & Security* and click **Open Anyway**.
- macOS 14 or earlier: Control-click the app, choose *Open*, then *Open* again.

Requires macOS 12.3 or later, Intel or Apple silicon.

**Permissions.** None for the top row. The optional Fn key needs *Input Monitoring*; KeyLink asks macOS for the Fn key only, never for what you type.

## Why the top row stops working

Recent Magic Keyboards send plain F1 to F12, and macOS turns them into brightness or volume. It only does so when the keyboard's driver provides a table called `FnFunctionUsageMap`. A macOS older than the keyboard has no such table, so F11 stays F11.

KeyLink looks for that table on each Apple keyboard. When it's missing, it applies the right key mapping (`UserKeyMapping`, the mechanism behind Apple's `hidutil`). No system extension, no administrator password, and quitting KeyLink puts everything back.

## Other brands

A keyboard doesn't announce its icons or the order of its keys, so KeyLink guesses and lets you change the result, keyboard by keyboard.

| Preset | Used by default for |
|---|---|
| Apple | Apple keyboards, and brands KeyLink has no layout for |
| Logitech | Logitech |
| ThinkPad | Lenovo |
| PC multimedia | some unbranded keyboards |

- **⌃ ⌥ ⌘** follow the Mac order by default (⌘ next to the space bar), unless you already set them in macOS. Windows habits (Ctrl + C copies) and unchanged are also available.
- **The < and @ keys** of European keyboards can be swapped.
- **Fn** on these keyboards is usually handled inside the keyboard, so KeyLink can't see it: switch between media keys and F1 to F12 in the panel or by right-clicking the menu bar icon.

## Intel or Apple silicon

What decides the fix is macOS, not the chip. The chip decides the advice:

| Mac | What KeyLink does |
|---|---|
| Intel that can't install the macOS the keyboard needs | Lasting fix; Touch ID can't work |
| Intel that can | Fixes, and suggests the update |
| Apple silicon on an older macOS | Fixes, and suggests the update, which also brings Touch ID |
| macOS already knows the keyboard | Nothing |

## Tested so far

iMac 5K 2015 (Intel, macOS 12.7.6) with a USB-C Magic Keyboard with numeric keypad. The key codes for brightness and volume were confirmed on it. Presets for other brands come from manufacturers' guides and haven't been tried on real keyboards yet: [tell me](https://github.com/lucasaym/keylink/issues) what doesn't match yours.

## Development

Building needs only the Command Line Tools (`xcode-select --install`), no Xcode project:

```bash
bash build.sh --install                    # this Mac
bash build.sh --deploy you@your-imac.local # another Mac, over SSH
```

| Folder | Contents |
|---|---|
| `Core/` | detection, presets, key tables, languages (no interface) |
| `HID/` | access to keyboards through IOKit's public API |
| `App/` | menu bar app, panel and engine |
| `Tests/` | logic tests, run by `tools/test_logic.sh` (Xcode 16 or later) |

`KeyLink.app/Contents/MacOS/KeyLink --diagnose` describes the connected keyboards without changing anything.

**Releases** are built by GitHub: a release tagged `vX.Y.Z`, matching `VERSION` in `build.sh`, gets its `.dmg` from [`release.yml`](.github/workflows/release.yml).

## License

MIT, see [LICENSE](LICENSE). © 2026 Lucas Aymard.
