import CoreGraphics
import Testing
@testable import DuoIDE

struct FoldTests {
    @Test @MainActor func codeStaysOffTheFold() {
        let size = CGSize(width: 600, height: 900)
        #expect(RootView.area(size, avoiding: []) == CGRect(origin: .zero, size: size))
        // A band across the middle, a little low: the top half is bigger.
        #expect(RootView.area(size, avoiding: [CGRect(x: 0, y: 460, width: 600, height: 20)]) == CGRect(x: 0, y: 0, width: 600, height: 460))
        // A band that misses the view changes nothing.
        #expect(RootView.area(size, avoiding: [CGRect(x: 0, y: 1000, width: 600, height: 20)]) == CGRect(origin: .zero, size: size))
    }
}
