import Foundation
@main struct VerifyOutline {
    static func main() throws {
        let sample = try OutlineSet(facts: TidesExample.facts, response: TidesExample.response, isExample: true)
        let beats = sample.beats(for: .misconception)
        precondition(beats.map(\.id) == [2,3,5,1,4])
        precondition(beats.map(\.fact) == beats.map { TidesExample.facts[$0.id - 1] })
        let text = sample.clipboardText(for: .misconception, hook: "A revised opening")
        precondition(text.hasPrefix("Opening\nA revised opening\n\nStory beats\n1. Start with the familiar answer"))
        let markdown = sample.markdown(for: .misconception, hook: "What about *its* effect?")
        precondition(markdown.hasPrefix("# Opening\n\nWhat about \\*its\\* effect?\n\n## Story Beats"))
        precondition(markdown.contains("1. **Start with the familiar answer**"))
        print("Beat order, original facts, clipboard text, and Markdown escaping passed")
    }
}
