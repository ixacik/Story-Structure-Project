# Story Structure Playground

Story Structure Playground turns the same set of facts into three possible video outlines. Switch openings to see which facts move, then copy the outline you want to write from.

## Try it

Open [the saved demo](Prototype/Playground%20Source/Playground.html) in a browser from your local copy. Pick **Result first** and look for **F4** at the top. Switch to **Question first** and it moves back to fourth place. **Copy outline** gives you the opening and the facts in that order. The [WebKit prototype](Prototype/Playground%20Source/README.md) also supports live generation on a compatible Mac.

For the native app, use an Apple silicon Mac running macOS 26 or later with Xcode or Command Line Tools and the macOS 26 SDK or newer. From the repository root, run

```sh
./Native/build.sh
open "Story Structure Playground.app"
```

With empty notes, choose **Try the Tides Example**. You can compare the saved outlines without Apple Intelligence. To generate your own, enable Apple Intelligence, paste **3–8 facts** into Source Notes, one per line (up to 240 characters each), and press **⌘↩**.

The app saves your notes locally. The on-device model suggests openings, a fact order and short production cues. Each fact keeps its original wording after trimming and carries its number and color across all three outlines. The app drops repeated or invalid references and puts missing facts at the end. Check the opening against your sources before recording.

## Compare and export

**Compare** shows all three outlines. Each column has its own **Copy** button and a menu for copying the opening or saving Markdown. Press **⌘1**, **⌘2** or **⌘3** to return to a single outline. If you edit the facts, generate again before copying.

| In single view | Shortcut |
| --- | --- |
| Copy opening and story beats | ⇧⌘C |
| Copy just the opening | ⌥⌘C |
| Save as Markdown | ⇧⌘S |

See [Native](Native/README.md) for Vim keys and build options.

## Checks

Run `./Tests/run.sh` on the same Mac. It compiles four small Swift programs and runs them without opening the app or calling the model. They check fact order and exports, switching outlines after edits, the whole-note `fah` shortcut and beat positions during animation.

## Project notes

We started with a question. How can someone making their first explainer try a few openings before writing the script? Our first prototype showed three routes side by side in a browser. In the native app, you can also switch between openings and watch each fact move to its new position.

Our proposal included a comparison with a chat workflow. We have no study results to share here.

| Tag | What to try |
| --- | --- |
| `week12-base` | Open the saved tides comparison in a browser and copy one route. |
| `native-preview` | Build the SwiftUI app and put two openings side by side. |
| `ui-rework` | Compare all three outlines and save one without changing the others. |

### Team

- **Patrik Levák** built the native layout, fact labels, animations, loading states, menus, editor focus and outline controls.
- **Luis** worked on route types, the WebKit bridge, demo packaging, cues, fact ordering, exports, Vim editing, three-way comparison, tests and docs.
- **Ahmed** worked on the model, prototype cards, saved example, draft storage, generation requests, opening selection, two-way comparison, shortcut tests and app signing.

### Sources and design references

The example uses NOAA’s [overview of tides](https://oceanservice.noaa.gov/facts/tides.html) and [explanation of high tide frequency](https://oceanservice.noaa.gov/facts/high-tide.html). Design references included [Descript’s script editor](https://www.descript.com/blog/article/how-to-use-descript), [Figma’s comparison view](https://help.figma.com/hc/en-us/articles/15023193382935-Compare-changes-in-Dev-Mode) and [Raycast’s clipboard shortcuts](https://manual.raycast.com/clipboard-history).

## Codex assistance

We used OpenAI Codex to understand how Swift communicates with WebKit, set up the prototype and refine the interface. It also helped with the slides, saved demo, test runner and documentation. We reviewed the code and examples together.
