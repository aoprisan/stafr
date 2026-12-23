# stafr

A small terminal code editor for [Blood](https://github.com/anomalyco/blood), written in Blood. Its main purpose is a reusable code editor widget for Blood's `tui` package.

**Status:** Phase 0. There is no editor yet, only a spike that compares ways to draw one. See [docs/DESIGN.md](docs/DESIGN.md).

You need Blood 0.0.20, Clang 16 or newer, and [just](https://just.systems).

```sh
just run    # open the spike, Ctrl-Q quits
just bench  # print draw times
just gate   # check, lint, test and build
```
