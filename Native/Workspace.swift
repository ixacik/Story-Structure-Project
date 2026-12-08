import AppKit
import Observation

@MainActor
@Observable
final class Workspace {
    private static let draftKey = "SourceFactsDraft"

    var source = UserDefaults.standard.string(forKey: draftKey) ?? "" {
        didSet {
            UserDefaults.standard.set(source, forKey: Self.draftKey)
            notice = nil
        }
    }

    private(set) var outlines: OutlineSet?
    private(set) var selection: OpeningStyle = .question
    private(set) var notice: String?
    var vimEnabled = UserDefaults.standard.bool(forKey: "VimMode") {
        didSet {
            UserDefaults.standard.set(vimEnabled, forKey: "VimMode")
            vimMode = vimEnabled ? .normal : .insert
        }
    }
    var vimMode: VimMode = .normal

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
    }

    func choose(_ style: OpeningStyle) {
        guard outlines != nil, !isGenerating else { return }
        selection = style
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

    private func finishRequest() {
        requestID = nil
        request = nil
    }
}
