# Repository Guidelines

## Package boundaries

Keep the reusable widget in `stafr/`. Use only public `tui` APIs. Handle file access, child processes, compiler checks, language features (through the `auga` library), and application key bindings in `editor/`. Keep `example/` synchronized with the README. Record design decisions and measurements in `docs/DESIGN.md`.

## Development commands

Use Blood 0.0.30 as pinned in `workspace.blood`. Run `just setup` after cloning or when the lockfile changes.

- Run `just check`, `just lint`, and `just test` during development.
- Run `just build` to compile the editor or `just run README.md` to open a file locally.
- Run `just gate` before committing. It also checks the README example and version consistency.

## Coding style

Review `CLAUDE.md` and `.claude/skills/blood/SKILL.md` before writing Blood. Verify signatures with `blood show NAME`. Use four spaces, snake_case functions and PascalCase types. Mark internal helpers `priv` because bare functions and structs are public.

## Testing

Add descriptive Blood cases to the relevant `*_tests.blood` file. Exercise each feature headlessly with `tui.TestApp` and use `std.sys.MemFs` for file tests. Include Romanian letters and emoji. Use `std.Tape` property tests for highlighting and undo, accounting for the history limit. Document minimal reproductions of compiler or toolkit bugs in `docs/UPSTREAM.md`.

## Commits and pull requests

Use short imperative subjects such as `Run the gate on macOS for each push`. Describe the affected widget or editor behavior, link related issues, and report gate results. Include a terminal screenshot for visible changes.
