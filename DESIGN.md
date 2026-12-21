---
name: Duo IDE
description: Native SwiftUI code-review IDE for the iPhone Duo; system chrome, opaque code, green and red only for change.
colors:
  tint: "#007AFF"
  added: "#34C759"
  removed: "#FF3B30"
  code-background: "#FFFFFF"
  hunk-background: "#F2F2F7"
  rail-track: "#3C3C432E"
  secondary-label: "#3C3C4399"
  string-light: "#8A5300"
  string-dark: "#E5B567"
  comment-light: "#5D6C79"
typography:
  code:
    fontFamily: "SF Mono (Font.callout.monospaced())"
    fontSize: "16pt at Large, scales with Dynamic Type"
    fontWeight: 400
  body:
    fontFamily: "SF Pro (system)"
    fontSize: "17pt at Large, scales with Dynamic Type"
    fontWeight: 400
  footnote:
    fontFamily: "SF Pro (system)"
    fontSize: "13pt at Large, scales with Dynamic Type"
    fontWeight: 400
  count:
    fontFamily: "SF Pro, monospaced digits (Font.caption.monospacedDigit())"
    fontSize: "12pt at Large, scales with Dynamic Type"
    fontWeight: 400
spacing:
  row-inset: "16pt (system .padding default)"
  count-gap: "4pt"
  hunk-vertical: "4pt"
components:
  change-rail:
    backgroundColor: "{colors.rail-track}"
    width: "16pt, @ScaledMetric relative to body"
  diff-row-added:
    backgroundColor: "#34C7592E"
    typography: "{typography.code}"
  diff-row-removed:
    backgroundColor: "#FF3B302E"
    typography: "{typography.code}"
  diff-row-hunk:
    backgroundColor: "{colors.hunk-background}"
    textColor: "{colors.secondary-label}"
    typography: "{typography.code}"
  tree-change-count:
    typography: "{typography.count}"
  code-surface:
    backgroundColor: "{colors.code-background}"
    typography: "{typography.code}"
    padding: "16pt"
---

<!-- Built-state record of branch duo-ide-v1. Colour values are the iOS light-mode equivalents of the system colours the code names (Color.accentColor default, .green, .red, systemBackground, secondarySystemBackground, .quaternary, .secondary); the system resolves dark variants. Only the highlight overrides are literal hex in code. -->

# Design System: Duo IDE

## Overview

**Creative North Star: "The System Reviewer"**

Duo IDE is an operating surface, not a branded one. Every bar, list, picker, sheet, alert and empty state is a stock SwiftUI container, so iOS 27's Liquid Glass, vertical Duo toolbars, Dynamic Type and dark mode arrive for free. The only custom surface is the code itself: opaque, monospaced, line-numbered, with a thin change rail beside it.

The palette is the system palette with one hard reservation: green and red mean added and removed, everywhere, and nothing else. That reservation reaches into syntax highlighting, where the Xcode theme's green comments and red strings are recoloured.

Density is code-first: the code text gets the width; chrome is the system's minimum. Light and dark are both first-class and need no app-side branching except the highlight theme.

**Key Characteristics:**
- Stock system containers and controls; no custom bars or hand-made blur.
- Opaque system background behind code; glass only on system bars and the sign-in button.
- Green and red carry diff meaning only.
- One monospaced code size (callout) across File, Diff and Edit.
- The change rail is the single signature component.

## Colors

System semantic colours, plus four literal highlight overrides; nothing else is hard-coded.

### Primary
- **System Tint** (default accent, systemBlue): every interactive control: buttons, toggle, segmented control, list selection, tree folder and file icons. No asset-catalogue accent colour exists; do not add one without a design decision.

### Secondary
- **Added Green** (system `.green`): diff rows tinted at 0.18 opacity, trailing half of rail marks, `+N` counts in the tree.
- **Removed Red** (system `.red`): diff rows tinted at 0.18 opacity, leading half of rail marks, `−N` counts in the tree.

### Neutral
- **Code Background** (`systemBackground`): opaque behind File, Diff and Edit, so glass bars never blur code into chrome.
- **Hunk Band** (`secondarySystemBackground`): `@@` hunk header rows in Diff.
- **Rail Track** (`.quaternary` fill): change-rail background, with a leading system `Divider` rule.
- **Secondary Label** (`.secondary`): line numbers, hunk text, rename caption, no-newline glyph.

### Syntax highlighting
HighlightSwift's Xcode theme (`codeColors(dark:)`), light or dark by colour scheme, with overrides: light comments to slate (`comment-light`), light strings to brown (`string-light`), dark strings to amber (`string-dark`). Dark comments keep the theme's own colour. Files over 100,000 UTF-8 bytes stay uncoloured plain text.

### Named Rules
**The Diff Owns Green and Red Rule.** Green and red appear only as added and removed: row tints, rail marks, tree counts. Any new use of `.green` or `.red`, including a syntax colour, a success badge or a destructive accent, is a violation; system destructive roles on buttons are the sole exception, as the system styles them.

**The No Literal Colour Rule.** Outside the highlight CSS overrides, colours are system semantic colours, so light and dark need no app code.

## Typography

**Body Font:** SF Pro (system), via Dynamic Type text styles only.
**Mono Font:** SF Mono via `.monospaced()` on the callout style.

**Character:** The system's own pairing; the app adds no face and no fixed size.

### Hierarchy
- **Title** (system inline navigation title): the open file's name, owned by the detail column; the sidebar title is the repo name (branch as subtitle) or "Repositories".
- **Code** (callout, monospaced): File, Diff and Edit all use it, so switching modes never changes text size. Line numbers share it, padded with spaces to the widest number so the gutter aligns.
- **Body** (system list/body): tree rows, pickers, form fields, empty states.
- **Footnote** (footnote, secondary): the "old → new" rename caption in Diff.
- **Count** (caption, monospaced digits): `+N −N` on changed tree rows.

### Named Rules
**The One Code Size Rule.** All code renders in `.callout.monospaced()`. No fixed point sizes anywhere.

**The Accessibility Gutter Rule.** At accessibility Dynamic Type sizes, Diff shows one line-number column (new, else old); the `+`/`-` marker says which side. Below them, it shows old and new columns.

## Layout

**Shell.** `NavigationSplitView`: sidebar is `FileTreeView` (with the Sign Out toolbar button); detail is Code, Diff or Edit for the selected path. On the closed outer display it collapses to a stack: tree, then code. On the open inner display, sidebar sits beside the detail.

**Mode switch.** When a file is open, a File / Diff / Edit segmented `Picker` sits in the detail's bottom bar (`ToolbarItem(.bottomBar)`, `.fixedSize()`). The system renders it as a floating glass capsule.

**Fold.** The detail reads `geo.reservedRegions(kind: .division)`. If an active fold band crosses the detail, the detail is framed to the largest of the four rects clear of the band (`RootView.area`). Half-open, the band is active: the sidebar is sized to end at the fold, so the tree fills the left page and the detail the right; if the band still crosses the detail, the detail takes the larger clear side. Fully open, the region is inactive (so it is not returned) and content spans the whole display. Layout never reads screen size, orientation or device idiom.

**Code geometry.** File and Diff scroll both axes unless wrapping; the change rail sits flush on the trailing edge outside the scroll view. File content is inset by the system default padding; Edit adds a matching leading inset to `TextEditor`. Diff rows inset horizontally and are pinned to the wider of the viewport and the widest row seen, so row tints span evenly while scrolling sideways.

**Wrap lines.** One `@AppStorage("wrapLines")` toggle (`text.word.spacing` symbol) in the toolbar of File and Diff, shared between them.

### Named Rules
**The Larger Side Rule.** Code text never crosses an active fold; the detail takes the larger clear side.

**The System Container Rule.** Bars, pickers, sheets and alerts are system containers. No custom bars, no custom back gesture.

## Elevation & Depth

Flat content under system glass. The app draws no shadows and no blur. Depth comes only from iOS 27's Liquid Glass on system navigation bars, toolbars and the bottom-bar segmented control, plus `.buttonStyle(.glassProminent)` on "Sign in with GitHub". Every code surface paints opaque `systemBackground`, so glass floats above code without tinting it.

**The Glass Is the System's Rule.** Use glass only where the system supplies it, plus the one prominent sign-in button. No `glassEffect` on content.

## Shapes

No app-defined radii. Shapes come from system controls (capsule segmented control, glass buttons, inset-grouped list sections, sheets). The app's own shapes are rectangles: full-width diff row bands and rail marks with a 2pt minimum height so changes stay visible in long files.

## Components

### Change Rail (signature)
- **Form:** a vertical strip mapping the whole file or diff top to bottom; width 16pt scaled with body Dynamic Type; `.quaternary` track with a leading divider.
- **Marks:** removed fills the leading half in red, added fills the trailing half in green, so a replaced line shows both. Mark height is proportional, minimum 2pt.
- **Interaction:** tap or drag anywhere jumps (centres the row). VoiceOver: one element "Change rail", value "N changes", swipe up/down steps between change starts.
- **Where:** Diff always (patch rows); File only when the open file changed on the branch (mapped to file lines).

### Diff Rows
- Unified diff, callout monospaced. Added and removed rows tinted green and red at 0.18 opacity; hunk rows on `secondarySystemBackground` with secondary text and 4pt vertical padding; context rows clear.
- Gutter: old and new numbers, or one at accessibility sizes; `+`, `-` or space marker; trailing `return` glyph for "No newline at end of file".
- Renamed files show a footnote caption "old → new" above the patch.

### File Tree
A `List` whose first rows are the tree itself: an `OutlineGroup` of folder and doc labels; folders are not selectable. Repository picker, Branch picker and "Changed only" live in one toolbar filter `Menu` beside Sign Out; the menu's icon fills while "Changed only" is on. The title is the repo name with the branch as `navigationSubtitle`. Changed files show trailing `+N −N` counts (VoiceOver: "N added, M removed"). A footer warns when GitHub truncated the tree. Width: `navigationSplitViewColumnWidth` around a 260 pt `@ScaledMetric` ideal (0.75× to 1.3×), so it grows with Dynamic Type, never with the device. Half-open, the column is sized to the fold's leading edge: tree on the left page, code on the right.

### Buttons and Sheets
- System buttons in tint; "Commit" in the Edit toolbar's primary action, disabled until the draft differs from the loaded text.
- Commit sheet: `NavigationStack` + `Form`, inline title "Commit", vertical-axis message field prefilled "Update <file>", footer "Commits <file> straight to the current branch.", Cancel and Commit actions, spinner in place of Commit while sending, inline error section with a warning symbol.

### States
All states use `ContentUnavailableView` (symbol, title, description, optional action) or a centred `ProgressView`:
- **Signed out:** "Duo IDE" with the code-brackets symbol, glass-prominent "Sign in with GitHub"; errors replace the description.
- **Loading:** `ProgressView` (tree, file, editor, highlighting).
- **Error:** "Couldn't load" (tree) / "Couldn't load file" (File, Edit) with the message and a Retry button.
- **No file open:** "No file open, Choose a file from the tree."
- **No repositories / Choose a repository** (folder), **Empty repository** (tray), **No changes** under "Changed only" (checkmark).
- **No changes in this file** in Diff (checkmark).
- **Deleted on this branch** (trash) with a "Show Diff" action.
- **File too large** over 1 MB, with the size; Edit says "Can't edit this file".
- **Binary file** (doc.zipper); Edit says "This is a binary file."
- **Renamed only**; **No diff to show** (binary or too large for GitHub).
- **Unsaved edits** on another file: names path and branch, "Back to <file>" (or "Switch to <branch>…") and destructive "Discard Edits".
- **Commit conflict:** alert "<file> changed on GitHub", destructive "Reload from GitHub", cancel "Keep My Edits".

## Do's and Don'ts

### Do:
- **Do** use Dynamic Type styles for every text, and `.callout.monospaced()` for every line of code.
- **Do** paint `Color(.systemBackground)` behind any code surface.
- **Do** size from the view (`GeometryReader`, `onGeometryChange`, `reservedRegions`) and re-read on every change.
- **Do** keep the File / Diff / Edit picker in the detail's bottom bar and the Wrap lines toggle shared through `@AppStorage("wrapLines")`.
- **Do** use `ContentUnavailableView` with an SF Symbol and, where recovery exists, one action.

### Don't:
- **Don't** use green or red for anything but added and removed, including syntax colours.
- **Don't** add custom bars, hand-made blur or `glassEffect` on content.
- **Don't** hard-code point sizes, screen sizes, or check orientation or idiom.
- **Don't** let code text cross an active fold.
