import SwiftUI

struct GenerationSkeleton: View {
    let facts: [String]

    var body: some View {
        ProgressView("Ordering \(facts.count) facts…")
    }
}
