# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A single-file [KOReader](https://github.com/koreader/koreader) plugin (`kotheme`) that
cosmetically patches four built-in widgets — `Notification`, `InfoMessage`, `Button`, and the
reader's highlight-rect paint path — for a cleaner look (rounded corners, more padding, thinner
borders). No semantic behaviour changes.

The entire plugin is `main.lua` (~227 lines) plus `_meta.lua`. There is **no build step, no test
suite, no dependencies to install, no linter config**. "Building" = copying this directory.

## Repo layout vs. install layout

The repo root **is** the plugin's contents. To run inside KOReader the directory must be named
`kotheme.koplugin/` and dropped into KOReader's `plugins/` dir (see README for per-platform paths).
There is no packaging script — copy/symlink `main.lua` + `_meta.lua` into a `kotheme.koplugin/`
folder. Restart KOReader to load; patches take effect on the *next* widget creation.

## Architecture — how the patching works

Everything hangs off monkey-patching done once at plugin `init` (`_applied` guard), gated on a
runtime `_enabled` flag persisted in `settings/kotheme.lua` (KOReader `LuaSettings`).

Two distinct patch styles coexist — match the existing one when editing:

- **Widget `init` wrap** (`_patch_notification`, `_patch_infomessage`, `_patch_button`): capture
  `_orig = Widget.init`, replace with a closure that sets fields *before* and/or mutates
  `self.frame` *after* calling `_orig`. Applied once globally, so they read the live `_enabled`
  flag on every call — toggling the menu affects newly-created dialogs without a restart.
- **Method replace with fallback** (`_patch_highlight_rect` on `ReaderView.drawHighlightRect`):
  wraps the custom rounded-rect drawing in `pcall`; on any error it calls `_orig` with the
  original `drawer` so highlights still render. This patch is applied lazily (`onReaderReady`
  and `init`) and guarded by `_hl_patched` because the reader module isn't always loaded at
  plugin init.

Key constraints baked into the code (don't regress these):

- `_patch_button` deliberately uses `Size.radius.default` (2), **not** `Size.radius.button` (7),
  because KOReader's button highlight-feedback code special-cases `radius == Size.radius.button`;
  using the smaller radius keeps buttons on the safe invert path. See the comment above the fn.
- Field mutations use `rawget`/`not self.frame.radius` checks so per-instance overrides set by
  callers win over the theme defaults.
- All sizing goes through `Screen:scaleBySize(...)` / `Size.*` — never hardcode pixel values.

## Menu / settings contract

`addToMainMenu` registers one toggle under `more_tools` (`sorting_hint = "more_tools"`). The
toggle flips `_enabled`, saves + flushes the `LuaSettings`. `onFlushSettings` flushes on app-level
flush events. The `enabled` flag is also read by the separate companion userpatch
`koreader-frontespico` as a kill-switch — keep the settings file name (`kotheme.lua`) and key
(`enabled`) stable.

## Testing changes

No automation exists. Verify manually inside KOReader: reload the plugin (restart), trigger a
notification / info popup / button dialog, and for highlight changes open a document and
select/highlight text. When touching upstream widget internals, confirm against the KOReader
version noted in the README (tested with 2026.03) — the patches reach into private structure
(e.g. `self.movable[1]` for `InfoMessage`) that can shift between releases.

## License

AGPL-3.0 (matches KOReader). Keep new files compatible.
