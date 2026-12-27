# Design

## Phase 0: how to draw the editor

### Recommendation

**Keep `TextInputState` for editing, and give `View.input_box` only the visible lines** (variant D). This is a mix of the two options we started with.

- The text, caret keys, paste and undo stay in `TextInputState`, so we don't rebuild them.
- Redraw time doesn't grow with the file.
- `tui.run`, the hardware cursor, focus and `View.input_span` all keep working.
- The widget controls what is shown, so it can expand tabs and pad the current line.

Speed alone doesn't decide this. Every variant is far below the 16.7 ms of a 60 Hz frame at 10,000 lines.

### What was compared

| | Editing state | Drawing |
|---|---|---|
| A | `TextInputState` | `tui.text_input` with the whole document, visible lines highlighted |
| A2 | `TextInputState` | as A, whole document highlighted |
| B | our own, over `ui.doc` | a canvas, visible lines only |
| C | our own, over `ui.doc` | `View.input_box`, visible lines only |
| D | `TextInputState` | `View.input_box`, visible lines only |

Tests check that all five show the same text, and that C and D match A in the style of every cell and in the cursor position.

### Draw times

Microseconds, with the view at the end of the document. "Redraw" is an unchanged frame. "Key" is typing one character and drawing. Each figure is the median of seven runs, and each run is the median of 300 frames.

| Variant | Redraw 100 | Redraw 2,000 | Redraw 10,000 | Key 100 | Key 2,000 | Key 10,000 |
|---|--:|--:|--:|--:|--:|--:|
| A | 66 | 123 | 491 | 54 | 124 | 498 |
| A2 | 41 | 258 | 1668 | 40 | 364 | 1180 |
| B | 23 | 24 | 25 | 25 | 41 | 102 |
| C | 58 | 58 | 60 | 63 | 79 | 144 |
| **D** | 48 | 51 | 57 | 42 | 53 | 151 |

The slowest 95th percentile in any run was 1.9 ms (A2).

**How far to trust these:** the machine was a shared 4-core cloud VM (Xeon, 2.1 GHz), and medians moved by up to 2x between runs. The growth with file size is clear. Small gaps, such as C against D or A against A2 at 100 lines, are noise. The times cover building, layout, painting and encoding, but not the terminal itself. The spike's highlighter only knows keywords, and B, C and D don't scroll sideways yet. The spike is in the commit "Phase 0: compare ways to draw the editor".

`tui.run` also rebuilds the layout before each key in a batch, so variants that pass the whole document pay that cost more than once during fast typing or key repeat.

### Why not the others

- **A, `text_input`:** fast enough for normal files, but redraw grows with the file. It also can't show tabs, and the gutter can't read the scroll offset through the public API.
- **B, canvas:** the fastest, by about 0.03 ms a frame. In return we would write our own event loop, because `tui.run` never paints canvases, and rebuild caret movement and paste. That makes a poor widget: every app using it would need the same loop.
- **C, our own state:** as fast as D, but rebuilds what `TextInputState` already has.

### Cost of D: placing the caret

`TextInputState` has no caret setter ([UPSTREAM.md](UPSTREAM.md), item 1). D gets around that by pressing arrow keys. It uses only public API, leaves undo alone, reaches every grapheme in the test, and takes about 0.5 ms to cross 10,000 lines. It is still a stand-in for a missing function, so it should live in one place and go away once `set_caret` exists.

If upstream refuses a setter, C is the fallback. The drawing code is the same.

## Facts checked against 0.0.20

| Claim | Result |
|---|---|
| `TextInputState` has text, cursor, scrolling, paste and undo | True. Enter returns `Submit` even in multiline mode, so the editor inserts the newline. Tab and Page Up/Down aren't handled. |
| `input_span` styles ranges of the last input | True. It colours text cells only, so highlighting a full line needs padding. |
| There is no selection | True. Shift with an arrow key is ignored. |
| `text_input` passes the whole document on each draw | True, and it costs about 0.5 ms at 10,000 lines. |
| First diagnostic line ends with `at FILE:LINE:COL (expr N)` | Only for `check` errors. `load` errors, such as syntax errors and unknown names, have no `(expr N)`. |
| Columns are 1-based and count characters | True, tested with Romanian letters and emoji. |
| Exit code 1 with valid JSON means there are errors | True. |

Load errors also stop the check, so type errors stay hidden until they are fixed.

## Phase 1: the editor

### Parts

- `stafr/` is the widget: `Editor` holds the state, `Editor.handle_key` and `Editor.paste` change it, `stafr.editor` draws it. Its package `caps` allow only reading the environment, so it can't open files or start programs.
- `editor/` is the program. `file.blood` loads and saves, `app.blood` has the keys, questions and status bar, `main.blood` starts it.

### Highlighting

Blood's `syntax` package does the lexing. The widget keeps the lexer state at the start of each line it has passed. An edit throws away the states below it, and drawing lexes only as far as the last visible line. A property test compares this with lexing from scratch after random edits.

### Saving

- "Changed on disk" compares contents, not times, so touching a file gives no false warning and a change within the same clock tick is not missed. It costs one extra read per save. A change made between that read and the rename is not noticed.
- An existing file is saved with `Fs.write`, which is atomic, flushed to disk and keeps the permissions. A new file is saved with `Fs.write_atomic`, because `Fs.write` would give it mode 0600. That one is atomic but not flushed.
- An atomic save renames a new file over the old one. That would silently replace a read-only file, so the save first opens the file for writing and stops if that fails. Symbolic links are followed. Other hard links keep the old contents.
- A file whose lines all end in `\r\n` keeps those endings. Mixed endings are left alone, and each `\r` shows as `�`.

### Undo

The limit is 10,000 edits or 64 MiB. A typed character is one edit ([UPSTREAM.md](UPSTREAM.md), item 5).

### Speed

The whole program at 120 by 40 in a release build, typical of three runs. "Jump" goes from the first line to the last, which lexes the whole file once.

| Lines | Redraw | Type one character | Jump to the end |
|--:|--:|--:|--:|
| 100 | 0.12 ms | 0.12 ms | 0.7 ms |
| 2,000 | 0.12 ms | 0.15 ms | 2.4 ms |
| 10,000 | 0.12 ms | 0.32 ms | 10 ms |

## Phase 2: compiler errors

### Running the check

- `check.blood` runs one worker thread for the whole session. A save sends it a request. It runs `blood --json check --all-errors` in the workspace folder (or the package folder, if there is no workspace), reads the JSON and sends the result back through the channel that `tui.run` reads. `terminal.WakeChannel` wakes the screen.
- Every 50 ms the worker looks for a newer request, or for the program quitting. Either kills the running check with its process group. Each result carries the number of its request, and the app ignores all but the newest.
- Killing a check doesn't seem to harm Blood's store: after 30 hard kills at different moments, the next check gave the right errors.
- A test runs the real worker with a shell script in place of the compiler, so it covers replacing and stopping without depending on how fast `blood` is.

### Showing errors

- The widget knows nothing about compilers. `Editor.set_problems(text, problems)` takes lines, columns and messages, plus the text they refer to. That text can be older than the one on screen, because typing goes on during a check. The widget works out what changed since and moves the problems along.
- After that, problems move with each edit. One whose text is deleted goes away. The others stay until the next check, even if the edit fixed them.
- The compiler gives a point, not a range. The widget marks the string there, or the word, or one character. At the end of a line there is nothing to underline, so only the gutter shows it.
- Syntax errors and unknown names hide type errors until they are fixed, so the count can go up after a fix.
- Two rows above the status bar hold the message while the file has errors. They stay on lines without errors, so the text doesn't jump. A message longer than two rows is cut off.

## Phase 3: the widget

### Selection

- `TextInputState` has no selection, so `Editor` keeps an anchor byte, and the selection runs from there to the caret. Any edit drops it, undo included.
- Typing, Enter, Tab, deleting and pasting replace the selection with one `replace_range`, so one undo brings it back.
- Selected and found text uses the terminal's own text colour. Syntax colours, comments above all, are too faint on the selection colours to read well.
- A selected line break shows as one selected space, so empty lines in a selection are visible.

### Clipboard

- The widget only gives out text. The program sends it to the terminal with OSC 52, which works over SSH but which some terminals ignore, and there is no way to find out. So Ctrl-V pastes the program's own last copy. Text from other programs comes in through the terminal's paste.

### Search

- It ignores case for all letters with a one-to-one lowercase form, so `ț` finds `Ț`. It doesn't ignore accents: `tara` doesn't find `țara`.
- Matches are found again after each edit while a search is on. The program's search box ends the search when it closes.
- The search box is a `tui` overlay, because an overlay takes the focus and gives it back. Disabling the editor's input would move the focus too, but `tui` draws a disabled input without its colours.

### Highlighting

- `Highlighter` is a trait with one function: from a line and the state before it, give marks and the state after it. The editor keeps one state per line, so an edit only repeats the work below it. That needs no knowledge of the language.
- `Editor` has the highlighter as a type parameter, so calls are direct and a state can be any small value.
- The editor puts a careless highlighter's marks right: it fills gaps, drops overlaps and never splits a character. A property test covers this.
- The Blood colours moved to the program. The widget no longer depends on `syntax`.

### Example

`example/main.blood` is compiled and tested by `just gate`, which also checks that the README shows the same text. CI runs `just gate`.

### Speed

The widget alone at 120 by 40 in a release build, without syntax colours, typical of three runs. Every line has four matches of `t` and one of `ț`.

| Lines | Redraw | Redraw with matches | Find `t` | Find `ț` |
|--:|--:|--:|--:|--:|
| 100 | 0.09 ms | 0.11 ms | 0.01 ms | 0.04 ms |
| 2,000 | 0.09 ms | 0.11 ms | 0.09 ms | 0.9 ms |
| 10,000 | 0.09 ms | 0.11 ms | 0.46 ms | 4.5 ms |

A search with letters outside ASCII is about ten times slower, because it decodes every character. That is still fast enough to run on each key.

## Phase 4: editing comforts

### Changing many lines

- Indenting, commenting and replacing all build a list of small patches and apply them as one `replace_range` over whole lines. So each is one undo step, and `tui` never widens the edit inside a character.
- The caret and the selection stay on the same text.
- An edit that keeps the number of lines moves compiler errors line by line. Before, every error in it stretched over all the lines.

### Undo by word

- `tui` keeps one step for each typed character ([UPSTREAM.md](UPSTREAM.md), item 5). The editor counts how many of them belong together and undoes that many.
- A word and the spaces after it are one step. Moving the caret, Enter, pasting and any other command start a new one.
- The limit is still 10,000 of `tui`'s steps.

### Brackets

- The pair is marked when the caret is on a bracket or just after one. Brackets in strings and comments don't count, which works for any language because it uses the highlighter's marks.
- Only brackets of the same kind are counted.
- Drawing looks through at most 1,000 lines. Ctrl-] looks through the whole file.

### Speed

The widget with Blood's colours at 120 by 40 in a release build, typical of three runs.

| Lines | Redraw | Redraw at a bracket without a match | Ctrl-] through the whole file | Indent all | Comment all | Replace four matches a line |
|--:|--:|--:|--:|--:|--:|--:|
| 100 | 0.14 ms | 0.22 ms | 0.08 ms | 0.04 ms | 0.04 ms | 0.04 ms |
| 2,000 | 0.14 ms | 0.9 ms | 2.2 ms | 0.6 ms | 0.5 ms | 0.5 ms |
| 10,000 | 0.15 ms | 0.9 ms | 13 ms | 2.6 ms | 2.9 ms | 2.8 ms |

## Moving and duplicating lines

- Both are one undo step, and the caret and the selection go along, so pressing the key again goes on with the same lines.
- Compiler errors move with their line. An undo only sees which bytes changed, so after undoing a move, errors in those lines may be on the wrong one until the next save.

## Finishing words

- The words come from the text itself, so it works for any language and needs no compiler. Case matters, and words in strings and comments count.
- The nearest word comes first, on either side of the caret. At most 50 different words are offered.
- This is for Alt-/, and for Ctrl-Space where `auga` has nothing. There is no list to choose from. Each press puts the next word in the text, and after the last one comes back what was typed. Only one try stays in the undo history.
- Only the end of the word is inserted, so `tui` never widens the edit into the character before it.
- At 10,000 lines the first press takes about 9 ms, and each one after it 0.4 ms or less.

## Opening another file

- It gets a tab, or goes to the one it has. See "Tabs and panes".
- F8 goes to the first error in another file only when this file has none. Then that file is checked, so fixing, saving and pressing F8 goes through all of them.
- Every check gets a new number, and only the newest one counts. Its result goes to all open files of the same project, each compared with the text that was saved.

## Opening a folder

- A project is only a folder to pick files from. Errors still come from the workspace or package around that file.
- `stafr FOLDER`, or `stafr` alone for the current folder, starts without a file. Until one opens, the list stays, so there is never text without a place to save it.
- A folder that was opened by hand stays the project. Otherwise each Ctrl-P looks for the project around the current file.
- Blood's `walk` package lists the files and follows `.gitignore`. Blood's `fuzzy` package ranks them. Without a query they are in alphabetical order.
- Each Ctrl-P lists the folder again, so new files show up. This runs on the drawing thread. It stops at 20,000 files or 100,000 entries.
- Links to files are listed. Links to folders aren't followed, but one can be opened as the project.
- The status bar cuts long paths at the start, because the end has the file's name.

Release build, typical of three runs, with the disk cache warm. The first listing of `/usr` took 93 ms.

| Folder | Files | List | Match five letters |
|---|--:|--:|--:|
| stafr | 41 | 0.2 ms | 0.01 ms |
| Blood's repository | 6,843 | 11 ms | 0.2 ms |
| `/usr` | the first 20,000 | 27 ms | 0.8 ms |

## Finding in all files

- A thread of its own searches while you type. A newer search ends a running one, and late answers are dropped.
- It searches the files that Ctrl-P lists, so it follows `.gitignore`. They are listed again each time the prompt opens, not for each letter.
- The open file is searched as it is on the screen, saved or not.
- Files over 5 MB, files with a zero byte or that aren't UTF-8, and links are left out. It stops at 1,000 lines. The count then ends in a plus sign.
- Each line is listed once, however often the text is in it. Going there selects the first one, and F3 goes on in that file.
- Many terminals send the same for Ctrl-Shift-F as for Ctrl-F. So a second Ctrl-F does it too, with the text typed so far.

Release build, text that is nowhere, from the key to the screen. The first search read files that the system may not have had in memory. With them there, it took 40 ms in `/usr/lib/python3`.

| Folder | Files | First search | Later ones |
|---|--:|--:|--:|
| stafr | 41 | 2 ms | 1 ms |
| `/usr/lib/python3` | 3,038 (50 MB) | 350 ms | 25 ms |
| `/usr/share` | the first 20,000 (of 362 MB) | 1.5 s | 0.1 s |

Letters outside ASCII take longer: 0.2 s in `/usr/lib/python3`.

### Replacing

- It asks once, with the number of lines and files, because most files are not open and have no undo.
- It refuses while the search runs or if the list was cut short: what is replaced is what was shown.
- Each file is read again just before. An open file changes in its editor as one undo step, and is saved only if it had nothing unsaved.

## Loading the file again

- When the file changed on disk, the question at saving also offers to load it. Alt-L does the same at any time.
- It never asks about unsaved changes, because it is one undo step: Ctrl-Z brings the old text back, and saving that overwrites the file without asking again.
- Only the lines that differ are replaced. So the caret stays at its text, also when lines were added above it.
- If the file is gone or isn't readable text, nothing changes.
- The program doesn't watch the file. It notices a change at the next save or Alt-L.

## Unsaved text

- Every signal that ends the program did so at once, and the text was lost. `tui.run` puts the terminal back but tells the program nothing, and a trap or SIGKILL can't be caught at all. So the text is written while typing goes on, not at the end.
- The file itself is never touched before Ctrl-S. The copy goes to the user's state folder, because one next to the file would show up in Git and in file lists.
- A thread writes it: the first change at once, then the newest text once a second. The drawing thread only hands the text over.
- Each running program has one copy of each file, named after a hash of the file's path and its own id, and holds a lock with that id until it ends. The system frees the lock however the program ends. So a copy without a lock is left over, and the same file open in two terminals raises no false question.
- Bringing the text back is one undo step. The old copy stays until the text is saved or discarded, so a second crash loses nothing either.
- Later is an answer too: Esc leaves the copy for the next time.
- It is not flushed to the disk, so a power cut can lose it. Flushing every second would keep slow disks busy.

Tried with SIGTERM, SIGHUP, SIGKILL, SIGSEGV and a terminal that went away.

## Files that don't open

A pipe has no end to wait for, and a device may have none at all, so only regular files open. The limit of 100 MB is about memory: each key copies the text. With 50 MB and 2 million lines the program took 264 MB, a key about 0.1 s, and jumping to the end 0.45 s.

## Help with Blood code

- `auga` is also a language server, but `stafr` calls it as a library. The protocol would need a second program, an LSP client with UTF-16 positions, and a copy of the text on both sides. In the program it is one function call, with bytes as positions.
- The alternative was `blood lsp`. In 0.0.23 it has no completion, uses or renaming, and on this project its first answer took about 3 s and 714 MB. A check after each save still comes from the compiler, which knows better than `auga` what is wrong.
- A thread answers the questions, like the one for checks, so a big project never holds up a key. Only the newest question is answered, and an answer counts only if the text and the caret are still where they were. Letters typed after the dot ask again.
- Nothing is read before the first question. After that, each question brings the text on the screen, and the project is read again after a save, a load or a change of file.
- That thread can't read the environment, because Blood's binding for it isn't marked `shareable`. It gets a copy.
- `auga` reports files that it can't read on stderr, which would land on the screen, so it runs with `std.sys.Stdio.Null`.
- The list opens by itself only after a dot. Opening it for each word would get in the way of Enter and Tab.
- The list goes under the caret and the signature above it, so both fit. In the first line there is no row above, and the list wins.
- Ctrl-Space falls back to words from the file, so the key is never useless in comments and strings.
- Terminals differ in which function keys they pass on, so each but F1 has a second key with Alt. For declarations and uses, those are the ones of Emacs.
- Renaming is one undo step in each open file. The caret stays on its text.
- A rename answers with the text that its changes are for. If a file has another text by the time of the yes, nothing is renamed at all.
- `auga` refuses to rename what it can't follow everywhere, because a wrong rename in a closed file is easy to miss. It also reads the project again as it would be, and refuses if a name there means something else than before.

Release build on this project, 45 files and 6,539 lines, typical of three runs:

| Question | Time |
|---|--:|
| The first, which reads the project | 16 ms |
| What can follow, after a change | 1.4 ms |
| Meaning, declaration or uses | 6 ms |
| All declarations | 1.3 ms |
| Renaming in all files | 100 ms |

Memory goes from 5 MB to 17 MB with the first question.

## Hiding lines

- The widget keeps ranges of rows. The text never changes, so hiding isn't an undo step and doesn't mark the file as modified.
- The first line stays and says how many are hidden. A last line that starts with the closing bracket stays too, so the block still reads as one.
- Blocks come from brackets, with those in strings and comments left out by the highlighter's marks, and else from the indent. So the widget still knows no language. `blood lsp` gives ranges too, but would need the protocol.
- Shift-F9 hides only the outermost blocks. Opening one then shows all of it.
- The caret is never on a hidden line. Arrow keys step over them. Anything that goes to a place, such as finding, an error or undo, shows it.
- An edit that adds or removes lines moves the blocks below it, and opens those it touches. One that keeps the number of lines, such as a rename, opens nothing. Undo opens whatever it changes, so its effect shows.
- Moving, copying, indenting and commenting a line takes along what is hidden under it.
- A problem in a hidden line shows its sign at the line above.
- Nothing is remembered after the file closes.

With 10,000 lines and 1,000 blocks, hiding all of them takes 0.3 ms with a highlighter that does nothing, and hiding one takes 0.01 ms. A draw takes 0.04 ms with nothing hidden and 0.1 ms with everything hidden.

## Project tree

- It comes from the same walk as the file list, so both show the same files. It is read when you go to it, not watched.
- Folders come first, then names without regard to case.
- Letters start the file search, so typing a name works from the tree as it did from the list that it replaced.
- Keys that would change the text do nothing while the tree has them, because nobody is looking at the caret.
- A narrow terminal has no room for both, so there the tree covers the text.

### Making, moving and deleting files

- Nothing is ever overwritten: a name that is taken is refused.
- Open files go along with a rename, and so do their copies of unsaved text. Deleting closes the tabs of what is gone.
- Deleting is final, since there is no common trash across systems. So it asks, and says when it takes a whole folder or unsaved changes.

## Opening the last tabs again

- The list of tabs is in the state folder, one file for each project folder. It is written while you work, like the copies of unsaved text, so a crash doesn't lose it.
- Only a start with a folder uses it. `stafr FILE` is often called by another program, such as Git, and must show that file alone.
- Files that are gone are left out. Text that wasn't saved is offered when its tab is shown.

## Git

- A thread runs `git status` and `git cat-file` and compares the lines with Blood's `diff` package. It compares with the last commit, not with what is staged.
- The lines are compared again after each change, but only for the newest text. Git itself runs only when the files may have changed: after a save, a change in the tree, or when the terminal gets the focus back.
- Both commands only read. `--no-optional-locks` keeps them out of the way of your own `git`, and `core.fsmonitor=false` stops one setting with which a repository can start a program. Filters, such as those of Git LFS, still run as they do for `git status` in a shell, or their files would show as changed.
- The widget only gets line numbers. It moves the signs along until the next answer.
- Putting a change back only edits the text, as one undo step. Nothing here writes to the repository.

## Running tests

- F5 runs `blood --json test` in the project's folder on a thread of its own, so checks after a save go on. Shift-F5 or quitting kills it with its process group.
- It never runs by itself, because tests are programs and can do anything.

## Running the program

- F7 runs `blood run` on a thread of its own, through `sh`, which puts both output streams in one in the order of writing. Shift-F7, a new run or quitting kills it with its process group.
- It gets no input. A program that needs a terminal can't share this one with the editor.
- At most the last 5,000 lines are kept, and 200 KB between two messages, so a program that writes without end can't fill the memory or hold up the keys.

## Linter

- `blood lint` runs after a check without errors, because with errors it says nothing more. Its findings are hints: another colour, and never counted as errors.
- Alt-I runs `blood lint --fix` for one file only, and only if it has no unsaved changes, since the linter writes the file itself. The new text then comes in as one undo step.

## Files that change on disk

- A thread looks at the open files once a second: size, time of change and inode. That works the same on every system and over the network, and needs no limits raised as `inotify` may.
- A file without unsaved changes shows its new text, which undo takes back. One with changes is left alone. One that is gone stays open.

## Commands and settings

- The list of commands is also what the settings can give keys to. Each command stands for its usual key, so a new key does exactly the same, and there is only one place that handles it.
- Settings are TOML, read with Blood's own package. An error leaves everything as it was and names the line or the setting.

## Long lines

- With wrapping, a row on the screen is a part of a line. Lines are cut only when they are drawn or the caret moves in them, so the size of the file doesn't matter.
- A line is cut between two words where it can be, and its other rows start under its indent.
- Processor time of the whole program at 160 by 50, for 50 keys, in a release build:

| File | Typing | Typing, wrapped | Down | Down, wrapped |
|---|--:|--:|--:|--:|
| 10,000 lines of 505 bytes | 490 ms | 500 ms | 40 ms | 50 ms |
| One line of 980 KB | 1,690 ms | 1,220 ms | 700 ms | 690 ms |
| 100,000 lines of 127 bytes | 1,280 ms | 1,230 ms | 30 ms | 60 ms |

## Pairs

- A pair comes only where it helps: not right before a word, and for a quote not right after one.
- An apostrophe has no partner, because it is often just that.
- Typing the closing bracket passes the one that is there, so typing as if there were no pairs gives the same text.

## Several carets

- `tui`'s input has one caret. The widget keeps the others in a list and builds each edit as a list of patches, applied as one `replace_range`. So an edit at all carets is one undo step.
- Moving puts the caret at each place in turn and presses the key there, so all of them move as one does.
- With one caret, `tui` still does the editing. A property test checks that random keys do the same at two carets as at one.
- Carets that meet become one. Hiding lines and moving lines go back to one caret, so nothing is typed out of sight.
- Undo and redo bring back the carets that were there.
- Ctrl-D on a word finds only whole words with the same case, as in VS Code.

With 100,000 lines (1.5 MB) and 10,000 carets, the most there can be, a key took about 9 ms of processor time.

## Tabs and panes

- `App` holds the file in use, so nearly all code works on one file as before. The others wait in their panes, and changing the tab swaps them. Swapping moves a few values and copies no text.
- `tui` gives the focus to an input by its key and offers no way to set it. So the pane in use always has the same key, and the others are drawn as plain rows without an input.
- The same file in two panes has two editors that are kept equal after each key. Each keeps its own caret, folds and undo. Sharing one text would need a widget that separates the text from the view, and `tui`'s input holds both. At 5 MB a key takes about 20 ms this way, instead of 9 ms.
- Panes are a list: each starts a column or goes under the one before. That can't show every arrangement a tree of splits can, but it needs no more keys and no more code.
- The row of tabs shows only when there are two tabs or panes, so a single file looks as it did.
- Quitting goes through the files with changes. Discarding only marks one, so Esc at a later one still loses nothing.

## Mouse

- Drawing notes what is where, and a click looks there. So a click always means what is on the screen.
- `tui` can turn the mouse on, but its input would place the caret by its own idea of the text. The widget computes the place from the rows that it drew, with tabs, folds and wide characters.
- Scrolling leaves the caret where it is, so it can be out of sight. The next key brings it back.
- A drag past the edge scrolls only while the mouse moves, because the program has no timer.
- Without a row of tabs, the text starts in the first row of the screen, and nothing is above to drag to. There the wheel scrolls while the button is held.

## Keys

- They follow VS Code and Zed. Without the Kitty protocol a terminal can't tell Ctrl-Shift-E from Ctrl-E or Ctrl-Enter from Enter, so the important ones have a second key.
- Ctrl-W closes a tab, though shells delete a word with it. In the search box and other prompts it still does that, because they have no tab to close.
- Many terminals send Ctrl-Shift-L as Ctrl-L, which selects the line, so Alt-A selects all places too.
