import Foundation

@main
struct VerifyThreeOutlineCompare {
    @MainActor static func main() {
        let suite = "student.storystructure.playground.compare-check"
        UserDefaults.standard.addSuite(named: suite)
        let defaults = UserDefaults.standard
        let draft = defaults.object(forKey: "SourceFactsDraft")
        defer {
            defaults.set(draft, forKey: "SourceFactsDraft")
            defaults.removeSuite(named: suite)
        }
        let workspace = Workspace()
        workspace.source = ""
        workspace.showExample()
        guard let outlines = workspace.outlines else { fatalError("Missing example") }
        workspace.choose(.result)
        workspace.isComparing = true
        precondition(workspace.isComparing && workspace.selection == .result)
        let styles = OpeningStyle.allCases
        let orders = styles.map { outlines.beats(for: $0).map(\.id) }
        precondition(orders == [[1,2,3,4,5], [4,1,2,3,5], [2,3,5,1,4]])
        for style in styles {
            let opening = outlines[style].hook
            precondition(outlines.clipboardText(for: style, hook: opening).contains(opening))
            for beat in outlines.beats(for: style) {
                precondition(beat.fact == outlines.facts[beat.id - 1])
            }
        }
        workspace.isComparing = false
        precondition(workspace.selection == .result)
        workspace.isComparing = true
        workspace.choose(.misconception)
        precondition(!workspace.isComparing && workspace.selection == .misconception)
        workspace.isComparing = true
        workspace.source += "\nTest change"
        precondition(!workspace.canCopy)
        print("Three distinct orders and exports, stable source fact IDs, stale input, and return to single view passed.")
    }
}
