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
    @State private var outlines: OutlineSet?
    @State private var selection: OpeningStyle = .question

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
                Button("Try the Tides Example") {
                    source = TidesExample.facts.joined(separator: "\n")
                    outlines = try? OutlineSet(facts: TidesExample.facts,
                                               response: TidesExample.response, isExample: true)
                    notice = ""
                }
                .disabled(busy)
                Text(notice)
            }
            if busy {
                GenerationSkeleton(facts: source.split(whereSeparator: \.isNewline).map(String.init))
            } else if let outlines {
                Picker("Opening", selection: $selection) {
                    ForEach(OpeningStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                Text(outlines[selection].hook).font(.title2)
                ScrollView {
                    BeatList(beats: outlines.beats(for: selection))
                }
                let hook = outlines[selection].hook
                HStack {
                    ShareLink("Share outline", item: outlines.clipboardText(for: selection, hook: hook))
                    ShareLink("Share Markdown", item: outlines.markdown(for: selection, hook: hook))
                }
            }
        }
        .padding()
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
                outlines = try OutlineSet(facts: facts, response: response)
            } catch {
                notice = error.localizedDescription
            }
        }
    }
}
