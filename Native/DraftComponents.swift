import SwiftUI

struct OutlineComparisonBoard<Opening: View, Actions: View, Beat: View>: View {
    let beatCount: Int
    @ViewBuilder let opening: (OpeningStyle) -> Opening
    @ViewBuilder let actions: (OpeningStyle) -> Actions
    @ViewBuilder let beat: (OpeningStyle, Int) -> Beat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        OpeningComparisonLayout(spacing: 16) {
            ForEach(OpeningStyle.allCases) { style in
                column(style)
            }
        }
    }

    private func column(_ style: OpeningStyle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            opening(style)

            VStack(alignment: .leading, spacing: 7) {
                StoryBeatHeader(compact: true, style: style) {
                    actions(style)
                }
                .padding(.bottom, 3)
                ForEach(0..<beatCount, id: \.self) { index in
                    beat(style, index)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(WorkspaceSurface.elevated(in: colorScheme), in: .rect(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.65))
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(style.title) outline")
    }
}

struct OpeningColorBackdrop: View {
    var body: some View {
        GeneratedColorWash()
            .mask {
                RoundedRectangle(cornerRadius: 26)
                    .padding(4)
                    .blur(radius: 9)
            }
            .clipShape(.rect(cornerRadius: 22))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct ComparisonOpeningCard<Content: View>: View {
    let style: OpeningStyle
    var loading = false
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(style.title)
            } icon: {
                Image(systemName: style.symbol)
                    .symbolEffect(.pulse, options: .repeating.speed(0.65 + Double(style.rawValue) * 0.14),
                                  isActive: loading && !reduceMotion)
            }
            .font(.callout.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
            .frame(height: 17)

            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .background {
            ZStack {
                if loading {
                    Color.primary.opacity(0.045)
                } else {
                    GeometryReader { proxy in
                        let width = proxy.size.width
                        GeneratedColorWash()
                            .frame(width: width * 3, height: proxy.size.height)
                            .position(x: width * (1.5 - CGFloat(style.rawValue)), y: proxy.size.height / 2)
                    }
                    Rectangle().fill(.thinMaterial)
                    Color.white.opacity(colorScheme == .dark ? 0.06 : 0.20)
                }
            }
            .clipShape(.rect(cornerRadius: 13))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 13)
                .strokeBorder(Color.primary.opacity(0.13))
                .allowsHitTesting(false)
        }
    }
}

struct StoryBeatHeader<Actions: View>: View {
    var compact = false
    var style: OpeningStyle? = nil
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(spacing: 8) {
            Label("Story Beats", systemImage: "list.bullet.indent")
                .font(.system(size: compact ? 14 : 16, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
                .accessibilityLabel(style.map { "\($0.title) story beats" } ?? "Story Beats")
                .fixedSize()
            Spacer(minLength: 3)
            actions
        }
        .frame(minHeight: 26)
        .padding(.top, 1)
    }
}

struct DraftOpeningPanel<Content: View>: View {
    let style: OpeningStyle?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: style?.symbol ?? "quote.opening")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 15, height: 19)
                    .accessibilityHidden(true)
                Text(style.map { "\($0.cardTitle) opening" } ?? "Opening Line")
                    .font(.system(size: 13, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
            }
            .foregroundStyle(.primary)

            content
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding(19)
        .background(Color.primary.opacity(0.065), in: .rect(cornerRadius: 13))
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
                        .lineLimit(compact ? nil : 1)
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
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(WorkspaceSurface.elevated(in: colorScheme)
            .mix(with: .primary, by: index == 0 ? 0.065 : 0.035),
                    in: .rect(cornerRadius: 8))
    }
}


// Each pair records whether one fact precedes another. Interpolating these
// weights moves a row between its measured offsets, even when facts wrap.
struct BeatPlacement: VectorArithmetic {
    private static let width = 8
    private var weights = SIMD64<Double>(repeating: 0)

    static let zero = Self()

    private init() {}

    init(order: [Int]) {
        for (index, factID) in order.enumerated() {
            for precedingID in order.prefix(index) {
                weights[(factID - 1) * Self.width + precedingID - 1] = 1
            }
        }
    }

    func offset(for index: Int, rowExtents: [CGFloat]) -> CGFloat {
        rowExtents.enumerated().reduce(CGFloat.zero) { offset, row in
            offset + row.element * weights[index * Self.width + row.offset]
        }
    }

    static func + (left: Self, right: Self) -> Self {
        var result = left
        result.weights += right.weights
        return result
    }

    static func - (left: Self, right: Self) -> Self {
        var result = left
        result.weights -= right.weights
        return result
    }

    mutating func scale(by rhs: Double) {
        weights *= SIMD64(repeating: rhs)
    }

    var magnitudeSquared: Double { (weights * weights).sum() }
}

struct StoryBeatOrderLayout: Layout {
    var animatableData: BeatPlacement
    private let gap: CGFloat = 7

    init(order: [Int]) {
        animatableData = BeatPlacement(order: order)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let extents = rowExtents(subviews, width: width)
        return CGSize(width: width, height: max(0, extents.reduce(0, +) - gap))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // The views are kept in source-ID order. Only their positions change.
        let extents = rowExtents(subviews, width: bounds.width)
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX, y: bounds.minY +
                                      animatableData.offset(for: index, rowExtents: extents)),
                          anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }

    private func rowExtents(_ subviews: Subviews, width: CGFloat) -> [CGFloat] {
        let proposal = ProposedViewSize(width: width, height: nil)
        return subviews.map { $0.sizeThatFits(proposal).height + gap }
    }
}
