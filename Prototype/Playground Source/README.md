# Story Structure Playground

A proof of concept for creators planning short science and technology explainers. It generates three story routes from the same source points so the creator can compare openings and choose an outline.

## Run the demo

Build the demo using the instructions below, then open **Story Structure Playground Demo.app** in the Prototype folder on an Apple silicon Mac with macOS 26 or later and Apple Intelligence available. The app comes with the tides facts filled in. Click **Generate routes** and follow the arrows down each path. The same fact keeps its label and color across paths. Choose a route and click **Copy outline**.

For a new topic, open **Your source points** and replace the example with 3 to 8 source points, one per line. Each point can have up to 240 characters. Press **Generate routes** again. The app uses the Mac's on-device model.

**Saved demo.html** opens in a browser and shows a prepared tides comparison. It lets you choose and copy a route even when live generation is unavailable.

## Build from source

To build with the macOS 26 SDK or newer and Xcode Command Line Tools, run `sh build.sh` from this folder. Pass an output path as the first argument to build into a separate app bundle.

`Playground.swift` calls Apple Foundation Models with a guided JSON schema. `Playground.html` renders the comparison, checks source reference coverage and order overlap, and lets the creator copy an outline. No training data or model weights are bundled. The facts remain verbatim in the displayed sequence. The model generates the hooks and rationales, so verify their claims against the source before scripting.

The prepared tides facts draw on NOAA's [What are tides?](https://oceanservice.noaa.gov/facts/tides.html) and [How many high tides are there per day?](https://oceanservice.noaa.gov/facts/high-tide.html).

Codex assisted in developing the prototype, preparing the slides, and writing the saved demo example.
