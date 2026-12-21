import SwiftUI

/// Thin strip that maps a whole file (or diff) top to bottom, with a mark wherever lines changed.
/// Tap or drag to jump; VoiceOver swipes up/down move between changes.
/// Rows are 0-based indices into whatever the caller scrolls; `jump` gets the row to scroll to.
struct ChangeRail: View {
    let lineCount: Int
    var added: [Range<Int>] = []
    var removed: [Range<Int>] = []
    let jump: (Int) -> Void

    @ScaledMetric(relativeTo: .body) private var width = 16   // about a section index's width: a scrub strip, not a button
    @State private var current = -1   // index into `starts` for VoiceOver stepping

    private var starts: [Int] { (added + removed).map(\.lowerBound).sorted() }

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height, count = max(lineCount, 1)
            Canvas { ctx, size in
                // Removed marks fill the leading half and added the trailing half, so a replaced line shows both.
                func draw(_ ranges: [Range<Int>], _ color: Color, x: CGFloat) {
                    for r in ranges {
                        let y = CGFloat(r.lowerBound) / CGFloat(count) * h
                        let height = max(CGFloat(r.count) / CGFloat(count) * h, 2)   // stay visible in long files
                        ctx.fill(Path(CGRect(x: x, y: y, width: size.width / 2, height: height)), with: .color(color))
                    }
                }
                draw(removed, .red, x: 0)
                draw(added, .green, x: size.width / 2)
            }
            .background(.quaternary)
            .overlay(alignment: .leading) { HStack { Divider() } }   // vertical rule; keeps the strip distinct from a grey toolbar column beside it
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                jump(min(max(Int(value.location.y / max(h, 1) * CGFloat(count)), 0), count - 1))
            })
        }
        .frame(width: width)
        .accessibilityElement()
        .accessibilityLabel("Change rail")
        .accessibilityValue("\(starts.count) changes")
        .accessibilityAdjustableAction { direction in
            guard !starts.isEmpty else { return }
            // Clamp both ways: `starts` can shrink under a kept `current` when the changes reload.
            current = min(max(current + (direction == .increment ? 1 : -1), 0), starts.count - 1)
            jump(starts[current])
        }
    }
}

#Preview {
    ChangeRail(lineCount: 200, added: [10..<14, 120..<121], removed: [60..<70]) { print($0) }
        .frame(height: 400)
}
