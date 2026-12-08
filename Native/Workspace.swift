import AppKit
import Observation
import UniformTypeIdentifiers

@MainActor
@Observable
final class Workspace {
    private static let draftKey = "SourceFactsDraft"

    var source = UserDefaults.standard.string(forKey: draftKey) ?? "" {
        didSet {
            UserDefaults.standard.set(source, forKey: Self.draftKey)
            notice = nil
            feedback = nil
        }
    }

    private(set) var outlines: OutlineSet?
    private(set) var selection: OpeningStyle = .question
    private(set) var comparisonSelection: OpeningStyle = .result
    var isComparing = false {
        didSet { feedback = nil }
    }
    private(set) var notice: String?
    private(set) var feedback: OutlineFeedback?
    var vimEnabled = UserDefaults.standard.bool(forKey: "VimMode") {
        didSet {
            UserDefaults.standard.set(vimEnabled, forKey: "VimMode")
            vimMode = vimEnabled ? .normal : .insert
        }
    }
    var vimMode: VimMode = .normal
    private(set) var copyCount = 0

    @ObservationIgnored private var request: Task<Void, Never>?
    private var requestID: UUID?

    var facts: [String] {
        source.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var isGenerating: Bool { requestID != nil }
    var hasChanges: Bool { outlines.map { $0.facts != facts } ?? false }
    var canCopy: Bool { outlines != nil && !hasChanges && !isGenerating }
    var canShowExample: Bool { !isGenerating && (facts.isEmpty || facts == TidesExample.facts) }

    func showExample() {
        guard canShowExample,
              let example = try? OutlineSet(facts: TidesExample.facts, response: TidesExample.response, isExample: true)
        else { return }

        source = TidesExample.facts.joined(separator: "\n\n")
        outlines = example
        selection = .question
        comparisonSelection = .result
    }

    func choose(_ style: OpeningStyle) {
        guard outlines != nil, !isGenerating else { return }
        if style == comparisonSelection { comparisonSelection = selection }
        selection = style
        feedback = nil
    }

    func chooseComparison(_ style: OpeningStyle) {
        guard outlines != nil, !isGenerating else { return }
        if style == selection { selection = comparisonSelection }
        comparisonSelection = style
        feedback = nil
    }

    func generateOpenings() {
        guard !isGenerating else { return }
        let input = facts
        guard (3...8).contains(input.count) else {
            notice = "Enter 3 to 8 facts, one per line."
            return
        }
        if let index = input.firstIndex(where: { $0.count > 240 }) {
            notice = "Shorten fact \(index + 1) to 240 characters or fewer."
            return
        }

        let id = UUID()
        requestID = id
        notice = nil
        feedback = nil
        request = Task {
            defer {
                if requestID == id { finishRequest() }
            }
            do {
                let response = try await generate(input)
                guard requestID == id else { return }
                guard input == facts else {
                    notice = "Facts changed during generation. Generate again to use the new text."
                    return
                }
                let generated = try OutlineSet(facts: input, response: response)
                selection = .question
                comparisonSelection = .result
                outlines = generated
            } catch {
                guard requestID == id else { return }
                notice = error is PlaygroundError
                    ? "The on-device model is unavailable. Check Apple Intelligence in System Settings."
                    : "Couldn’t generate openings. Try again."
            }
        }
    }

    func cancelGeneration() {
        request?.cancel()
        finishRequest()
    }

    func copyOutline() { copyOutline(for: selection) }

    func copyOutline(for style: OpeningStyle) {
        guard canCopy, let outlines else { return }
        let text = outlines.clipboardText(for: style, hook: outlines[style].hook)
        copy(text, feedback: "Outline copied", for: style)
    }

    func copyOpening() { copyOpening(for: selection) }

    func copyOpening(for style: OpeningStyle) {
        guard canCopy, let outlines else { return }
        copy(outlines[style].hook, feedback: "Opening copied", for: style)
    }

    func saveOutline() { saveOutline(for: selection) }

    func saveOutline(for style: OpeningStyle) {
        guard canCopy, let outlines, let window = NSApp.keyWindow else { return }
        let text = outlines.markdown(for: style, hook: outlines[style].hook)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.nameFieldStringValue = "Story Outline.md"
        panel.prompt = "Save Outline"
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try text.write(to: url, atomically: true, encoding: .utf8)
                self.showFeedback("Outline saved", for: style)
            } catch {
                self.notice = "Couldn’t save the outline. Choose another location and try again."
            }
        }
    }

    func clearCopyFeedback() { feedback = nil }

    private func copy(_ text: String, feedback: String, for style: OpeningStyle) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if pasteboard.setString(text, forType: .string) { showFeedback(feedback, for: style) }
    }

    private func showFeedback(_ message: String, for style: OpeningStyle) {
        feedback = OutlineFeedback(message: message, style: style)
        copyCount += 1
        AccessibilityNotification.Announcement(message).post()
    }

    private func finishRequest() {
        requestID = nil
        request = nil
    }
}


struct OutlineFeedback {
    let message: String
    let style: OpeningStyle
}
