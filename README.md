<div align="center">
  <h1>KoTheme</h1>
  <p>Rounded corners and thinner borders.</p>
  <p>by <a href="https://sypian.ski/">Jakub Sypiański</a> · License: AGPL-3.0</p>
  <p>Updated 3 November 2026</p>

  [![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL--3.0-blue.svg)](LICENSE)
  ![Platform](https://img.shields.io/badge/platform-KOReader-brightgreen)
</div>

> **Part of the KOReader family.** Related apps:
> [Rosetta](https://github.com/sypianski/rosetta.koplugin), a translation under the book text;
> [Hairline](https://github.com/sypianski/hairline.koplugin), a thin progress bar at the bottom edge;
> [Marjenoti](https://github.com/sypianski/marjenoti.koplugin), notes in the right margin;
> and others.

A [KOReader](https://github.com/koreader/koreader) plugin that smooths the rough edges off the built-in UI: rounded notifications, thinner borders, more breathing room in popups and buttons, and rounded highlight rectangles. Optionally it also gives the page a warm reading colour on LCD / OLED screens.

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

Restart KOReader. The widget style is on by default and the reading colour off; both are under *More tools > KoTheme*.

There are no prebuilt releases; the repository is the distribution.

## What it does

Two independent layers, both under *More tools > KoTheme*.

**Widget style** (on by default):

| Element | Default | KoTheme |
|---|---|---|
| `Notification` | hard corners, snug padding | rounded corners (`Size.radius.window`), thin border, more padding, `smallinfofont` |
| `InfoMessage` | default padding and border | more padding, thin border |
| `Button` | default padding | more padding, subtle rounding (`Size.radius.default`) |
| Highlight rectangle | sharp rectangle | pillow shape: rounded corners, slight outward bow, a little horizontal room |

**Reading colour** (off by default), for LCD / OLED screens:

| Palette | Look |
|---|---|
| *Warm paper* | cream page, espresso ink; menus and popups tinted to match |
| *OLED black* | true black page, warm off-white ink |
| *Dark graphite* | warm graphite page, soft off-white ink |

Highlights take a warm amber accent. The dark palettes recolour the page only; menus and popups follow KOReader's own night mode (switch it on with a dark palette). With night mode already on, KoTheme does not invert the page a second time.

The reading colour filters every page render: fine on LCD / OLED, but on e-ink it only costs refresh time, so leave it off there.

Nothing semantic — same dialogs, same behaviour, just less Soviet office UI.

## Technical notes

### How it works

Pure monkey-patching. Each affected widget's `init` is wrapped once at plugin init; the reader's highlight drawing (`ReaderView.drawHighlightRect`) and page paint (`ReaderView.paintTo`) are wrapped once the reader is up. Every patch reads the current settings (`enabled`, `variant` in `settings/kotheme.lua`) at call time, so both menu switches take effect without a restart. Drawing code runs inside `pcall` and falls back to stock KOReader on any error.

There is no styling engine and no per-element configuration. All colours live in `palettes.lua` as plain RGB triples. The plugin is intentionally small — `main.lua` (~410 lines) plus `palettes.lua` (~80) you can read top-to-bottom and audit before you trust them inside a reader that mounts your library directory.

### Companion userpatch

A separate userpatch — [`koreader-frontespico`](https://github.com/sypianski/koreader-frontespico) — replaces the "Opening file …" popup with a centred cover (or author + title) splash. If KoTheme is installed it reads its `enabled` flag (the widget style switch) as a kill-switch, but otherwise the two are unrelated and either works alone.

### Compatibility

Tested with KOReader 2026.03 on desktop Linux. The plugin only touches `Notification`, `InfoMessage`, `Button`, and two `ReaderView` paint paths (highlights and the page) — small enough to track upstream API changes by hand.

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
