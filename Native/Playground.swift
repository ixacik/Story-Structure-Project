import SwiftUI

@main
struct PlaygroundApp: App {
    var body: some Scene {
        WindowGroup {
            PlaygroundView()
                .frame(minWidth: 760, minHeight: 540)
        }
    }
}

private struct PlaygroundView: View {
    @State private var vimEnabled = false
    @State private var mode: VimMode = .normal
    @State private var source = ""
    @State private var busy = false
    @State private var notice = ""
    @State private var input: [String] = []
    @State private var result: RouteComparison?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                Text("Source notes")
                    .font(.headline)
                HStack {
                    Toggle("Vim", isOn: $vimEnabled)
                    if vimEnabled { Text(mode.label) }
                }
                SourceEditor(text: $source, vimEnabled: vimEnabled, mode: $mode)
                    .frame(minHeight: 110)
            }

            HStack {
                Button("Generate openings", action: request)
                    .disabled(busy)
                if busy { ProgressView() }
                Text(notice)
            }
            if let result {
                ScrollView {
                    HStack(alignment: .top, spacing: 20) {
                        column("Question", result.question)
                        column("Result", result.result)
                        column("Misconception", result.misconception)
                    }
                }
            }
        }
        .padding()
    }

    private func column(_ title: String, _ route: RouteDraft) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            Text(route.hook)
            ForEach(Array(route.order.enumerated()), id: \.offset) { index, id in
                if (1...input.count).contains(id) {
                    if let cues = route.beats, cues.indices.contains(index) {
                        Text(cues[index]).font(.caption)
                    }
                    Text(input[id - 1])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func request() {
        let facts = source.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard (3...8).contains(facts.count), facts.allSatisfy({ $0.count <= 240 }) else {
            notice = "Enter 3 to 8 facts, each up to 240 characters."
            return
        }
        notice = ""
        busy = true
        Task {
            defer { busy = false }
            do {
                let response = try await generate(facts)
                result = response
                input = facts
            } catch {
                notice = error.localizedDescription
            }
        }
    }
}
