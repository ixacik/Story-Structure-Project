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
                Toggle("Side by side", isOn: $workspace.isComparing)
                HStack(alignment: .top, spacing: 16) {
                    preview(outlines, selection: Binding(get: { workspace.selection }, set: workspace.choose))
                    if workspace.isComparing {
                        Divider()
                        preview(outlines, selection: Binding(get: { workspace.comparisonSelection },
                                                              set: workspace.chooseComparison))
                    }
                }
            }
        }
        .padding()
    }

    private func preview(_ outlines: OutlineSet, selection: Binding<OpeningStyle>) -> some View {
        let style = selection.wrappedValue
        return VStack(alignment: .leading) {
            Picker("Opening", selection: selection) {
                ForEach(OpeningStyle.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            Text(outlines[style].hook).font(.title2)
            ScrollView {
                BeatList(beats: outlines.beats(for: style))
            }
            HStack {
                Button("Copy") { workspace.copyOutline(for: style) }
                Button("Copy opening") { workspace.copyOpening(for: style) }
                Button("Save Markdown") { workspace.saveOutline(for: style) }
                if let feedback = workspace.feedback, feedback.style == style {
                    Text(feedback.message)
                }
            }
            .disabled(!workspace.canCopy)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
