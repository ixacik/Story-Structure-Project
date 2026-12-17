import SwiftUI

struct GenerationSkeleton: View {
    let facts: [String]
    let comparing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if reduceMotion {
            placeholderContent(phase: nil)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60)) { context in
                let phase = context.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: 2.8) / 2.8
                placeholderContent(phase: phase)
            }
        }
    }

    @ViewBuilder private func placeholderContent(phase: Double?) -> some View {
        Group {
            if comparing {
                comparisonPlaceholder(phase: phase)
            } else {
                singleOutlinePlaceholder(phase: phase)
            }
        }
        .accessibilityHidden(true)
    }

    private func comparisonPlaceholder(phase: Double?) -> some View {
        OutlineComparisonBoard(beatCount: facts.count) { style in
            ComparisonOpeningCard(style: style, loading: true) {
                VStack(alignment: .leading, spacing: 11) {
                    shimmer(height: 9, phase: phase)
                    shimmer(height: 9, phase: phase, maxWidth: style == .result ? 155 : 188)
                }
                .padding(.top, 4)
            }
        } actions: { _ in
            placeholderActions(compact: true)
        } beat: { _, index in
            placeholderBeat(index, compact: true)
        }
    }

    private func singleOutlinePlaceholder(phase: Double?) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            OpeningComparisonLayout {
                ForEach(OpeningStyle.allCases) { style in
                    openingCard(style, phase: phase)
                }
            }
            .padding(10)
            .background(Color.primary.opacity(0.04), in: .rect(cornerRadius: 22))

            VStack(alignment: .leading, spacing: 16) {
                DraftOpeningPanel(style: nil) {
                    shimmer(height: 13, phase: phase, maxWidth: 456)
                        .frame(height: 35, alignment: .center)
                }

                StoryBeatHeader {
                    placeholderActions(compact: false)
                }

                VStack(spacing: 7) {
                    ForEach(facts.indices, id: \.self) { index in
                        placeholderBeat(index, compact: false)
                    }
                }
            }
            .padding(19)
            .background(cardFill, in: .rect(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14).strokeBorder(cardStroke)
            }
        }
    }

    private func placeholderActions(compact: Bool) -> some View {
        HStack(spacing: 8) {
            Button { } label: {
                Label(compact ? "Copy" : "Copy Outline", systemImage: "document.on.document")
            }
            .buttonStyle(.bordered)
            Image(systemName: "ellipsis")
                .frame(width: 14)
                .foregroundStyle(.tertiary)
        }
        .disabled(true)
    }

    private func placeholderBeat(_ index: Int, compact: Bool) -> some View {
        OutlineBeatRow(index: index, beat: StoryBeat(id: index + 1, cue: "Outline detail", fact: facts[index]),
                       loading: true, compact: compact)
    }

    private func openingCard(_ style: OpeningStyle, phase: Double?) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 7) {
                Image(systemName: style.symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 14, height: 17)
                    .symbolEffect(.pulse, options: .repeating.speed(0.60 + Double(style.rawValue) * 0.14),
                                  isActive: !reduceMotion)
                Text(style.cardTitle)
                    .font(.callout.weight(.medium))
            }
            .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 9) {
                shimmer(height: 8, phase: phase)
                shimmer(height: 8, phase: phase, maxWidth: style == .result ? 94 : 121)
                shimmer(height: 8, phase: phase, maxWidth: style == .question ? 88 : 63)
            }
            .padding(.top, 3)

            Spacer(minLength: 0)
            HStack(spacing: 7) {
                Image(systemName: "arrow.turn.down.right")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                shimmer(height: 6, phase: phase, maxWidth: 105)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: 156, maxHeight: .infinity, alignment: .topLeading)
        .background(cardFill, in: .rect(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16).strokeBorder(cardStroke)
        }
    }

    private var cardFill: Color { WorkspaceSurface.elevated(in: colorScheme) }
    private var cardStroke: Color { Color(nsColor: .separatorColor).opacity(0.65) }

    private func shimmer(height: CGFloat, phase: Double?, maxWidth: CGFloat = .infinity) -> some View {
        Capsule().fill(Color.primary.opacity(0.075))
            .overlay {
                if let phase {
                    let center = phase * 1.7 - 0.35
                    Capsule().fill(LinearGradient(
                        colors: [.clear, Color.primary.opacity(0.13), .clear],
                        startPoint: UnitPoint(x: center - 0.34, y: 0.5),
                        endPoint: UnitPoint(x: center + 0.34, y: 0.5)
                    ))
                }
            }
            .frame(maxWidth: maxWidth)
            .frame(height: height)
    }
}
