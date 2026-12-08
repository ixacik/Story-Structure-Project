import Foundation

@main
struct VerifySideBySide {
    @MainActor static func main() throws {
        let workspace = Workspace()
        workspace.source = ""
        workspace.showExample()
        precondition(workspace.selection == .question && workspace.comparisonSelection == .result)
        workspace.isComparing = true
        workspace.chooseComparison(.misconception)
        precondition(workspace.selection == .question && workspace.comparisonSelection == .misconception)
        workspace.choose(.misconception)
        precondition(workspace.selection == .misconception && workspace.comparisonSelection == .question)
        workspace.chooseComparison(.misconception)
        precondition(workspace.selection == .question && workspace.comparisonSelection == .misconception)
        workspace.isComparing = false
        precondition(workspace.selection == .question && workspace.comparisonSelection == .misconception)
        let outlines = try require(workspace.outlines)
        let right = workspace.comparisonSelection
        let text = outlines.clipboardText(for: right, hook: outlines[right].hook)
        precondition(text.contains("Does the Moon explain everything"))
        precondition(outlines.beats(for: right).map(\.id) == [2,3,5,1,4])
        workspace.source += "\nTest change"
        precondition(!workspace.canCopy)
        print("Independent selection, swapping, standard-mode return, and per-outline export data passed")
    }

    static func require<T>(_ value: T?) throws -> T {
        if let value { return value }
        throw CocoaError(.fileReadUnknown)
    }
}
