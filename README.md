<div align="center">
  <h1>KoTheme</h1>
  <p>Rounded corners and thinner borders.</p>
  <p>by <a href="https://sypian.ski/">Jakub Sypiański</a> · License: AGPL-3.0</p>
  <p>Updated 24 July 2026</p>

  [![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL--3.0-blue.svg)](LICENSE)
  ![Platform](https://img.shields.io/badge/platform-KOReader-brightgreen)
</div>

> **Part of the KOReader family.** Related apps:
> [Rosetta](https://github.com/sypianski/rosetta.koplugin), a translation under the book text;
> [Hairline](https://github.com/sypianski/hairline.koplugin), a thin progress bar at the bottom edge;
> [Marjenoti](https://github.com/sypianski/marjenoti.koplugin), notes in the right margin;
> and others.

A [KOReader](https://github.com/koreader/koreader) plugin that smooths the rough edges off the built-in UI: rounded corners on popups, thinner borders on buttons, more breathing room around notifications, and rounded highlight rectangles.

> *Kotheme* — KO(Reader) + theme.

## Install

Clone the repository (it is the plugin directory) into KOReader's `plugins/` folder under the name `kotheme.koplugin`:

```sh
git clone https://github.com/sypianski/kotheme.koplugin \
    ~/.config/koreader/plugins/kotheme.koplugin
```

The path above is for native Linux. On other systems use the plugins folder of your KOReader:

| Platform | Plugins folder |
|---|---|
| Linux (native) | `~/.config/koreader/plugins/` |
| Linux (Flatpak) | `~/.var/app/rocks.koreader.KOReader/config/koreader/plugins/` |
| Kobo / Kindle / PocketBook | `koreader/plugins/` on the device |
| Android | `koreader/plugins/` in KOReader's storage folder |

Instead of cloning you can download the repository as a ZIP from GitHub and unpack it into the plugins folder; the folder must be named `kotheme.koplugin`.

Restart KOReader. The plugin is on by default. Toggle it under *More tools > KoTheme*.

There are no prebuilt releases; the repository is the distribution.

## What it does

| Element | Default | KoTheme |
|---|---|---|
| `Notification` | hard corners, snug padding | rounded corners (`Size.radius.window`), extra vertical padding |
| `InfoMessage` | hard corners, default border | rounded corners, thinner border |
| `Button` | hard corners, default border | rounded corners (`Size.radius.button`), thinner border |
| Highlight rectangle | sharp corners on selection / dictionary boxes | radius `Size.radius.window` |

Nothing semantic — same dialogs, same behaviour, just less Soviet office UI.

## Technical notes

### How it works

Pure monkey-patching at plugin init. Each affected widget's `init` (or paint) method is wrapped before any instance is created. Patches respect an `enabled` flag stored in `settings/kotheme.lua`, so flipping it off restores stock KOReader without a restart for newly-opened dialogs.

There is no styling engine, no theme files, no per-element configuration. The plugin is intentionally small — a single 227-line `main.lua` you can read top-to-bottom and audit before you trust it inside a reader that mounts your library directory.

### Companion userpatch

A separate userpatch — [`koreader-frontespico`](https://github.com/sypianski/koreader-frontespico) — replaces the "Opening file …" popup with a centred author + title splash. If KoTheme is installed it reads its `enabled` flag as a kill-switch, but otherwise the two are unrelated and either works alone.

### Compatibility

Tested with KOReader 2026.03 on desktop Linux. The plugin only touches `Notification`, `InfoMessage`, `Button`, and the highlight-paint code path — small enough to track upstream API changes by hand.

## How this was made

KoTheme was written largely by a large language model, working from my specifications and
under my direction ("vibe coding"). I reviewed and tested the results, but
the code has not had an independent audit. Treat it as you would any young
project and report what you find.

## Feedback

KoTheme is a young project. If something breaks, behaves oddly or is missing, tell me:

<!-- feedback-form: https://sypian.ski/uwagi/?app=kotheme -->
- [Open an issue on GitHub](https://github.com/sypianski/kotheme.koplugin/issues/new). Bug reports, ideas and questions are all fine there; include your KOReader version and your device.
- Or email jakub.sypianski@gmail.com.

## Support

KoTheme is free. If it is useful to you, you can [buy me a coffee on Ko-fi](https://ko-fi.com/sypianski).

## License and credits

KoTheme is licensed under the GNU Affero General Public License v3.0 (AGPL-3.0), see [LICENSE](LICENSE).

KoTheme matches KOReader's license.

---

<p align="center">KoTheme · <a href="https://sypian.ski/">Jakub Sypiański</a> · AGPL-3.0</p>
