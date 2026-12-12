import SwiftUI

struct GenerationSkeleton: View {
    let facts: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ProgressView("Ordering facts…")
            HStack {
                ForEach(OpeningStyle.allCases) { style in
                    Label(style.cardTitle, systemImage: style.symbol)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(.regularMaterial, in: .rect(cornerRadius: 8))
                }
            }
            ScrollView {
                VStack(spacing: 7) {
                    ForEach(facts.indices, id: \.self) { index in
                        OutlineBeatRow(index: index,
                                       beat: StoryBeat(id: index + 1, cue: "Outline detail", fact: facts[index]),
                                       loading: true)
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}
