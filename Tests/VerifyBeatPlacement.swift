import SwiftUI

enum WorkspaceSurface {
    static func elevated(in scheme: ColorScheme) -> Color { .white }
}

@main
struct VerifyBeatPlacement {
    static func main() {
        let start = BeatPlacement(order: [1, 2, 3, 4, 5])
        let finish = BeatPlacement(order: [4, 1, 2, 3, 5])
        let extents: [CGFloat] = [37, 52, 46, 61, 44]
        let midpoint = start + (finish - start).scaled(by: 0.5)
        precondition(start.offset(for: 3, rowExtents: extents) == 135)
        precondition(finish.offset(for: 3, rowExtents: extents) == 0)
        precondition(midpoint.offset(for: 3, rowExtents: extents) == 67.5)
        precondition(midpoint.offset(for: 0, rowExtents: extents) == 30.5)
        precondition(midpoint.offset(for: 4, rowExtents: extents) == 196)
        let reversed = BeatPlacement(order: Array((1...8).reversed()))
        let equalExtents = Array(repeating: CGFloat(32), count: 8)
        precondition(reversed.offset(for: 0, rowExtents: equalExtents) == 224)
        precondition(reversed.offset(for: 7, rowExtents: equalExtents) == 0)
        print("Stable IDs, interpolated positions, and mixed row heights passed")
    }
}
