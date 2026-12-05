import Foundation

enum OpeningStyle: Int, CaseIterable, Identifiable {
    case question, result, misconception

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .question: "Question first"
        case .result: "Result first"
        case .misconception: "Misconception first"
        }
    }

    var cardTitle: String {
        switch self {
        case .question: "Question"
        case .result: "Result"
        case .misconception: "Misconception"
        }
    }

    var symbol: String {
        switch self {
        case .question: "questionmark"
        case .result: "arrow.up.right"
        case .misconception: "arrow.uturn.backward"
        }
    }

    var shortcut: String { String(rawValue + 1) }
}

struct Opening {
    let hook: String
    let factOrder: [Int]
    let cues: [Int: String]
}

struct OutlineSet {
    let facts: [String]
    let openings: [Opening]
    let isExample: Bool
    let hasOverlap: Bool

    init(facts: [String], response: RouteComparison, isExample: Bool = false) throws {
        self.facts = facts
        self.isExample = isExample

        let validNumbers = 1...facts.count
        openings = try [response.question, response.result, response.misconception].map { route in
            let hook = route.hook.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !hook.isEmpty else { throw OutlineError.emptyOpening }

            var seen = Set<Int>()
            var order = route.order.filter { validNumbers.contains($0) && seen.insert($0).inserted }
            order.append(contentsOf: validNumbers.filter { !seen.contains($0) })
            var cues: [Int: String] = [:]
            for (id, cue) in zip(route.order, route.beats ?? []) where validNumbers.contains(id) && cues[id] == nil {
                let plainCue = cue.split(whereSeparator: \.isWhitespace).prefix(8).joined(separator: " ")
                if !plainCue.isEmpty { cues[id] = plainCue }
            }
            return Opening(hook: hook, factOrder: order, cues: cues)
        }
        let firstFacts = Set(openings.compactMap { $0.factOrder.first })
        hasOverlap = firstFacts.count < openings.count
    }

    subscript(style: OpeningStyle) -> Opening { openings[style.rawValue] }

    func beats(for style: OpeningStyle) -> [StoryBeat] {
        let opening = self[style]
        return opening.factOrder.enumerated().map { index, id in
            let fallback = index == 0 ? "Lead into the story" : "Continue the explanation"
            return StoryBeat(id: id, cue: opening.cues[id] ?? fallback, fact: facts[id - 1])
        }
    }

    func clipboardText(for style: OpeningStyle, hook: String) -> String {
        let lines = beats(for: style).enumerated().map {
            "\($0.offset + 1). \($0.element.cue)\n   \($0.element.fact)"
        }
        return "Opening\n\(hook)\n\nStory beats\n" + lines.joined(separator: "\n\n")
    }

    func markdown(for style: OpeningStyle, hook: String) -> String {
        let lines = beats(for: style).enumerated().map {
            "\($0.offset + 1). **\(escapeMarkdown($0.element.cue))**\n\n   \(escapeMarkdown($0.element.fact))"
        }
        return "# Opening\n\n\(escapeMarkdown(hook))\n\n## Story Beats\n\n" + lines.joined(separator: "\n\n") + "\n"
    }

    private func escapeMarkdown(_ text: String) -> String {
        let syntax = CharacterSet(charactersIn: "\\`*_{}[]<>()#+-.!|")
        return text.unicodeScalars.map { scalar in
            (syntax.contains(scalar) ? String(UnicodeScalar(UInt8(92))) : "") + String(scalar)
        }.joined()
    }
}

struct StoryBeat: Identifiable {
    let id: Int
    let cue: String
    let fact: String
}

enum OutlineError: Error {
    case emptyOpening
}

enum TidesExample {
    static let facts = [
        "Tides are the regular rise and fall of sea level at a coast.",
        "The Moon's gravity is the main influence on ocean tides.",
        "The Sun's gravity also affects the tides.",
        "At many coasts, the water reaches high tide twice in a lunar day.",
        "Coastlines and seafloor features can change the local tide pattern."
    ]

    static let response = RouteComparison(
        question: RouteDraft(
            hook: "Why can the sea look so different when you return to the same beach?",
            rationale: "A familiar observation gives the viewer a reason to follow the explanation.",
            order: [1, 2, 3, 4, 5],
            beats: ["Set the scene", "Introduce the main cause", "Bring in the Sun",
                    "Show the daily rhythm", "Return to the coast"]
        ),
        result: RouteDraft(
            hook: "At many coasts, high tide arrives twice in one lunar day.",
            rationale: "The surprising frequency comes first, then the outline explains what shapes the pattern.",
            order: [4, 1, 2, 3, 5],
            beats: ["Lead with the pattern", "Define the phenomenon", "Explain the main influence",
                    "Add the second influence", "Ground it in place"]
        ),
        misconception: RouteDraft(
            hook: "Does the Moon explain everything about the tides at your beach?",
            rationale: "The outline starts with the Moon, then shows what else changes local tides.",
            order: [2, 3, 5, 1, 4],
            beats: ["Start with the familiar answer", "Add the overlooked influence", "Bring in the coastline",
                    "Name what the viewer sees", "End on the daily rhythm"]
        )
    )
}
