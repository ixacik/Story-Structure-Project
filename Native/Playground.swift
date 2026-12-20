import SwiftUI

struct PlaygroundApp: App {
    private let workspace = Workspace()

    var body: some Scene {
        Window("Story Structure Playground", id: "playground") {
            PlaygroundView(workspace: workspace)
                .frame(minWidth: 1020, minHeight: 560)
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
                        .disabled(workspace.showsDog)
                }

                Button("Copy Outline", action: workspace.copyOutline)
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                    .disabled(!workspace.canCopy || workspace.isComparing)

                Button("Copy Opening", action: workspace.copyOpening)
                    .keyboardShortcut("c", modifiers: [.command, .option])
                    .disabled(!workspace.canCopy || workspace.isComparing)

                Button("Save Outline as Markdown…", action: workspace.saveOutline)
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                    .disabled(!workspace.canCopy || workspace.isComparing)

                Divider()

                Toggle("Compare All Outlines", isOn: Binding(
                    get: { workspace.isComparing },
                    set: { workspace.isComparing = $0 }
                ))
                .disabled(!workspace.canChooseOpening)

                ForEach(OpeningStyle.allCases) { style in
                    Button(style.title) { workspace.choose(style) }
                        .keyboardShortcut(KeyEquivalent(Character(style.shortcut)))
                        .disabled(!workspace.canChooseOpening)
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
    @AppStorage("SourceNotesWidth") private var sidebarWidth = 440.0
    @GestureState private var sidebarDrag: CGFloat = 0
    private static let dogPhoto = Bundle.main.url(forResource: "Fah", withExtension: "png")
        .flatMap { NSImage(contentsOf: $0) }

    var body: some View {
        GeometryReader { geometry in
            let windowWidth = geometry.size.width
            let width = clampedSidebarWidth(sidebarWidth, in: windowWidth)
            let visibleWidth = clampedSidebarWidth(width + sidebarDrag, in: windowWidth)
            HStack(spacing: 0) {
                sourcePane
                    .frame(width: visibleWidth)
                    .frame(width: workspace.isComparing ? 0 : visibleWidth, alignment: .trailing)
                    .clipped()
                    .disabled(workspace.isComparing)
                    .allowsHitTesting(!workspace.isComparing)
                    .accessibilityHidden(workspace.isComparing)

                sidebarDivider(width: width, windowWidth: windowWidth)
                    .frame(width: workspace.isComparing ? 0 : 1)
                    .opacity(workspace.isComparing ? 0 : 1)
                    .zIndex(1)

                resultsPane(draftWidth: min(970, max(0, windowWidth - visibleWidth - 61)),
                            compareWidth: min(1240, max(0, windowWidth - 60)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }
            .animation(reduceMotion ? nil : .timingCurve(0.24, 0.73, 0.28, 1, duration: 0.31),
                       value: workspace.isComparing)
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

    private func clampedSidebarWidth(_ width: CGFloat, in windowWidth: CGFloat) -> CGFloat {
        min(max(398, min(540, windowWidth - 501)), max(398, width))
    }

    private func sidebarDivider(width: CGFloat, windowWidth: CGFloat) -> some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor))
            .overlay {
                Color.clear
                    .frame(width: 11)
                    .contentShape(.rect)
                    .pointerStyle(.columnResize(directions: .all))
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .updating($sidebarDrag) { value, drag, _ in drag = value.translation.width }
                            .onEnded { value in
                                sidebarWidth = clampedSidebarWidth(width + value.translation.width, in: windowWidth)
                            }
                    )
            }
            .allowsHitTesting(!workspace.isComparing)
            .accessibilityHidden(workspace.isComparing)
            .accessibilityLabel("Source Notes width")
            .accessibilityValue("\(Int(width)) points")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: sidebarWidth = clampedSidebarWidth(width + 20, in: windowWidth)
                case .decrement: sidebarWidth = clampedSidebarWidth(width - 20, in: windowWidth)
                @unknown default: break
                }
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
                    workspaceNotice(notice)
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

    @ViewBuilder private func resultsPane(draftWidth: CGFloat, compareWidth: CGFloat) -> some View {
        if workspace.showsDog, let photo = Self.dogPhoto {
            GeometryReader { geometry in
                let fillWidth = geometry.size.height * photo.size.width / photo.size.height
                // In a tall pane, keep the nose and eyes in the crop.
                let horizontalOffset = max(0, (fillWidth - geometry.size.width) / 2 - fillWidth * 0.18)
                Image(nsImage: photo)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .offset(x: horizontalOffset)
                    .clipShape(.rect(cornerRadius: 22))
                    .accessibilityLabel("Dog with its eyes closed in a sunny field")
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 26)
            .background(Color(nsColor: .windowBackgroundColor))
        } else {
            outlineResultsPane(draftWidth: draftWidth, compareWidth: compareWidth)
        }
    }

    private func outlineResultsPane(draftWidth: CGFloat, compareWidth: CGFloat) -> some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    resultsHeader.id("workspace-top")

                    if workspace.isComparing, let notice = workspace.notice {
                        workspaceNotice(notice)
                    }

                    if workspace.isGenerating {
                        GenerationSkeleton(facts: workspace.facts, comparing: workspace.isComparing)
                            .transition(.opacity)
                    } else if let outlines = workspace.outlines {
                        OutlineModeLayout {
                            if workspace.isComparing {
                                sideBySide(outlines)
                                    .frame(width: compareWidth)
                                    .transition(modeTransition(offset: 12))
                            } else {
                                VStack(alignment: .leading, spacing: 20) {
                                    openingComparison(outlines)
                                    outlinePreview(outlines)
                                }
                                .frame(width: draftWidth)
                                .transition(modeTransition(offset: -12))
                                .animation(openingChangeAnimation, value: workspace.selection)
                            }
                        }
                        .animation(reduceMotion ? .easeOut(duration: 0.16) : nil,
                                   value: workspace.isComparing && reduceMotion)
                    } else {
                        emptyState.transition(.opacity)
                    }
                }
                .frame(maxWidth: workspace.isComparing ? 1240 : 970)
                .padding(.horizontal, 30)
                .padding(.vertical, 26)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: workspace.isGenerating) { _, isGenerating in
                if isGenerating { reader.scrollTo("workspace-top", anchor: .top) }
            }
            .onChange(of: workspace.isComparing) { _, _ in
                reader.scrollTo("workspace-top", anchor: .top)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: workspace.isGenerating)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func modeTransition(offset: CGFloat) -> AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .offset(x: offset).combined(with: .opacity)
                .animation(.easeOut(duration: 0.24).delay(0.055)),
            removal: .opacity.animation(.easeOut(duration: 0.10))
        )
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
            .lineLimit(1)
            .minimumScaleFactor(0.73)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if workspace.isGenerating {
                Button("Cancel", action: workspace.cancelGeneration)
                    .controlSize(.regular)
                    .pointerStyle(.link)
            } else {
                if workspace.outlines != nil {
                    Toggle(isOn: $workspace.isComparing) {
                        Label("Compare", systemImage: "rectangle.split.3x1")
                    }
                    .toggleStyle(.button)
                    .labelStyle(.titleAndIcon)
                    .controlSize(.large)
                    .pointerStyle(.link)
                    .help(workspace.isComparing ? "Return to a single outline and Source Notes" :
                        "Compare all three outlines side by side")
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
        OpeningComparisonLayout {
            ForEach(OpeningStyle.allCases) { style in
                openingOption(style, outlines: outlines)
            }
        }
        .padding(10)
        .background { OpeningColorBackdrop() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Compare openings")
    }

    private func openingOption(_ style: OpeningStyle, outlines: OutlineSet) -> some View {
        let selected = workspace.selection == style
        let firstID = outlines[style].factOrder.first ?? 1
        let firstFact = outlines.facts[firstID - 1]
        let factLabel = FactIdentity.label(for: firstID)
        return Button {
            workspace.choose(style)
        } label: {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 7) {
                    Image(systemName: style.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 14)
                        .accessibilityHidden(true)
                    Text(style.cardTitle)
                        .font(.callout.weight(.medium))
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                }
                .frame(height: 17)
                .foregroundStyle(selected ? .primary : .secondary)

                Text(outlines[style].hook)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: 9, weight: .medium))
                        .accessibilityHidden(true)
                    Text(factLabel)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .fixedSize()
                    Text(firstFact)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .font(.system(size: 11))
                .foregroundStyle(colorScheme == .dark ? Color.secondary : Color.primary.opacity(0.79))
            }
            .padding(15)
            .frame(maxWidth: .infinity, minHeight: 156, maxHeight: .infinity, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.thinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(.white.opacity(colorScheme == .dark ? 0.10 : 0.21))
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.primary.opacity(0.13))
                    .allowsHitTesting(false)
            }
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color.primary.opacity(0.72), lineWidth: 1.15)
                        .matchedGeometryEffect(id: "opening-ring", in: openingSelection)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .accessibilityLabel("\(style.title). \(outlines[style].hook) First fact \(factLabel): \(firstFact)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help("\(style.title) (⌘\(style.shortcut))\n\(outlines[style].hook)\nFirst fact \(factLabel): \(firstFact)")
    }

    private func outlinePreview(_ outlines: OutlineSet) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            outlineNotice(outlines)
            let style = workspace.selection
            DraftOpeningPanel(style: style) {
                openingLine(outlines[style].hook, style: style, fontSize: 29)
            }
            storyBeats(outlines, style: style)
        }
        .padding(19)
        .background(cardFill, in: .rect(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14).strokeBorder(cardStroke).allowsHitTesting(false)
        }
    }

    private func sideBySide(_ outlines: OutlineSet) -> some View {
        let beats = OpeningStyle.allCases.map { outlines.beats(for: $0) }
        return VStack(alignment: .leading, spacing: 12) {
            outlineNotice(outlines, comparing: true)
            OutlineComparisonBoard(beatCount: outlines.facts.count) { style in
                ComparisonOpeningCard(style: style) {
                    openingLine(outlines[style].hook, style: style, fontSize: 19)
                }
            } actions: { style in
                outlineActions(style: style, compact: true)
            } beat: { style, index in
                OutlineBeatRow(index: index, beat: beats[style.rawValue][index], compact: true)
            }
        }
    }

    private func workspaceNotice(_ notice: String) -> some View {
        Label(notice, systemImage: "exclamationmark.circle")
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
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

    @ViewBuilder private func outlineNotice(_ outlines: OutlineSet, comparing: Bool = false) -> some View {
        if workspace.hasChanges {
            Label(comparing ? "Facts changed. Generate openings to update these outlines." :
                "Facts changed. Generate openings to update this outline.", systemImage: "arrow.clockwise")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else if outlines.hasOverlap {
            Text("Some openings lead into the same first fact.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func outlineActions(style: OpeningStyle, compact: Bool) -> some View {
        HStack(spacing: 8) {
            let feedback = workspace.feedback
            Button {
                workspace.copyOutline(for: style)
            } label: {
                Label(compact ? "Copy" : "Copy Outline",
                      systemImage: feedback?.style == style ? "checkmark" : "document.on.document")
            }
            .buttonStyle(.bordered)
            .disabled(!workspace.canCopy)
            .pointerStyle(workspace.canCopy ? .link : nil)
            .help(feedback?.style == style ? feedback?.message ?? "" :
                compact ? "Copy \(style.title) outline" : "Copy Outline (⇧⌘C)")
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
                Label(compact ? "\(style.title) outline actions" : "More Outline Actions", systemImage: "ellipsis")
                    .labelStyle(.iconOnly)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .disabled(!workspace.canCopy)
            .pointerStyle(workspace.canCopy ? .link : nil)
        }
        .fixedSize()
    }

    private func storyBeats(_ outlines: OutlineSet, style: OpeningStyle) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            StoryBeatHeader {
                outlineActions(style: style, compact: false)
            }

            let beats = outlines.beats(for: style)
            let order = beats.map(\.id)
            let sourceRows = beats.enumerated().sorted { $0.element.id < $1.element.id }
            StoryBeatOrderLayout(order: order) {
                ForEach(sourceRows, id: \.element.id) { index, beat in
                    OutlineBeatRow(index: index, beat: beat)
                        .zIndex(index == 0 ? 1 : 0)
                        .accessibilitySortPriority(Double(beats.count - index))
                }
            }
            .animation(openingChangeAnimation, value: order)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// Measure each mode at its final width so text doesn't wrap and unwrap
// while the editor divider moves across the results pane.
private struct OutlineModeLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return CGSize(width: proposal.width ?? sizes.map(\.width).max() ?? 0,
                      height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.maxX, y: bounds.minY), anchor: .topTrailing,
                          proposal: .unspecified)
        }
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

struct GeneratedColorWash: View {
    @Environment(\.colorScheme) private var colorScheme

    private static let grain: NSImage? = Bundle.main.url(forResource: "Grain", withExtension: "png")
        .flatMap { NSImage(contentsOf: $0) }

    var body: some View {
        let dark = colorScheme == .dark
        ZStack {
            if dark {
                LinearGradient(colors: [
                    Color(red: 0.71, green: 0.37, blue: 0.93),
                    Color(red: 0.37, green: 0.58, blue: 0.98),
                    Color(red: 0.32, green: 0.79, blue: 0.84)
                ], startPoint: UnitPoint(x: 0.12, y: 0), endPoint: UnitPoint(x: 0.87, y: 1))
                RadialGradient(colors: [Color(red: 1.0, green: 0.48, blue: 0.57), .clear],
                               center: UnitPoint(x: 0.08, y: 0.9), startRadius: 8, endRadius: 230)
                RadialGradient(colors: [Color(red: 1.0, green: 0.75, blue: 0.46), .clear],
                               center: UnitPoint(x: 0.92, y: 0.12), startRadius: 4, endRadius: 170)
            } else {
                LinearGradient(colors: FactIdentity.lightWash.map { Color(nsColor: $0) },
                               startPoint: .leading, endPoint: .trailing)
            }
        }
        .padding(-18)
        .blur(radius: 17)
        .saturation(dark ? 0.82 : 1)
        .opacity(dark ? 0.48 : 0.77)
        .overlay {
            if let grain = Self.grain {
                Image(nsImage: grain)
                    .resizable()
                    .interpolation(.none)
                    .blendMode(.softLight)
                    .opacity(colorScheme == .dark ? 0.23 : 0.33)
            }
        }
        .drawingGroup()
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
