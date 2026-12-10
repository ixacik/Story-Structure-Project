import SwiftUI

struct BeatList: View {
    let beats: [StoryBeat]

    var body: some View {
        VStack(spacing: 7) {
            ForEach(Array(beats.enumerated()), id: \.element.id) { index, beat in
                OutlineBeatRow(index: index, beat: beat)
            }
        }
    }
}

struct OutlineBeatRow: View {
    let index: Int
    let beat: StoryBeat
    var loading = false
    var compact = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(alignment: .top, spacing: compact ? 8 : 11) {
            let ink = Color(nsColor: FactIdentity.ink(for: beat.id, dark: colorScheme == .dark))
            Text(FactIdentity.label(for: beat.id))
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(loading ? Color.secondary : ink)
                .frame(width: compact ? 23 : 28, height: compact ? 23 : 28)
                .background(loading ? Color.primary.opacity(0.07) :
                    Color(nsColor: FactIdentity.fill(for: beat.id, dark: colorScheme == .dark)), in: .circle)
                .accessibilityLabel("Beat \(index + 1), source fact \(FactIdentity.label(for: beat.id))")

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(beat.cue)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(compact ? 2 : 1)
                        .redacted(reason: loading ? .placeholder : [])
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        // Switch the marker to the new lead-in before its row moves.
                        .animation(nil) { $0.opacity(index == 0 ? 1 : 0) }
                        .accessibilityLabel("Leads from the opening")
                        .accessibilityHidden(index != 0)
                }
                Text(beat.fact)
                    .font(.system(size: 13))
                    .foregroundStyle(colorScheme == .dark ? Color.secondary : Color.primary.opacity(0.81))
                    .fixedSize(horizontal: false, vertical: true)
                    .redacted(reason: loading ? .placeholder : [])
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkspaceSurface.elevated(in: colorScheme)
            .mix(with: .primary, by: index == 0 ? 0.065 : 0.035),
                    in: .rect(cornerRadius: 8))
        .fixedSize(horizontal: false, vertical: true)
    }
}

enum WorkspaceSurface {
    static func elevated(in scheme: ColorScheme) -> Color {
        switch scheme {
        case .dark:
            Color(nsColor: .windowBackgroundColor).mix(with: .white, by: 0.075)
        default:
            .white
        }
    }
}
