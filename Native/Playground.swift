import SwiftUI

@main
struct PlaygroundApp: App {
    private let workspace = Workspace()

    var body: some Scene {
        Window("Story Structure Playground", id: "playground") {
            PlaygroundView(workspace: workspace)
                .frame(minWidth: 1020, minHeight: 560)
        }
    }
}

private struct PlaygroundView: View {
    @Bindable var workspace: Workspace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var openingSelection

    var body: some View {
        HSplitView {
            sourcePane
                .frame(minWidth: 398, idealWidth: 440, maxWidth: 540, maxHeight: .infinity)
            resultsPane
                .frame(minWidth: 500, idealWidth: 780, maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)
        }
    }

    private var sourcePane: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 9) {
                    Image(systemName: "note.text")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text("Source Notes")
                        .font(.system(size: 18, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Toggle("Vim", isOn: $workspace.vimEnabled)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .font(.callout)
                        .pointerStyle(.link)
                        .help("Use Vim keys in Source Notes")
                }
                .padding(.horizontal, 17)
                .padding(.vertical, 14)

                Divider()

                if let notice = workspace.notice {
                    Label(notice, systemImage: "exclamationmark.circle")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 17)
                        .padding(.top, 12)
                }

                ZStack(alignment: .topLeading) {
                    SourceEditor(text: $workspace.source,
                                 vimEnabled: workspace.vimEnabled,
                                 mode: $workspace.vimMode)
                        .accessibilityLabel("Source Notes")

                    if workspace.source.isEmpty {
                        Text("Paste or type 3–8 facts, one per line.")
                            .foregroundStyle(.tertiary)
                            .padding(.top, 16)
                            .padding(.leading, 47)
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()

                HStack {
                    Text(workspace.facts.isEmpty ? "One fact per line" :
                            workspace.facts.count == 1 ? "1 fact" : "\(workspace.facts.count) facts")
                        .monospacedDigit()
                    Spacer()
                    if workspace.vimEnabled {
                        Text(workspace.vimMode.label)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .accessibilityLabel("Vim \(workspace.vimMode.label.lowercased()) mode")
                    }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 17)
                .padding(.vertical, 10)
            }
            .background(cardFill, in: .rect(cornerRadius: 14))
            .clipShape(.rect(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(cardStroke)
                    .allowsHitTesting(false)
            }

        }
        .padding(22)
        .frame(maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var cardFill: Color { WorkspaceSurface.elevated(in: colorScheme) }
    private var cardStroke: Color { Color(nsColor: .separatorColor).opacity(0.65) }

    private var resultsPane: some View {
        VStack {
            HStack {
                if workspace.isGenerating {
                    Button("Cancel", action: workspace.cancelGeneration)
                } else {
                    Button("Generate openings", action: workspace.generateOpenings)
                    if workspace.canShowExample {
                        Button("Try the Tides Example", action: workspace.showExample)
                    }
                    if workspace.outlines != nil {
                        Toggle("Side by side", isOn: $workspace.isComparing)
                    }
                }
            }
            ScrollView {
                if workspace.isGenerating {
                    GenerationSkeleton(facts: workspace.facts)
                } else if let outlines = workspace.outlines {
                    if workspace.isComparing {
                        sideBySide(outlines)
                    } else {
                        openingComparison(outlines)
                        outlinePreview(outlines)
                    }
                }
            }
        }
        .padding()
    }

    private var openingChangeAnimation: Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.20)
    }

    private func openingComparison(_ outlines: OutlineSet) -> some View {
        Picker("Opening", selection: Binding(get: { workspace.selection }, set: workspace.choose)) {
            ForEach(OpeningStyle.allCases) { option in
                Text(option.title).tag(option)
            }
        }
        .pickerStyle(.segmented)
    }

    private func outlinePreview(_ outlines: OutlineSet) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            outlineNotice(outlines)
            let style = workspace.selection
            DraftOpeningPanel(style: style) {
                openingLine(outlines[style].hook, style: style, fontSize: 29)
            }
            storyBeats(outlines, style: style, compact: false)
        }
        .padding(19)
        .background(cardFill, in: .rect(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14).strokeBorder(cardStroke).allowsHitTesting(false)
        }
    }

    private func sideBySide(_ outlines: OutlineSet) -> some View {
        let left = workspace.selection
        let right = workspace.comparisonSelection
        return VStack(alignment: .leading, spacing: 14) {
            outlineNotice(outlines)
            HStack(alignment: .top, spacing: 14) {
                comparisonOpening(outlines, style: left, title: "Left opening",
                                  selection: Binding(get: { workspace.selection }, set: workspace.choose))
                comparisonOpening(outlines, style: right, title: "Right opening",
                                  selection: Binding(get: { workspace.comparisonSelection }, set: workspace.chooseComparison))
            }
            HStack(alignment: .top, spacing: 14) {
                storyBeats(outlines, style: left, compact: true)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Left outline")
                storyBeats(outlines, style: right, compact: true)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Right outline")
            }
        }
    }

    private func comparisonOpening(_ outlines: OutlineSet, style: OpeningStyle, title: String,
                                   selection: Binding<OpeningStyle>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(title, selection: selection) {
                ForEach(OpeningStyle.allCases) { option in
                    Label(option.title, systemImage: option.symbol)
                        .tag(option)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            .pointerStyle(.link)

            openingLine(outlines[style].hook, style: style, fontSize: 20)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(cardFill.mix(with: .primary, by: 0.045), in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12).strokeBorder(cardStroke).allowsHitTesting(false)
        }
    }

    private func openingLine(_ hook: String, style: OpeningStyle, fontSize: CGFloat) -> some View {
        Text(hook)
            .font(.system(size: fontSize, weight: .semibold))
            .tracking(fontSize == 29 ? -0.7 : -0.3)
            .lineSpacing(3)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("Opening line: \(hook)")
            .id(style)
            .transition(reduceMotion ? .identity : .asymmetric(
                insertion: .offset(y: 4).combined(with: .opacity)
                    .animation(.easeOut(duration: 0.11).delay(0.05)),
                removal: .opacity.animation(.easeIn(duration: 0.06))
            ))
    }

    @ViewBuilder private func outlineNotice(_ outlines: OutlineSet) -> some View {
        if workspace.hasChanges {
            Label("Facts changed. Generate openings to update this outline.", systemImage: "arrow.clockwise")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else if outlines.hasOverlap {
            Text("Some openings lead into the same first fact.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func storyBeats(_ outlines: OutlineSet, style: OpeningStyle, compact: Bool) -> some View {
        VStack(alignment: .leading) {
            HStack {
                Button(compact ? "Copy" : "Copy Outline") { workspace.copyOutline(for: style) }
                Menu("More") {
                    Button("Copy opening") { workspace.copyOpening(for: style) }
                    Button("Save Markdown") { workspace.saveOutline(for: style) }
                }
                if let feedback = workspace.feedback, feedback.style == style {
                    Text(feedback.message)
                }
            }
            .disabled(!workspace.canCopy)
            BeatList(beats: outlines.beats(for: style))
        }
    }
}
