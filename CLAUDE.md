# stafr

A small terminal code editor for Blood, written in Blood. The real product is the reusable editor widget. The editor is its first user.

## Before writing Blood

- Blood is pre-alpha. Don't write it from memory: read `.claude/skills/blood/SKILL.md`, then use `blood guide <topic>` and `blood show NAME`.
- The toolchain is pinned to 0.0.23 in `workspace.blood`. To read the `tui` source, clone github.com/anomalyco/blood at tag v0.0.23 outside this repo.

## Layout

- `stafr/`: the widget library. No file system access or process spawning.
- `editor/`: the binary, with files, compiler checks, key bindings and Blood's colours. Its language features are in `assist.blood` (questions and answers, on a thread of its own) and `aid.blood` (keys and what is on the screen). `search.blood` finds text in all files, also on its own thread. `panes.blood` has the tabs and panes, and `mouse.blood` the mouse. `tree.blood` is the project tree, and `keys.blood` evens out what terminals send. `actions.blood` makes, moves and deletes files, `session.blood` opens the last tabs again, `git.blood` finds what changed, `testing.blood` runs the tests and `errors.blood` lists errors. `running.blood` runs the program, `lint.blood` has the linter's hints, `watch.blood` notices files that change on disk, `settings.blood` reads the settings, and `commands.blood` lists what there is to do. A new command goes in that list and in the README's table under Settings.
- `example/`: the README's example. `just gate` checks that both are the same.
- `licenses/blood/`: Blood's notices, which each release must include. Copy them again when the toolchain changes.
- `tools/release-cc`: the compiler wrapper for release builds. `tools/draft-release`: puts packages into a draft release.
- `docs/DESIGN.md`: measurements and decisions. `docs/UPSTREAM.md`: problems in Blood or tui.

## Rules

- `just gate` must pass before a commit. Stop for review after each phase.
- A bare `fn` or `struct` is public today. Mark helpers `priv`. A `priv` free function works across the files of a package, a `priv` method only within its file.
- To release: change the version everywhere `just version` looks, merge, then push a tag `vX.Y.Z`. CI makes a draft release with the Linux packages. Then run `just add-macos` on a Mac at the tag, and the owner publishes it. Nothing runs on GitHub's Macs: they keep us waiting.
- Test every feature headlessly with `tui.TestApp`. Use `std.sys.MemFs` for file tests.
- Use `std.Tape` property tests for undo and highlight ranges. Allow for the undo history limit.
- Include Romanian letters and emoji in test data.
- Reduce Blood or tui bugs to a minimal example in `docs/UPSTREAM.md`. Don't hide them with a workaround.
- Use only the public API of `tui`.
- What `stafr` knows about Blood code comes from [auga](https://github.com/aoprisan/auga), called as a library: completion, call help, meanings, declarations, uses, renaming and symbols. `editor/package.blood` pins a commit of it. Fix wrong answers there, not here. After changing the pin, run `blood pkg lock`.
- `App` holds the file in use, and `App.panes` the others. Only `panes.blood` moves files between them.
- Never call `auga` on the drawing thread, and drop an answer if the text or the caret has moved since the question. Offer nothing rather than a guess.
- The widget stays free of any language: it gets no dependency on `auga`.
- Keys follow VS Code and Zed where a terminal can send them. Each needs a way that works without the Kitty protocol, unless another key does the same.
- Out of scope: speaking LSP, as a client or a server (the features are in scope, the protocol isn't), languages other than Blood, plugins, Windows.
