import Foundation

struct RouteDraft: Codable {
    var hook: String
    var rationale: String
    var order: [Int]
}

struct RouteComparison: Codable {
    var question: RouteDraft
    var result: RouteDraft
    var misconception: RouteDraft
}

@main
struct Main {
    static func main() async throws {
        let result = RouteComparison(
            question: RouteDraft(hook: "Why does the beach look different a few hours later?",
                                 rationale: "Begin with a change we can see.", order: [1, 2, 3]),
            result: RouteDraft(hook: "At many coasts, high tide arrives twice in one lunar day.",
                               rationale: "Start with the frequency.", order: [3, 1, 2]),
            misconception: RouteDraft(hook: "Is the tide the same on every coast?",
                                      rationale: "Ask about local variation.", order: [2, 3, 1])
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        FileHandle.standardOutput.write(try encoder.encode(result))
    }
}
