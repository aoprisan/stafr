# stafr

A small terminal code editor for [Blood](https://github.com/anomalyco/blood), written in Blood. Its main purpose is a reusable code editor widget for Blood's `tui` package.

**Status:** Phase 2. It edits and highlights files and shows compiler errors. Selection and search come next. The widget's API will still change.

You need Blood 0.0.20, Clang 16 or newer, and [just](https://just.systems).

```sh
just run FILE  # build and open a file
just gate      # check, lint, test and build
```

## Keys

| Key | Does |
|---|---|
| Ctrl-S | Save, then run `blood check` in the background. Asks first if the file changed on disk. |
| Ctrl-Q | Quit. Asks first if there are unsaved changes. |
| F8 or Ctrl-N | Next error |
| Shift-F8 or Ctrl-P | Previous error |
| Ctrl-Z, Ctrl-Y | Undo, redo |
| Tab | Insert 4 spaces |
| Home, End | Start or end of the line |
| Ctrl-Home, Ctrl-End | Start or end of the file |
| Page Up, Page Down | Move by a screen |
| Ctrl-Left, Ctrl-Right | Move by a word |
| Ctrl-W, Ctrl-U, Ctrl-K | Delete the word before the caret, to the start of the line, or to its end |

## Errors

After a save, lines with errors get a red `!` in the gutter, and the word or string at the error is red and underlined. The message for the current line shows above the status bar. The check covers the whole workspace, so the status bar also counts errors in other files. `blood` must be on your `PATH`.

## Layout

- `stafr/`: the widget
- `editor/`: the program
- [docs/DESIGN.md](docs/DESIGN.md): decisions and measurements
- [docs/UPSTREAM.md](docs/UPSTREAM.md): problems found in Blood and `tui`
