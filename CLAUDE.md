# duo-code-editor

A code editor app for iPhone Duo (SwiftUI). Developed without Xcode's app-resizability skill; follow the rules below instead.

## Screens

| | Pixels | Points (@3x) | Width class |
|---|---|---|---|
| Outer (closed) | 1398 × 2034 | 466 × 678 | compact |
| Inner (open) | 1878 × 2670 | about 669 × 951 | regular |

Outer figures are from the local simulator profile. Inner figures are third-party; Apple publishes no point sizes. The fold runs across the inner display. Never hard-code any of these numbers in layout code.

## Layout rules

- Build with the iOS 27.1 SDK or later. Toolbars and tab bars go vertical below the status bar on Duo; content must adapt to that.
- Size from the view, never the screen: `GeometryReader` or `onGeometryChange`, not `UIScreen.main.bounds`. Re-read on every change, because folding resizes the app mid-session.
- No orientation checks, no `userInterfaceIdiom` checks, no device-size checks. Decide layout from available width and height or size classes. Regular width does not mean iPad.
- Open (inner display): iPad-style layout, file sidebar plus editor. Closed (outer display): single column.
- Use system containers (`NavigationSplitView`, `NavigationStack`, `TabView`) so bars adapt. Do not build custom bars.
- Read scale from `@Environment(\.displayScale)`.
- Do not set `UIRequiresFullScreen`.
- Keep code text out of the fold on the inner display.

## Testing

Check every UI change in the "iPhone Duo" simulator (needs the iOS 27.1 runtime) in all three poses: closed, half-open, open.

## Unverified, check against the SDK before using

Third-party guides name these; Apple's Prepare page does not: `onHingeChange` (SwiftUI), `UIHingeInteraction` (UIKit), `ReservedRegion` with `.division` (fold) and `.occlusion` (camera), asymmetric left and right safe areas.

## References

- https://developer.apple.com/iphone-duo/prepare/
- https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo
