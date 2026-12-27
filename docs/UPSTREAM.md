# Problems found in Blood and tui

All of these were found in 0.0.20. Item 2 is fixed in 0.0.23. Items 2, 7 and 8 are reported upstream, the others not yet. Tests in `stafr/upstream_tests.blood` pin the behaviour of 1, 3, 5 and 7, so a fixed version shows up as a failing test.

## 1. `TextInputState` has no way to place the caret

There is `caret()` but no setter. Writing `caret_pos` is refused (`sealed_field_write`), and an empty replace does nothing:

```blood
let input = tui.TextInputState.multiline().with_text("one\ntwo")
assert !input.replace_range(0, 0, "")
assert input.caret() == 7
```

Go to line, find, next error and mouse clicks all need this. **Suggested fix:** `TextInputState.set_caret(mut s, at: u64)`, snapped to a grapheme.

## 2. Moving up or down forgets the column (fixed in 0.0.23)

Reported as [anomalyco/blood#3827](https://github.com/anomalyco/blood/issues/3827).

```blood
let input = tui.TextInputState.multiline().with_text("abcd\n\nabcd")
let _ = input.handle_key(tui.KeyEvent { code: terminal.KEY_UP })   // from column 4 to the empty line
let _ = input.handle_key(tui.KeyEvent { code: terminal.KEY_DOWN })
assert input.caret() == 6 // the start of the last line, not its end (10)
```

The arrow keys now remember the column. stafr's own Page Up and Page Down still measure it from the current caret.

## 3. Tabs take no space in an input

`"a\tb"` is drawn as `ab`, also by `View.text`, so tab-indented text looks unindented and the tab can't be seen.

## 4. The scroll offset has no getter

`scroll_x` and `scroll_y` are private, so a line number gutter declared before the input can't ask where the input is scrolled to. **Suggested fix:** `TextInputState.scroll() -> (u32, u32)`.

## 5. Every typed character is its own undo step

With the default limit of 64 edits, undo reaches back only 64 characters. The limit can be raised with `set_history_limit`, but typing isn't grouped.

**In `stafr`:** the editor counts the steps of each word and undoes them together. **Suggested fix:** group typing in `tui`, so every input gets it.

## 6. `tui.run` never paints canvases

`View.canvas` needs an `after_paint` callback, which only `render_with_canvas` and `paint_with_canvas` take. An app that draws on a canvas has to write its own event loop.

## 7. Pasting drops carriage returns, which joins the lines

Reported as [anomalyco/blood#3826](https://github.com/anomalyco/blood/issues/3826).

```blood
let input = tui.TextInputState.multiline()
let _ = input.paste("one\rtwo")
assert input.text() == "onetwo"
```

xterm and tmux send the line breaks of a bracketed paste as `\r`, so a pasted block arrives as one line. `paste` also turns each tab into one space, which breaks indentation. stafr converts both before calling `paste`. **Suggested fix:** turn `\r\n` and `\r` into `\n` in a multi-line input.

## 8. A `str` result keeps borrowing a slice argument

Already reported as [anomalyco/blood#3109](https://github.com/anomalyco/blood/issues/3109), a return of [anomalyco/blood#363](https://github.com/anomalyco/blood/issues/363).

`blood check` rejects this with `view_escapes`, although the result is owned:

```blood
fn name(text: str) -> str from {} { text.clone() }

pub fn size(text: str) -> u64 { name(text[0..1]).len() }
```

It happens with any function that returns a `str`, such as `std.text.replace`, and with trait functions. `from {}` changes nothing. The call is accepted with `name(text)`, with `name(text[0..1].clone())`, and if the parameter is `text: view str`.

**In `stafr`:** `Highlighter.line` takes a `view str`, which is what it gets anyway.

## 9. `RunConfig.tick_ms` does nothing

Found in 0.0.23, and still so in 0.0.25. `tui.RunConfig` has a public field `tick_ms`, but `pkg/tui/runtime.blood` never reads it, and no event comes from it. A program that wants to do something a second after the last key gets no turn:

```blood
let config = tui.RunConfig { tick_ms: 1000 }
// `on_event` is only called for keys, pastes and the like.
```

**In `stafr`:** a thread of its own waits and writes the copy of unsaved text, which also keeps the disk away from the drawing. **Suggested fix:** an event for the tick, or no such field.
