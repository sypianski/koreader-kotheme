# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A [KOReader](https://github.com/koreader/koreader) plugin (`kotheme`) with two independent,
purely cosmetic layers. No semantic behaviour changes.

1. **Widget style** (the original KoTheme): rounded notifications, more padding, thinner borders,
   subtle button rounding, pillow-shaped highlight rects. Menu *More tools → KoTheme → Widget
   style*; setting key `enabled` (default on).
2. **Reading colour** (palettes for LCD/OLED screens): a warm filter over the rendered page,
   amber accent highlights and, for light palettes, tinted chrome. Menu *More tools → KoTheme →
   Reading colour*; setting key `variant` (default `nil` = off).

| File | Role |
|---|---|
| `main.lua` (~410 lines) | the plugin: menu, settings, all monkey-patches |
| `palettes.lua` | design tokens: every colour as a plain `{r,g,b}` triple, no KOReader imports |
| `_meta.lua` | manifest |

There is **no build step, no test suite, no dependencies to install, no linter config**.
"Building" = copying this directory.

## Repo layout vs. install layout

The repo root **is** the plugin's contents. To run inside KOReader the directory must be named
`kotheme.koplugin/` and dropped into KOReader's `plugins/` dir (see README for per-platform paths).
There is no packaging script — copy/symlink `main.lua`, `palettes.lua` and `_meta.lua` into a
`kotheme.koplugin/` folder. Restart KOReader to load.

## Architecture — how the patching works

Settings live in `settings/kotheme.lua` (KOReader `LuaSettings`) and are mirrored in two module
locals read **at call time** by every patch: `_enabled` (widget style) and `_variant` (palette
name; an unknown name read from disk falls back to `nil`). So both toggles act without a restart:
the menu callbacks only save the setting and force a repaint (`setDirty("all", ...)`).

Five patches, each installed once and guarded by a flag:

| Patch | Target | Guard | Installed |
|---|---|---|---|
| `_patch_notification` | `Notification.init` | `_applied` | `init` |
| `_patch_infomessage` | `InfoMessage.init` | `_applied` | `init` |
| `_patch_button` | `Button.init` | `_applied` | `init` |
| `_patch_highlight_rect` | `ReaderView.drawHighlightRect` | `_hl_patched` | `init` + `onReaderReady` |
| `_patch_readerview_filter` | `ReaderView.paintTo` | `_rv_patched` | `init` + `onReaderReady` |

The two `ReaderView` patches are retried in `onReaderReady` because the reader module is not
always loadable at plugin init. Two patch styles coexist — match the existing one when editing:

- **Widget `init` wrap** (Notification, InfoMessage, Button): capture `_orig = Widget.init`, set
  fields *before* and/or mutate the frame *after* calling `_orig`. Geometry only when `_enabled`;
  then `tint_frame(frame)`, which recolours background + border only for a **light** palette.
- **Method replace with fallback** (highlight rect): with `_enabled` off it calls `_orig`
  unchanged (stock highlights). Otherwise it draws the pillow shape (`draw_rounded_rows`,
  `HL_RADIUS` / `HL_BOW` / `HL_PAD`) inside `pcall`, using the palette `accent` for uncoloured
  `lighten` highlights; on success `_orig` runs with `drawer = nil` to draw only the note mark, on
  error `_orig` draws the highlight normally.
- **Page filter** (`ReaderView.paintTo`): after the stock paint, if a palette is active, filter
  `self.dimen` in `pcall`. `kind = "multiply"` (light): multiply by `page_bg`. `kind = "invert"`
  (dark): invert the page **unless KOReader night mode is already on** (it has inverted), multiply
  by `page_fg`, then blend `lift` over black (graphite) — again only when kotheme inverted.

Key constraints baked into the code (don't regress these):

- `_patch_button` deliberately uses `Size.radius.default` (2), **not** `Size.radius.button` (7),
  because KOReader's button highlight-feedback code special-cases `radius == Size.radius.button`;
  the smaller radius keeps buttons on the safe invert path. See the comment above the fn.
- Field mutations use `rawget` / `not self.frame.radius` checks so per-instance overrides set by
  callers win over the theme defaults.
- `Blitbuffer` is required lazily inside functions (`col24` / `col32`), after the FFI is up.
- Dark palettes leave menus and popups to KOReader's own night mode on purpose: recolouring every
  grayscale widget's text is not something a plugin can do safely. Only light palettes tint
  chrome (dark ink on cream stays readable).
- The page filter runs on every `ReaderView` paint: cheap on LCD/OLED, wasteful on e-ink. That is
  why every palette is opt-in and the default is off.
- All sizing goes through `Screen:scaleBySize(...)` / `Size.*` — never hardcode pixel values.

## Palettes (`palettes.lua`)

`Palettes.order = { "papier", "oled", "grafit" }` is the menu order; `Palettes.defs[name]` holds
`label`, `kind` (`multiply` | `invert`), `dark`, `page_bg`, `page_fg`, `ui_bg`, `ui_fg`, `border`,
`accent`, `lift` (`{r,g,b,alpha}` or `nil`). `Palettes.get(name)` returns `nil` for `nil` or an
unknown name. Add a palette by adding a `defs` entry **and** its name to `order`; keep colours in
this file only (it is the single source of truth). The `variant` value stored on devices is the
palette name, so do not rename existing ones.

## Menu / settings contract

`addToMainMenu` registers *KoTheme* under `more_tools` with two entries: the widget-style toggle
(`enabled`) and the reading-colour radio list (`variant`, "Off" = `nil`). Both save + flush the
`LuaSettings`; `onFlushSettings` flushes on app-level flush events. The `enabled` flag is also
read by the separate userpatch `koreader-frontespico` as a kill-switch for its splash — keep the
settings file name (`kotheme.lua`) and key (`enabled`) stable. (`variant` does not affect
frontespico.)

## Coordination with the plugin family

kotheme does **not** take part in `pluginaro` and has no overlay or key bindings. Sibling repos:
`keyreader` (with `visel`), `kopad` (gamepad), `marjenoti`, `textolimiti`, `frontespico`; each is
its own GitHub repo with the family rules in its own `CLAUDE.md`. Its only cross-repo contract is
the `enabled` kill-switch above. The `ReaderView.drawHighlightRect` patch draws every highlight
KOReader paints through that method, whichever plugin created it; keep its fallback to `_orig` so
a bug here never hides them. (keyreader separately replaces `drawXPointerSavedHighlight` — check
both when highlight rendering looks wrong.)

Working copies: develop in `~/utensili/koreader/kotheme`;
`~/modi/koreader/koplugins/kotheme.koplugin` is a submodule checkout of the same repo used for
deployment — pull there after pushing, do not commit there.

## Testing changes

No automation exists. Verify manually inside KOReader: restart, trigger a notification / info
popup / button dialog, open a document and highlight text, then switch each reading colour (and
night mode on / off with a dark palette). When touching upstream widget internals, confirm against
the KOReader version noted in the README (tested with 2026.03) — the patches reach into private
structure (e.g. `self.movable[1]` for `InfoMessage`, `ReaderView.paintTo` / `drawHighlightRect`
signatures) that can shift between releases.

## License

AGPL-3.0 (matches KOReader). Keep new files compatible.
