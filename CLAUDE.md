# stafr

A small terminal code editor for Blood, written in Blood. The real product is the reusable editor widget. The editor is its first user.

## Before writing Blood

- Blood is pre-alpha. Don't write it from memory: read `.claude/skills/blood/SKILL.md`, then use `blood guide <topic>` and `blood show NAME`.
- The toolchain is pinned to 0.0.20 in `workspace.blood`. To read the `tui` source, clone github.com/anomalyco/blood at tag v0.0.20 outside this repo.

## Layout

- `stafr/`: the widget library. No file system access or process spawning.
- `editor/`: the binary, with files, compiler checks, key bindings and Blood's colours.
- `example/`: the README's example. `just gate` checks that both are the same.
- `licenses/blood/`: Blood's notices, which each release must include. Copy them again when the toolchain changes.
- `tools/release-cc`: the compiler wrapper for release builds.
- `docs/DESIGN.md`: measurements and decisions. `docs/UPSTREAM.md`: problems in Blood or tui.

## Rules

- `just gate` must pass before a commit. Stop for review after each phase.
- A bare `fn` or `struct` is public today. Mark helpers `priv`. A `priv` free function works across the files of a package, a `priv` method only within its file.
- To release: change the version everywhere `just version` looks, merge, then push a tag `vX.Y.Z`. CI makes a draft release, which the owner publishes.
- Test every feature headlessly with `tui.TestApp`. Use `std.sys.MemFs` for file tests.
- Use `std.Tape` property tests for undo and highlight ranges. Allow for the undo history limit.
- Include Romanian letters and emoji in test data.
- Reduce Blood or tui bugs to a minimal example in `docs/UPSTREAM.md`. Don't hide them with a workaround.
- Use only the public API of `tui`. Blood 0.0.20 lets other packages read `priv` fields, so the compiler won't catch this.
- Out of scope: LSP, tabs, split panes, plugins, mouse selection, Windows.
