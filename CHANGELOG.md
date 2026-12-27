# Changelog

## 0.6.0

Tabs, panes, the mouse, several carets, Git and tests. Still for Blood 0.0.23.

**The editor**
- Opens each file in a tab, so opening another one no longer asks about unsaved changes. Ctrl-W closes a tab, and Ctrl-Page Down and Up go through them.
- Splits the window: Ctrl-\ to the right, Alt-- down, and F6 goes to the next pane.
- Uses the mouse: click, drag, double click and the wheel, and also tabs, the tree, lists and the edges between panes. The terminal's own selection now needs Shift, or Option on a Mac.
- Finds text in all files of the project, with Ctrl-Shift-F, or Ctrl-F twice.
- Replaces in all files too, after showing how each line will look.
- Has several carets. Ctrl-D selects the next place with the same text, Alt-A all of them, and Ctrl-Alt-Up and Down add a caret in the next line.
- Opens the tabs and panes again that you had in a folder.
- Marks what differs from the last Git commit, next to the line numbers and in the tree.
- Runs the project's tests with F5, and lists all errors and failed tests with Alt-E.
- Makes, renames, moves and deletes files in the tree, with Ctrl-N, F2 and Delete.
- These keys have changed:

| Now | Before | Does |
|---|---|---|
| Alt-Backspace | Ctrl-W, or Alt-Backspace as before | Delete the word before the caret |
| Shift-Alt-Down | Ctrl-D, or Shift-Alt-Down as before | Copy the line down |
| Alt-M | Ctrl-\ | Go to the matching bracket |

**The widget**
- New: `press_at`, `drag_to`, `byte_at`, `in_gutter`, `scroll` and `scroll_sideways`, for the mouse.
- New: `stafr.editor` has a last parameter `focused`, for drawing an editor without the focus, and `look_like` gives one editor the view of another.
- New: `find_ranges` gives the matches in any text, as `search` finds them.
- New: several carets, with `add_next`, `add_all`, `add_row`, `drop_carets`, `caret_count`, `selections` and `selected_texts`. `handle_key` takes Ctrl-D, Ctrl-Shift-L, Alt-A, Ctrl-Alt-Up and Down for them, and Esc while there are several.
- New: `set_changes` draws signs for changed lines, and `changes` tells where they are now.
- New: `problems` gives the errors at their current places, `replace_back` finishes a word at every caret, and `set_colours` changes the highlighter's state.

## 0.5.0

A project tree, and the keys of VS Code and Zed. Still for Blood 0.0.23.

**The editor**
- Shows the project as a tree next to the text. `stafr` with a folder, or alone, starts there. Ctrl-Shift-E or Ctrl-E goes to it and back, and Ctrl-B hides it.
- Uses the keys of VS Code and Zed. These have changed:

| Now | Before | Does |
|---|---|---|
| Ctrl-P | Ctrl-T | Find a file |
| Alt-P, or Shift-F8 as before | Ctrl-P | Previous error |
| Alt-N, or F8 as before | Ctrl-N | Next error |
| Ctrl-\ | Ctrl-] | Go to the matching bracket |
| Alt-L | Ctrl-L | Load the file from disk again |

- New meanings: Ctrl-T lists declarations, Ctrl-N starts a new file, Ctrl-L selects the line and Ctrl-] indents.
- New keys: F3, Shift-Alt-Up and Down, Ctrl-H, Ctrl-Shift-K, Ctrl-Enter and more. The README has them all.
- Ctrl-C and Ctrl-X without a selection take the whole line.

**The widget**
- New: `select_lines`, `delete_lines`, `open_line` and `new_line`.

## 0.4.0

Help with Blood code, and hiding lines. Still for Blood 0.0.23.

**The editor**
- Offers what can follow after a dot, with types, and shows the call around the caret. Ctrl-Space asks for the list anywhere in Blood code, and finishes words from the file where nothing is known.
- F1 says what a name means, F12 goes to its declaration and Alt-, comes back. Shift-F12 lists where a name is used, F4 lists the project's declarations, and F2 renames a local.
- F9 hides the block at the caret, or the selected lines, and Shift-F9 all blocks. Again shows them.

**The widget**
- New: `Editor.replace_ranges` makes several replacements as one undo step, and `Editor.caret_cell` tells where the caret is on the screen.
- New: hides lines. `toggle_lines` hides the block at the caret, `hide_blocks` all of them and `hide_lines` any others.

## 0.3.0

For Blood 0.0.23.

**The editor**
- Keeps a copy of unsaved text. After a crash, a closed terminal or a lost connection, opening the file again offers to bring it back.
- Refuses pipes, devices and files over 100 MB. Before, a pipe hung it, and a device such as `/dev/zero` used up all memory.

**The widget**
- New: `Editor.revision` tells whether the text has changed.

**Both**
- Needs Blood 0.0.23 to build, and to use the widget.
- Up and Down keep the column when they cross a shorter line.

## 0.2.0

Projects, still for Blood 0.0.20.

- Opens folders: `stafr FOLDER`, or Ctrl-O with a folder. Ctrl-T finds a file in the project by parts of its name.
- Starts without a path too, with the files in the current folder.
- The status bar cuts long paths at the start, so the file's name stays visible.

The widget hasn't changed since 0.1.0. The known limits of 0.1.0 still apply.

## 0.1.0

The first release, for Blood 0.0.20.

**The editor**
- Opens, edits and saves files. Saves are atomic, and it asks before overwriting a file that changed on disk.
- Colours Blood code, and shows errors from `blood check` after each save. F8 goes through them, also in other files.
- Find and replace, go to line, matching brackets, and finishing words from the file.
- Indents, comments, moves and duplicates lines. Undo works a word at a time.

**The widget**
- The `stafr` package is a code editor for `tui` programs, with highlighting supplied by the caller. The API may still change.

**Known limits**
- The Linux programs need glibc 2.34 or newer, such as Ubuntu 22.04 or Debian 12.
- The macOS program needs macOS 15 and an Apple chip, and isn't signed. macOS may refuse to open one that was downloaded with a browser. One downloaded with `curl` opens.
- The colours for light terminals haven't been tried in a real one.
