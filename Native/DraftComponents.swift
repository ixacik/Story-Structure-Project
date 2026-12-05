import SwiftUI

struct BeatList: View {
    let beats: [StoryBeat]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(beats) { beat in
                VStack(alignment: .leading) {
                    Text(beat.cue)
                        .font(.headline)
                    Text(beat.fact)
                }
            }
        }
    }
}
