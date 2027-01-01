# stafr

A small terminal code editor for [Blood](https://github.com/anomalyco/blood), written in Blood. Its main purpose is a reusable code editor widget for Blood's `tui` package.

**Status:** version 0.8, made for daily use. It is as stable as Blood allows, which is itself pre-alpha: each version of `stafr` is built and tested with one version of Blood. Until 1.0, a change to the widget's API that breaks programs raises the second number, and the [changelog](CHANGELOG.md) says so.

## Install

[Releases](https://github.com/aoprisan/stafr/releases) have the program for Linux (Intel and ARM, glibc 2.34 or newer) and macOS 15 or newer (Apple chips). Set `platform` to `linux-x86_64`, `linux-arm64` or `macos-arm64`:

```sh
platform=linux-x86_64
curl -fsSL "https://github.com/aoprisan/stafr/releases/download/v0.8.0/stafr-0.8.0-$platform.tar.gz" | tar -xz
mkdir -p ~/.local/bin
cp "stafr-0.8.0-$platform/stafr" ~/.local/bin/
```

Then run `stafr` in a project, or `stafr FILE`. `stafr FILE:12` goes to line 12, and `stafr FILE:12:5` to column 5 in it. It needs nothing else, except an installed `blood` for the errors after saving and for what `std` and packages offer.

If your shell can't find `stafr`, add this line to its startup file (`~/.zshrc` on macOS, `~/.bashrc` on most Linux systems) and open a new terminal:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

## Build it yourself

You need Blood 0.0.30, Clang 16 or newer (on arm64, 18 or Apple Clang 17), and [just](https://just.systems).

```sh
just setup     # download the packages, once
just run FILE  # build and open a file
just gate      # check, lint, test and build
```

## Use the widget

The `stafr` package draws the editor and handles its keys. It can't open files or start programs. You bring the event loop, and the colours if you want any. This is a whole program, also in [example/main.blood](example/main.blood):

```blood
/// A code editor in a terminal, with its own colours for a small language.
namespace example

/// Colours `#` comments. A language with comments over several lines would remember here whether
/// it is inside one.
@derive(Copy)
struct Hash {}

impl stafr.Highlighter for Hash {
    fn line(h: Hash, text: view str, mut out: Vec<stafr.Mark>) -> Hash {
        let start = std.text.find(text, "#") ?? text.len()
        out.push(stafr.Mark { start, end: text.len(), kind: .Comment })
        h
    }
}

@derive(Copy)
enum Msg { Nothing }

pub fn main() -> u8 {
    provide { std.sys.Host, std.os.Libc, std.os.ExitCleanup, terminal.HostSys, terminal.TermWakeCtlSys } {
        let editor = stafr.Editor.new("# Type here. Ctrl-Q quits.\nname = \"ț 🛒\"\n", Hash {})
        let config = tui.RunConfig { mouse: false }
        let rt = tui.Runtime.new<Msg>(80, 24, .Dark, terminal.caps_from_env(), config)
        let wake = terminal.WakeChannel.open()
        let inbox = std.sync.Channel.new<Msg>(1)
        let code = tui.run(
            mut rt, mut editor, config, wake, inbox,
            { mut e, mut v => stafr.editor(mut v, "code", mut e, v.width().to_u64(), v.height().to_u64()) },
            { mut _e, move _msg => tui.Action.None },
            { mut e, event, bytes => on_event(mut e, event, bytes) },
        )
        let _ = std.sync.Channel.into_vec(move inbox)
        terminal.WakeChannel.close(move wake)
        code.to_u8()
    }
}

fn on_event(mut e: stafr.Editor<Hash>, event: terminal.Event, bytes: [u8]) -> tui.Action {
    match event {
        .Key { code, mods, kind, .. } => {
            if code == 'q' && mods == terminal.MOD_CTRL { return .Quit }
            let _ = e.handle_key(tui.KeyEvent { code, mods, kind })
            .Redraw
        },
        .Paste { span } => {
            let from = span.off.to_u64()
            e.paste(bytes[from..from + span.len.to_u64()])
            .Redraw
        },
        _ => .None,
    }
}
```

What you can call on an `Editor`:

| For | Functions |
|---|---|
| Text | `text`, `revision`, `set_text`, `insert`, `replace_ranges`, `paste`, `line_count` |
| Caret | `caret`, `position`, `caret_cell`, `goto`, `goto_line` |
| Mouse | `press_at`, `drag_to`, `byte_at`, `in_gutter`, `scroll`, `scroll_sideways` |
| Selection | `selection`, `selected_text`, `select`, `select_all`, `cut` |
| Several carets | `add_next`, `add_all`, `add_row`, `drop_carets`, `caret_count`, `selections`, `selected_texts` |
| Words | `complete`, `replace_back` |
| Lines | `indent`, `unindent`, `toggle_comment`, `move_lines`, `duplicate_lines`, `select_lines`, `delete_lines`, `open_line`, `new_line` |
| Long lines | `set_wrap`, `set_tab_width` |
| Brackets | `set_pairs` |
| Hiding lines | `toggle_lines`, `hide_blocks`, `hide_lines`, `show_lines`, `show_all_lines`, `is_hidden`, `hidden_count` |
| Search | `search`, `find`, `find_next`, `find_previous`, `match_count`, `match_number`, `find_ranges`, `replace_match`, `replace_all`, `goto_bracket` |
| Errors | `set_problems`, `problems`, `problem_count`, `problem_here`, `is_hint_here`, `next_problem`, `previous_problem` |
| Changed lines | `set_changes`, `changes` |
| Colours | `set_colours` |
| Keys | `handle_key` |
| A second view | `look_like` |

- **Unsaved text:** keeping it safe is up to your program. `revision()` changes with the text, so you can tell cheaply whether there is something new to store. [editor/keep.blood](editor/keep.blood) shows one way.
- **Hiding lines:** the first line of a block stays and says how many are hidden. `toggle_lines` finds the block by its brackets, or else by its indent, so it needs to know nothing of the language. For other blocks, call `hide_lines`. Going to a hidden place shows it.
- **Long lines and pairs:** `set_wrap` shows long lines in several rows, and `set_pairs` types brackets and quotes with their partners. Both are off at first.
- **Clipboard:** the widget doesn't touch it. Your program binds the keys and passes on `selected_texts()` or `cut()`. `paste` gives each caret its own line if there are as many lines as carets.
- **Mouse:** the example leaves it to the terminal. To use it, set `mouse: true` and pass on the presses, drags and scrolling, in cells from the widget's corner. [editor/mouse.blood](editor/mouse.blood) shows how.
- **Changed lines:** the widget draws signs next to the line numbers, but doesn't know what changed. [editor/git.blood](editor/git.blood) compares with Git.
- **More than one editor:** only one can have `tui`'s focus. Draw the others with `focused: false`, the last parameter of `stafr.editor`.
- **Colours for a language:** implement `Highlighter`, as the example does. `line` gets one line and returns the state for the next one. [editor/colours.blood](editor/colours.blood) wraps Blood's own `syntax` package this way. For no colours, pass `stafr.Plain {}`.
- **Theme:** the widget follows the terminal's light or dark ground. To choose, pass a `Palette` to `stafr.editor` after the size.

To add it to your project, for Blood 0.0.30, put this in `package.blood` and run `blood pkg lock`:

```
    deps: [
        Dep { name: "stafr", source: .Git { url: "https://github.com/aoprisan/stafr.git", tag: "v0.8.0", path: "stafr" }, caps: [.Env], allow_ffi: true },
        Dep { name: "tui", source: .Blood, caps: [.Env], allow_ffi: true },
        Dep { name: "terminal", source: .Blood, caps: [.Env], allow_ffi: true },
    ]
    ffi: Ffi {}
```

## Keys

Most are those of VS Code and Zed. Where a terminal passes Cmd on, it does the same as Ctrl. Keys marked * need a terminal with the Kitty keyboard protocol, such as Ghostty, Kitty, WezTerm or iTerm2, sometimes after turning it on.

**Files**

| Key | Does |
|---|---|
| Ctrl-S | Save, then run `blood check` in the background. If the file changed on disk, asks whether to overwrite it or load it. |
| Ctrl-P | Find a file in the project by typing parts of its name |
| Ctrl-Shift-E or Ctrl-E | Go to the project tree, or from there back to the text |
| Ctrl-B | Show or hide the tree |
| Ctrl-O | Open another file, or a folder. Tab finishes the name. |
| Ctrl-N | Start a new file |
| Alt-L | Load the file from disk again. Undo brings your text back. |
| Alt-X or Ctrl-Shift-P*, or Ctrl-P twice | List everything that `stafr` can do, with its keys. Type part of it, then press Enter. |
| Ctrl-,* | Open the [settings](#settings). Alt-X, then `settings`, does too. |
| Ctrl-Q | Quit. Asks first about each file with unsaved changes. |

**Tabs and panes**

| Key | Does |
|---|---|
| Ctrl-W | Close the tab. Asks first if there are unsaved changes. |
| Alt-Shift-T or Ctrl-Shift-T* | Open the tab again that was closed last |
| Ctrl-Page Down, Ctrl-Page Up | Next or previous tab |
| Ctrl-Tab* | The tab used before this one |
| Alt-1 to Alt-9 | Go to a tab by its place |
| Ctrl-\ | Split to the right |
| Alt-- | Split down |
| F6, Shift-F6 | Next or previous pane |
| Ctrl-1 to Ctrl-9* | Go to a pane by its place |

**Editing**

| Key | Does |
|---|---|
| Shift with an arrow, Home, End or Page key | Select |
| Ctrl-A | Select all |
| Ctrl-L | Select the line. Again adds the next one. |
| Ctrl-C, Ctrl-X, Ctrl-V | Copy, cut, paste. Without a selection, copies or cuts the line. |
| Ctrl-Z, Ctrl-Y or Ctrl-Shift-Z* | Undo and redo, a word at a time |
| Tab, Shift-Tab | Indent or unindent the selected lines. Without a selection, Tab inserts four spaces. |
| Ctrl-], Ctrl-[* | Indent or unindent the line, or the selected lines |
| Alt-Up, Alt-Down | Move the line, or the selected lines |
| Shift-Alt-Up, Shift-Alt-Down | Copy the line, or the selected lines, up or down |
| Ctrl-Shift-K* | Delete the line, or the selected lines |
| Ctrl-Enter*, Ctrl-Shift-Enter* | Start a line below or above |
| Ctrl-/ | Comment lines out, or back in (`.blood` files) |
| `(`, `[`, `{`, `"` | Come with their partners, or go around what is selected, which `'` and `` ` `` do too. Typing the closing one passes it, and Backspace deletes an empty pair. |
| Alt-Backspace or Ctrl-Backspace* | Delete the word before the caret |
| Ctrl-U, Ctrl-K | Delete to the start of the line, or to its end |
| Alt-/ | Finish the word from words in the file, nearest first. Press again for the next one. |

**Several carets**

| Key | Does |
|---|---|
| Ctrl-D | Select the word. Again also selects the next place with it. |
| Alt-A or Ctrl-Shift-L* | Select every place with the word, or with the selected text |
| Ctrl-Alt-Up, Ctrl-Alt-Down | Add a caret in the line above or below |
| Esc | Back to one caret |

Typing, deleting, moving, selecting, copying and pasting then work at every caret, and undo brings the carets back too. There can be 10,000.

**Finding and moving**

| Key | Does |
|---|---|
| Ctrl-F | Find, ignoring case. Enter or Down goes to the next match, Shift-Enter or Up to the previous one. |
| Ctrl-Shift-F, or Ctrl-F twice | Find in all files of the project. Up and Down choose a line, and Enter goes there. |
| F3, Shift-F3 | Next or previous match, also after closing the search |
| Ctrl-R or Ctrl-H | Find and replace. Tab moves between the two rows. In the second, Enter replaces the selected match. Ctrl-R again replaces all of them. While finding in all files, it [replaces there](#finding-and-replacing-in-all-files). |
| Ctrl-G | Go to a line, such as `12` or `12:5` |
| Alt-M or Ctrl-Shift-\* | Go to the matching bracket |
| F8 or Alt-N | Next error. If this file has none, goes to the first one in another file. |
| Shift-F8 or Alt-P | Previous error |
| Alt-E or Ctrl-Shift-M* | List all errors of the project, and the tests that failed. Enter goes there. |
| F5, Shift-F5 | Run the tests of the project, or stop them |
| Alt-T | Run the test at the caret |
| Ctrl-F5 | Run the tests again that failed |
| F7, Shift-F7 | [Run the program](#running-the-program), or stop it |
| Alt-J | Go to what the program wrote. Again closes it. |
| Alt-G, Alt-Shift-G | Next or previous change since the last commit. Alt-F5 and Shift-Alt-F5 too. |
| Alt-O | Show what was here in the last commit |
| Alt-U | Put that back |
| Home, End | Start or end of the line |
| Ctrl-Home, Ctrl-End | Start or end of the file |
| Page Up, Page Down | Move by a screen |
| Ctrl-Left, Ctrl-Right | Move by a word |
| F9 or Alt-H | Hide the block at the caret under its first line, or the selected lines. Again shows them. |
| Alt-Z | Wrap long lines, or show each in one row |
| Ctrl-Shift-[*, Ctrl-Shift-]* | Only hide, or only show |
| Shift-F9 or Alt-Shift-H | Hide all blocks, or show everything again |

**Blood code** (`.blood` files)

| Key | Does |
|---|---|
| Ctrl-Space | List what can be written here. Elsewhere, and where nothing is known, the same as Alt-/. |
| F1 | Say what the name at the caret means |
| F12 or Alt-. | Go to where the name is declared |
| Alt-, or Ctrl--* | Go back to where you were before that |
| Shift-F12 or Alt-? | List where the name is used |
| F2 or Alt-R | Rename what is at the caret, in all files |
| Alt-I or Ctrl-.* | Fix what the linter found in this file |
| Ctrl-T, F4 or Alt-S | List what the project declares, this file first. Ctrl-Shift-O* too. |

Many terminals send Ctrl-H for Backspace, so Ctrl-R is the safer one.

Copying uses the terminal's clipboard (OSC 52), which also works over SSH. Not every terminal allows it, and tmux needs `set -g allow-passthrough on`. Ctrl-V pastes what you last copied in `stafr`. For text from other programs, use your terminal's own paste key.

## Tabs and panes

Each file opens in a tab. The tabs show once there are two, with `●` for unsaved changes. Files with the same name show their folder too.

A new pane starts with the file you are in. The same file can be open in several panes: changes show in all of them, but each has its own place and its own undo. Closing the last tab of a pane closes the pane. If the terminal is too small for all panes, only the one in use shows.

## Mouse

| Mouse | Does |
|---|---|
| Click | Move the caret, also in another pane |
| Drag | Select. Past the edge it scrolls, and so does the wheel while you hold the button. |
| Double click, triple click | Select the word or the line. Dragging then adds whole ones. |
| Click or drag on the line numbers | Select lines |
| Shift-click | Select up to there |
| Ctrl-click or Alt-click | Go to where the name is declared |
| Wheel | Scroll what is under the pointer. With Shift, sideways. |
| Click a tab, its `×`, or with the middle button | Show it, or close it |
| Click in the tree or a list | Open that file or folder, or go there |
| Drag the line between panes, a lower pane's row of tabs, or the tree's edge | Change the size |

While `stafr` runs, the terminal's own selection needs a key held while you drag: Shift in most terminals, Option in iTerm2 and Terminal on a Mac.

## Finding and replacing in all files

Ctrl-F twice, then type. The list shows each line with the text, and Ctrl-R opens a second row for what to put in its place. The list then shows how the lines will look. Enter in that row asks once, then replaces everything.

Files that are open change on the screen, where undo works. Those without other changes are saved. The rest change on disk, and only Git or a backup brings them back.

## Help with Blood code

In `.blood` files, a dot opens a list of what can follow, with its types. Type to narrow it down, move with Up and Down, take a word with Enter or Tab, and close it with Esc. Inside a call, its signature shows next to the caret, with the current parameter underlined.

The answers come from [auga](https://github.com/aoprisan/auga), which is built in. It reads the project around the file, the declarations of `std` and of the packages you use, and the text on the screen, saved or not. It says nothing where it isn't sure.

- **Renaming** works on locals, and on the functions, types, constants, fields and variants that the project declares. It asks before it changes other files. Like replacing in all files, it saves those without other changes, and undo works only in those that are open. Comments and text in quotes stay as they are. If it can't be sure of every place, or if something else may use the name, such as JSON for a type that derives `std.Json`, it refuses and says why.
- **Lists** of uses and declarations work like the file list: type part of a line, then press Enter to go there.
- **Other files** count as they are on disk. They are read again after a save and when you open a file. For a rename, their unsaved text counts.

## Projects

`stafr FOLDER` shows the tree of a folder, and `stafr` alone that of the current one.

| Key in the tree | Does |
|---|---|
| Up, Down, Page Up, Page Down, Home, End | Move |
| Right, Left | Open or close the folder. In an open one, Right goes to what is in it. Elsewhere, Left goes to the folder around. |
| Enter | Open the file, or open or close the folder |
| Ctrl-N | New file in this folder. With `/` at the end, a new folder. |
| F2 | Rename. With another folder in the name, move. |
| Delete or Backspace | Delete the file, or the folder with all that is in it. Asks first. There is no undo. |
| Letters | Find a file by parts of its name, such as `edapp` for `editor/app.blood`. Enter opens the first match. |
| Esc | Back to the text |

The tree stays next to the text, with the open file in bold, until Ctrl-B hides it. In a terminal narrower than 64 columns it covers the text while you use it. It reads the folder again each time you go to it.

If you started with a file instead, the tree, Ctrl-P and Ctrl-Shift-F use the Blood workspace or package around it, or else its Git repository, or else its folder. Ctrl-O with a folder changes the project.

Both leave out hidden files and those that Git ignores, and stop at 20,000 files.

**Reopening:** started with a folder or alone, `stafr` opens the tabs and panes that you had there last, each at its line. `stafr FILE` opens only that file.

**Git:** in a Git repository, a sign next to the line number shows what differs from the last commit: green for new lines, yellow for changed ones, red where lines are gone. The tree colours files the same way, and red means a merge conflict. Alt-G goes from one change to the next, Alt-O shows what was there, and Alt-U puts it back. This needs `git` on your `PATH`.

## Unsaved text

While files have unsaved changes, `stafr` keeps a copy of each text, at most a second old. If the program or the terminal is killed, or the connection is lost, opening such a file again offers to bring it back. Saving or discarding the changes deletes its copy.

The copies are in `~/.local/state/stafr`, or `$XDG_STATE_HOME/stafr`, and only you can read them. A power cut can still lose the last ones.

## Files that change on disk

If another program changes an open file, such as `git switch` or a formatter, the new text shows within a second or so. Undo brings the old one back. A file with unsaved changes stays as it is, the status bar says so, and saving asks what to do.

## Settings

Ctrl-, opens `~/.config/stafr/settings.toml`, or `$XDG_CONFIG_HOME/stafr/settings.toml`. A new file lists what there is to set. Settings count as soon as the file is saved. If something is wrong with it, the status bar says what, and nothing changes.

```toml
tab_width = 4   # Cells of a tab, and the spaces that the Tab key puts in
wrap = true     # Long lines in several rows
pairs = false   # No closing brackets and quotes by themselves

[keys]
"alt-q" = "quit"
"f7" = "none"   # Turns the key off

[dark]          # Colours on a dark ground; [light] is for a light one
comment = "#7F848E"
```

The colours are `keyword`, `type`, `string`, `number`, `comment`, `attribute`, `function`, `problem`, `hint`, `gutter`, `current_gutter`, `current_line`, `selection`, `found` and `bracket`.

Keys are written like `ctrl-shift-k`, `alt-/`, `f7` or `ctrl-pagedown`. These are the commands that they can have:

| Command | Does |
|---|---|
| `save` | Save |
| `find-file` | Find a file by its name |
| `open` | Open a file or folder |
| `new-file` | New file |
| `reload` | Load the file from disk again |
| `settings` | Settings |
| `quit` | Quit |
| `tree` | Go to the project tree, or back |
| `show-tree` | Show or hide the project tree |
| `close-tab` | Close the tab |
| `reopen-tab` | Open the tab again that was closed last |
| `next-tab` | Next tab |
| `previous-tab` | Previous tab |
| `last-tab` | The tab used before this one |
| `split-right` | Split to the right |
| `split-down` | Split down |
| `next-pane` | Next pane |
| `previous-pane` | Previous pane |
| `run` | Run the program |
| `stop` | Stop the program |
| `output` | Go to what the program wrote, or close that |
| `test` | Run all tests |
| `test-here` | Run the test at the caret |
| `test-failed` | Run the failed tests again |
| `stop-tests` | Stop the tests |
| `next-error` | Next error |
| `previous-error` | Previous error |
| `errors` | List all errors and failed tests |
| `fix` | Fix what the linter found in this file |
| `next-change` | Next change since the last commit |
| `previous-change` | Previous change since the last commit |
| `old-text` | Show what was here in the last commit |
| `put-back` | Put back what was here in the last commit |
| `find` | Find |
| `find-everywhere` | Find in all files |
| `find-next` | Next match |
| `find-previous` | Previous match |
| `replace` | Find and replace |
| `go-to-line` | Go to a line |
| `bracket` | Go to the matching bracket |
| `complete` | List what can be written here |
| `finish-word` | Finish the word from words in the file |
| `meaning` | Say what the name at the caret means |
| `declaration` | Go to where the name is declared |
| `back` | Go back to where you were before that |
| `uses` | List where the name is used |
| `rename` | Rename what is at the caret |
| `symbols` | List what the project declares |
| `undo` | Undo |
| `redo` | Redo |
| `copy` | Copy |
| `cut` | Cut |
| `paste` | Paste |
| `select-all` | Select all |
| `select-line` | Select the line |
| `indent` | Indent the lines |
| `unindent` | Unindent the lines |
| `line-up` | Move the line up |
| `line-down` | Move the line down |
| `copy-line-up` | Copy the line up |
| `copy-line-down` | Copy the line down |
| `delete-line` | Delete the line |
| `line-below` | Start a line below |
| `line-above` | Start a line above |
| `comment` | Comment the lines out, or back in |
| `next-word` | Add a caret at the next place with this text |
| `every-word` | Add a caret at every place with this text |
| `caret-above` | Add a caret above |
| `caret-below` | Add a caret below |
| `hide` | Hide the block, or show it again |
| `hide-all` | Hide all blocks, or show them again |
| `wrap` | Wrap long lines, or show each in one row |
| `delete-word` | Delete the word before the caret |
| `commands` | List everything that stafr can do |

## Limits

Files up to 100 MB in UTF-8 open. Pipes and devices don't.

## Errors

After a save, lines with errors get a red `!` in the gutter, and the word or string at the error is red and underlined. The message for the current line shows above the status bar. The check covers the whole workspace, so the status bar also counts errors in other files. `blood` must be on your `PATH`. Alt-E lists them all.

If there are none, `blood lint` looks for what could be better. Its hints have a `!` in another colour. Alt-I lets it fix those that it can in this file, which Ctrl-Z undoes.

F5 runs `blood test` for the project in the background. The status bar says how it went, and Alt-E lists the tests that failed with the line and the reason. It tests the files as they are on disk, so save first. Alt-T runs only the test at the caret, and Ctrl-F5 those that failed.

## Running the program

F7 runs `blood run` for the package of the file, and shows what it writes under the text. Up and Down choose a line there, and Enter goes to the place that it names, such as `src/main.blood:12:5`. Esc goes back to the text, and Alt-J closes the pane. Shift-F7 or quitting stops the program.

It has no keyboard input and isn't in a terminal, so programs that ask or draw need one of their own. The files run as they are on disk, so save first.

## Layout

- `stafr/`: the widget
- `editor/`: the program
- `example/`: the example above
- [docs/DESIGN.md](docs/DESIGN.md): decisions and measurements
- [docs/UPSTREAM.md](docs/UPSTREAM.md): problems found in Blood and `tui`

## License

[MIT](LICENSE). The program contains parts of Blood, whose notices are in [licenses/blood](licenses/blood).
