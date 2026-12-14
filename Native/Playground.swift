import SwiftUI

struct PlaygroundApp: App {
    private let workspace = Workspace()

    var body: some Scene {
        Window("Story Structure Playground", id: "playground") {
            PlaygroundView(workspace: workspace)
                .frame(minWidth: 1280, minHeight: 750)
                .preferredColorScheme(CommandLine.arguments.contains("--light") ? .light : .dark)
                .task {
                    try? await Task.sleep(for: .milliseconds(260))
                    if let window = NSApp.windows.first(where: { $0.canBecomeKey }),
                       let screen = window.screen ?? NSScreen.main {
                        let visible = screen.visibleFrame
                        let width: CGFloat = 1340
                        let height: CGFloat = 814
                        window.setFrame(NSRect(x: visible.midX - width / 2, y: visible.midY - height / 2,
                                               width: width, height: height), display: true)
                    }
                    guard CommandLine.arguments.contains("--sample") else { return }
                    workspace.source = ""
                    workspace.showExample()
                    workspace.isComparing = CommandLine.arguments.contains("--compare")
                    guard CommandLine.arguments.contains("--movie") else { return }
                    try? await Task.sleep(for: .seconds(4.0))
                    workspace.choose(.result)
                    try? await Task.sleep(for: .seconds(1.25))
                    workspace.choose(.misconception)
                    try? await Task.sleep(for: .seconds(1.25))
                    workspace.choose(.question)
                    try? await Task.sleep(for: .seconds(1.45))
                    workspace.choose(.result)
                }
        }
        .defaultSize(width: 1240, height: 770)
        .defaultPosition(.center)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            CommandMenu("Editor") {
                Toggle("Vim Mode", isOn: Binding(get: { workspace.vimEnabled }, set: { workspace.vimEnabled = $0 }))
            }
            CommandMenu("Outline") {
                if workspace.isGenerating {
                    Button("Cancel Generation", action: workspace.cancelGeneration)
                        .keyboardShortcut(.escape, modifiers: [])
                } else {
                    Button("Generate Openings", action: workspace.generateOpenings)
                        .keyboardShortcut(.return)
                }

                Button("Copy Outline", action: workspace.copyOutline)
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                    .disabled(!workspace.canCopy)

                Button("Copy Opening", action: workspace.copyOpening)
                    .keyboardShortcut("c", modifiers: [.command, .option])
                    .disabled(!workspace.canCopy)

                Button("Save Outline as Markdown…", action: workspace.saveOutline)
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                    .disabled(!workspace.canCopy)

                Divider()

                Toggle("Side-by-Side View", isOn: Binding(
                    get: { workspace.isComparing },
                    set: { workspace.isComparing = $0 }
                ))
                .disabled(workspace.outlines == nil || workspace.isGenerating)

                ForEach(OpeningStyle.allCases) { style in
                    Button(style.title) { workspace.choose(style) }
                        .keyboardShortcut(KeyEquivalent(Character(style.shortcut)))
                        .disabled(workspace.outlines == nil || workspace.isGenerating)
                }

                Divider()

                Button("Try the Tides Example", action: workspace.showExample)
                    .disabled(!workspace.canShowExample)
            }
        }
    }
}

@main
enum EntryPoint {
    @MainActor static func main() async {
        if CommandLine.arguments.contains("--stdin") {
            do {
                let input = FileHandle.standardInput.readDataToEndOfFile()
                let facts = try JSONDecoder().decode([String].self, from: input)
                let response = try await generate(facts)
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                FileHandle.standardOutput.write(try encoder.encode(response))
            } catch {
                FileHandle.standardError.write(Data("\(error)\n".utf8))
                exit(1)
            }
        } else {
            PlaygroundApp.main()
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
        .tint(.primary)
        .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 8) {
                    Image(systemName: "list.bullet.indent")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 18, height: 20)
                        .accessibilityHidden(true)
                    Text("Story Structure")
                        .font(.system(size: 14, weight: .semibold))
                }
            }
            .sharedBackgroundVisibility(.hidden)

        }
        .onChange(of: workspace.notice) { _, notice in
            if let notice { AccessibilityNotification.Announcement(notice).post() }
        }
        .onChange(of: workspace.isGenerating) { _, isGenerating in
            if isGenerating { AccessibilityNotification.Announcement("Generating openings").post() }
        }
        .task(id: workspace.copyCount) {
            guard workspace.feedback != nil else { return }
            do {
                try await Task.sleep(for: .seconds(2))
                workspace.clearCopyFeedback()
            } catch { }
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
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    resultsHeader.id("workspace-top")

                    if workspace.isGenerating {
                        GenerationSkeleton(facts: workspace.facts)
                            .transition(.opacity)
                    } else if let outlines = workspace.outlines {
                        if workspace.isComparing {
                            sideBySide(outlines)
                                .transition(.opacity)
                        } else {
                            VStack(alignment: .leading, spacing: 20) {
                                openingComparison(outlines)
                                outlinePreview(outlines)
                            }
                            .transition(.opacity)
                        }
                    } else {
                        emptyState.transition(.opacity)
                    }
                }
                .frame(maxWidth: 970)
                .padding(.horizontal, 30)
                .padding(.vertical, 26)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: workspace.isGenerating) { _, isGenerating in
                if isGenerating { reader.scrollTo("workspace-top", anchor: .top) }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: workspace.isGenerating)
        .animation(openingChangeAnimation, value: workspace.selection)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var openingChangeAnimation: Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.20)
    }

    private var resultsHeader: some View {
        HStack(spacing: 16) {
            Group {
                if workspace.isGenerating {
                    Label {
                        Text("Finding your opening")
                    } icon: {
                        Image(systemName: "sparkles")
                            .font(.system(size: 21, weight: .medium))
                            .foregroundStyle(.secondary)
                            .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
                    }
                } else if workspace.outlines?.isExample == true {
                    Label("Tides example", systemImage: "water.waves")
                } else {
                    Text(workspace.outlines == nil ? "Choose an opening" : "Your outline")
                }
            }
            .font(.system(size: 28, weight: .semibold))
            .tracking(-0.5)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if workspace.isGenerating {
                Button("Cancel", action: workspace.cancelGeneration)
                    .controlSize(.regular)
                    .pointerStyle(.link)
            } else {
                if workspace.outlines != nil {
                    Toggle(isOn: $workspace.isComparing) {
                        Label("Compare", systemImage: "rectangle.split.2x1")
                    }
                    .toggleStyle(.button)
                    .labelStyle(.titleAndIcon)
                    .controlSize(.large)
                    .pointerStyle(.link)
                    .help("Compare two outlines side by side")
                }
                Button(action: workspace.generateOpenings) {
                    Label("Generate Openings", systemImage: "arrow.right")
                        .foregroundStyle(colorScheme == .dark ? .black : .white)
                }
                .buttonStyle(.borderedProminent)
                .tint(colorScheme == .dark ? .white : .black)
                .controlSize(.large)
                .pointerStyle(.link)
                .help("Generate Openings (⌘↩)")
            }
        }
        .frame(minHeight: 34)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Start with the facts you want to get across.")
                .font(.system(size: 24, weight: .semibold))
                .tracking(-0.4)
                .fixedSize(horizontal: false, vertical: true)
            Text("Compare three ways to begin, then copy your draft outline.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if workspace.canShowExample {
                Button(action: workspace.showExample) {
                    Label("Try the Tides Example", systemImage: "water.waves")
                }
                .pointerStyle(.link)
                .padding(.top, 6)
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardFill, in: .rect(cornerRadius: 14))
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
            OpeningComparisonLayout(spacing: 14) {
                comparisonOpening(outlines, style: left, title: "Left opening",
                                  selection: Binding(get: { workspace.selection }, set: workspace.choose))
                comparisonOpening(outlines, style: right, title: "Right opening",
                                  selection: Binding(get: { workspace.comparisonSelection }, set: workspace.chooseComparison))
            }
            OpeningComparisonLayout(spacing: 14) {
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
        VStack(alignment: .leading, spacing: compact ? 10 : 16) {
            HStack(spacing: 8) {
                Label("Story Beats", systemImage: "list.bullet.indent")
                    .font(.system(size: compact ? 14 : 16, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize()
                Spacer(minLength: 3)
                if let feedback = workspace.feedback, feedback.style == style {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.secondary)
                        .help(feedback.message)
                        .accessibilityHidden(true)
                }
                Button {
                    workspace.copyOutline(for: style)
                } label: {
                    Label(compact ? "Copy" : "Copy Outline", systemImage: "document.on.document")
                }
                .buttonStyle(.bordered)
                .disabled(!workspace.canCopy)
                .pointerStyle(workspace.canCopy ? .link : nil)
                .help(compact ? "Copy \(style.title) outline" : "Copy Outline (⇧⌘C)")
                .accessibilityLabel(compact ? "Copy \(style.title) outline" : "Copy Outline")

                Menu {
                    Button {
                        workspace.copyOpening(for: style)
                    } label: {
                        Label("Copy Opening", systemImage: "quote.opening")
                    }
                    Button {
                        workspace.saveOutline(for: style)
                    } label: {
                        Label("Save as Markdown…", systemImage: "arrow.down.document")
                    }
                } label: {
                    Label("More Outline Actions", systemImage: "ellipsis")
                        .labelStyle(.iconOnly)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .disabled(!workspace.canCopy)
                .pointerStyle(workspace.canCopy ? .link : nil)
            }
            .frame(minHeight: 26)
            .padding(.top, 1)

            let beats = outlines.beats(for: style)
            let order = beats.map(\.id)
            let sourceRows = beats.enumerated().sorted { $0.element.id < $1.element.id }
            StoryBeatOrderLayout(order: order) {
                ForEach(sourceRows, id: \.element.id) { index, beat in
                    OutlineBeatRow(index: index, beat: beat, compact: compact)
                        .zIndex(index == 0 ? 1 : 0)
                        .accessibilitySortPriority(Double(beats.count - index))
                }
            }
            .animation(openingChangeAnimation, value: order)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

struct OpeningComparisonLayout: Layout {
    var spacing: CGFloat = 8

    private func columns(for width: CGFloat, count: Int) -> Int {
        width >= 172 * CGFloat(count) + spacing * CGFloat(count - 1) ? max(1, count) : 1
    }

    private func columnWidth(_ width: CGFloat, columns: Int) -> CGFloat {
        (width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 640
        let columns = columns(for: width, count: subviews.count)
        let itemWidth = columnWidth(width, columns: columns)
        let itemProposal = ProposedViewSize(width: itemWidth, height: nil)
        let heights = subviews.map { $0.sizeThatFits(itemProposal).height }

        let height = columns == 1
            ? heights.reduce(0, +) + spacing * CGFloat(max(0, subviews.count - 1))
            : heights.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = columns(for: bounds.width, count: subviews.count)
        let itemWidth = columnWidth(bounds.width, columns: columns)
        var x = bounds.minX
        var y = bounds.minY

        for subview in subviews {
            let itemHeight = columns == 1
                ? subview.sizeThatFits(ProposedViewSize(width: itemWidth, height: nil)).height
                : bounds.height
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                          proposal: ProposedViewSize(width: itemWidth, height: itemHeight))
            if columns == 1 { y += itemHeight + spacing }
            else { x += itemWidth + spacing }
        }
    }
}

enum WorkspaceSurface {
    static func elevated(in scheme: ColorScheme) -> Color {
        switch scheme {
        case .dark:
            Color(nsColor: .windowBackgroundColor).mix(with: .white, by: 0.075)
        default:
            .white
        }
    }
}
