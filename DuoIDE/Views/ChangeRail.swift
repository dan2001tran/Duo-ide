import SwiftUI

/// Thin strip that maps a whole file (or diff) top to bottom, with a mark wherever lines changed.
/// Tap or drag to jump; VoiceOver swipes up/down move between changes.
/// Rows are 0-based indices into whatever the caller scrolls; `jump` gets the row to scroll to.
struct ChangeRail: View {
    let lineCount: Int
    var added: [Range<Int>] = []
    var removed: [Range<Int>] = []
    let jump: (Int) -> Void

    @ScaledMetric(relativeTo: .body) private var width = 10
    @State private var current = -1   // index into `starts` for VoiceOver stepping

    private var starts: [Int] { (added + removed).map(\.lowerBound).sorted() }

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height, count = max(lineCount, 1)
            Canvas { ctx, size in
                func draw(_ ranges: [Range<Int>], _ color: Color) {
                    for r in ranges {
                        let y = CGFloat(r.lowerBound) / CGFloat(count) * h
                        let height = max(CGFloat(r.count) / CGFloat(count) * h, 2)   // stay visible in long files
                        ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: height)), with: .color(color))
                    }
                }
                draw(removed, .red)
                draw(added, .green)
            }
            .background(.quaternary)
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
            current = direction == .increment ? min(current + 1, starts.count - 1) : max(current - 1, 0)
            jump(starts[current])
        }
    }
}

#Preview {
    ChangeRail(lineCount: 200, added: [10..<14, 120..<121], removed: [60..<70]) { print($0) }
        .frame(height: 400)
}
