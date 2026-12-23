# stafr

A small terminal code editor for [Blood](https://github.com/anomalyco/blood), written in Blood. Its main purpose is a reusable code editor widget for Blood's `tui` package.

**Status:** Phase 1. It edits and highlights files. Compiler errors, selection and search come next. The widget's API will still change.

You need Blood 0.0.20, Clang 16 or newer, and [just](https://just.systems).

```sh
just run FILE  # build and open a file
just gate      # check, lint, test and build
```

## Keys

| Key | Does |
|---|---|
| Ctrl-S | Save. Asks first if the file changed on disk. |
| Ctrl-Q | Quit. Asks first if there are unsaved changes. |
| Ctrl-Z, Ctrl-Y | Undo, redo |
| Tab | Insert 4 spaces |
| Home, End | Start or end of the line |
| Ctrl-Home, Ctrl-End | Start or end of the file |
| Page Up, Page Down | Move by a screen |
| Ctrl-Left, Ctrl-Right | Move by a word |
| Ctrl-W, Ctrl-U, Ctrl-K | Delete the word before the caret, to the start of the line, or to its end |

## Layout

- `stafr/`: the widget
- `editor/`: the program
- [docs/DESIGN.md](docs/DESIGN.md): decisions and measurements
- [docs/UPSTREAM.md](docs/UPSTREAM.md): problems found in Blood and `tui`
