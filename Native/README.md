# Native Mac app

[Try the app](../README.md#try-it)

## Build options

Run `./build.sh` from this directory on an Apple silicon Mac with the macOS 26 SDK or newer. The script compiles the Swift files, copies the icon and images, then signs the bundle locally. By default it replaces `Story Structure Playground.app` in the repository root. To keep another build alongside it, choose a different output path.

```sh
./build.sh "../Story Structure Preview.app"
```

Set `SDKROOT` to an installed macOS SDK path to override the default. New openings require Apple Intelligence. The tides example works offline.

## Editing facts

Turn on **Vim** in Source Notes or choose **Editor → Vim Mode**. A block cursor indicates Normal or Visual mode. Insert mode uses the usual text caret. macOS shortcuts still work.

| Action | Keys |
| --- | --- |
| Insert or append | `i` `a` `I` `A` |
| Open a line below or above | `o` `O` |
| Return to Normal | `Esc` |
| Move by character, line or word | `h j k l` · `w b e` |
| Jump to line or document boundaries | `0` `$` · `gg` `G` |
| Select characters or lines | `v` or `V`, then move |
| Yank, delete or change a selection | `y` `d` `c` |
| Delete one character, yank or delete a line | `x` · `yy` · `dd` |
| Paste from the Vim register | `p` `P` |
| Undo or redo | `u` · `Ctrl-R` |

Vim commands apply to Source Notes. To copy a finished outline, use the controls in Story Beats.
