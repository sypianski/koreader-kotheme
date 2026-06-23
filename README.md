# koreader-kotheme

A [KOReader](https://github.com/koreader/koreader) plugin that smooths the rough edges off the built-in UI: rounded corners on popups, thinner borders on buttons, more breathing room around notifications, and rounded highlight rectangles.

> *Kotheme* — KO(Reader) + theme.

## What it changes

| Element | Default | KoTheme |
|---|---|---|
| `Notification` | hard corners, snug padding | rounded corners (`Size.radius.window`), extra vertical padding |
| `InfoMessage` | hard corners, default border | rounded corners, thinner border |
| `Button` | hard corners, default border | rounded corners (`Size.radius.button`), thinner border |
| Highlight rectangle | sharp corners on selection / dictionary boxes | radius `Size.radius.window` |

Nothing semantic — same dialogs, same behaviour, just less Soviet office UI.

## Install

Drop `kotheme.koplugin/` into KOReader's `plugins/` directory:

| Platform | Path |
|---|---|
| Linux (native) | `~/.config/koreader/plugins/` |
| Linux (Flatpak) | `~/.var/app/rocks.koreader.KOReader/config/koreader/plugins/` |
| Kobo / Kindle / PocketBook | `koreader/plugins/` on the device |
| Android | `koreader/plugins/` in KOReader's storage folder |

Restart KOReader. The plugin is on by default. Toggle it under *More tools → KoTheme*.

## How it works

Pure monkey-patching at plugin init. Each affected widget's `init` (or paint) method is wrapped before any instance is created. Patches respect an `enabled` flag stored in `settings/kotheme.lua`, so flipping it off restores stock KOReader without a restart for newly-opened dialogs.

There is no styling engine, no theme files, no per-element configuration. The plugin is intentionally small — a single 227-line `main.lua` you can read top-to-bottom and audit before you trust it inside a reader that mounts your library directory.

## Companion userpatch

A separate userpatch — [`koreader-frontespico`](https://github.com/sypianski/koreader-frontespico) — replaces the "Opening file …" popup with a centred author + title splash. If KoTheme is installed it reads its `enabled` flag as a kill-switch, but otherwise the two are unrelated and either works alone.

## Compatibility

Tested with KOReader 2026.03 on desktop Linux. The plugin only touches `Notification`, `InfoMessage`, `Button`, and the highlight-paint code path — small enough to track upstream API changes by hand.

## License

[AGPL-3.0](LICENSE). Matches KOReader.
