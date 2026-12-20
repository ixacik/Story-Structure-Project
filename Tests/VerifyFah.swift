import Foundation

@main
struct VerifyFah {
    @MainActor static func main() {
        let defaults = UserDefaults.standard
        let draft = defaults.object(forKey: "SourceFactsDraft")
        defer { defaults.set(draft, forKey: "SourceFactsDraft") }
        let workspace = Workspace()

        workspace.source = ""
        workspace.showExample()
        precondition(workspace.canChooseOpening && workspace.canCopy)
        let example = workspace.source

        for note in ["fah", " fah\n"] {
            workspace.source = note
            precondition(workspace.showsDog && !workspace.canChooseOpening && !workspace.canCopy)
            workspace.generateOpenings()
            precondition(!workspace.isGenerating && workspace.notice == nil)
        }
        for note in ["", "fa", "fah!", "FAH", "fah\nAnother fact.", "what the dog doin"] {
            workspace.source = note
            precondition(!workspace.showsDog)
        }

        workspace.source = example
        precondition(workspace.canChooseOpening && workspace.canCopy)
        print("Exact whole-note trigger, generation guard, and outline recovery passed.")
    }
}
