import SwiftUI

@main
struct PlaygroundApp: App {
    var body: some Scene {
        WindowGroup {
            PlaygroundView()
                .frame(minWidth: 760, minHeight: 540)
        }
    }
}

private struct PlaygroundView: View {
    @State private var workspace = Workspace()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Source notes").font(.headline)
                Spacer()
                Toggle("Vim", isOn: $workspace.vimEnabled)
                if workspace.vimEnabled { Text(workspace.vimMode.label) }
            }
            SourceEditor(text: $workspace.source, vimEnabled: workspace.vimEnabled,
                         mode: $workspace.vimMode)
                .frame(minHeight: 110)
            if let notice = workspace.notice { Text(notice) }

            HStack {
                if workspace.isGenerating {
                    Button("Cancel", action: workspace.cancelGeneration)
                } else {
                    Button("Generate openings", action: workspace.generateOpenings)
                    if workspace.canShowExample {
                        Button("Try the Tides Example", action: workspace.showExample)
                    }
                }
            }

            if workspace.isGenerating {
                GenerationSkeleton(facts: workspace.facts)
            } else if let outlines = workspace.outlines {
                if workspace.hasChanges {
                    Text("Facts changed. Generate again to update the outline.")
                }
                let selection = workspace.selection
                Picker("Opening", selection: Binding(get: { workspace.selection }, set: workspace.choose)) {
                    ForEach(OpeningStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                Text(outlines[selection].hook).font(.title2)
                ScrollView {
                    BeatList(beats: outlines.beats(for: selection))
                }
                let hook = outlines[selection].hook
                HStack {
                    ShareLink("Share outline", item: outlines.clipboardText(for: selection, hook: hook))
                    ShareLink("Share Markdown", item: outlines.markdown(for: selection, hook: hook))
                }
                .disabled(!workspace.canCopy)
            }
        }
        .padding()
    }
}
