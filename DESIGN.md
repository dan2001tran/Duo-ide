---
name: Duo IDE
description: Native SwiftUI code-review IDE for the iPhone Duo; every agent change is a specimen under Liquid Glass over a soft wash of colour, blue for the tint, green and red only for change.
colors:
  backdrop-start-light: "#D3E6FF"
  backdrop-start-dark: "#081A38"
  backdrop-mid-light: "#F1F5FC"
  backdrop-mid-dark: "#020408"
  backdrop-end-light: "#CDEFF0"
  backdrop-end-dark: "#042029"
  lid-light: "#FFFFFF40"
  lid-dark: "#05080F99"
  lid-dimmed-light: "#FFFFFF66"
  lid-dimmed-dark: "#FFFFFF0F"
  tag-light: "#0A4FA812"
  tag-dark: "#BFDCFF1A"
  hairline-light: "#0B2A5521"
  hairline-dark: "#DCEBFF2E"
  accent-light: "#0059C2"
  accent-dark: "#6CB8FF"
  on-accent-light: "#FFFFFF"
  on-accent-dark: "#04142B"
  added: "#34C759"
  removed: "#FF3B30"
  added-ink-light: "#17692B"
  added-ink-dark: "#30D158"
  removed-ink-light: "#B3261E"
  removed-ink-dark: "#FF7A72"
  keyword-light: "#6E35B0"
  keyword-dark: "#C9A8FF"
  type-light: "#075E8F"
  type-dark: "#7DD0FF"
  string-light: "#8F4700"
  string-dark: "#FFC078"
  number-light: "#7A4B00"
  number-dark: "#FFDB8A"
  comment-light: "#526173"
  comment-dark: "#9AA8BF"
typography:
  code:
    fontFamily: "SF Mono (Font.callout.monospaced())"
    fontSize: "16pt at Large, scales with Dynamic Type"
    fontWeight: 400
  tag:
    fontFamily: "SF Mono (Font.footnote.monospaced())"
    fontSize: "13pt at Large, scales with Dynamic Type"
    fontWeight: 400
  accession-number:
    fontFamily: "SF Pro, monospaced digits (Font.caption.monospacedDigit())"
    fontSize: "12pt at Large, scales with Dynamic Type"
    fontWeight: 700
  body:
    fontFamily: "SF Pro (system)"
    fontSize: "17pt at Large, scales with Dynamic Type"
    fontWeight: 400
  summary:
    fontFamily: "SF Pro, monospaced digits (Font.footnote.monospacedDigit())"
    fontSize: "13pt at Large, scales with Dynamic Type"
    fontWeight: 600
  footnote:
    fontFamily: "SF Pro (system)"
    fontSize: "13pt at Large, scales with Dynamic Type"
    fontWeight: 400
  count:
    fontFamily: "SF Pro, monospaced digits (Font.caption.monospacedDigit())"
    fontSize: "12pt at Large, scales with Dynamic Type"
    fontWeight: 400
rounded:
  badge: "capsule"
  lid: "20pt"
  sign-in-lid: "28pt"
spacing:
  lid-inset: "12pt"
  lid-gap: "14pt"
  lid-foot: "6pt"
  tag-horizontal: "12pt"
  tag-vertical: "8pt"
  tag-gap: "10pt"
  count-gap: "4pt"
  sign-in-margin: "24pt"
components:
  specimen-lid:
    backgroundColor: "{colors.lid-light}"
    rounded: "{rounded.lid}"
    typography: "{typography.code}"
  specimen-lid-dimmed:
    backgroundColor: "{colors.lid-dimmed-light}"
    rounded: "{rounded.lid}"
    typography: "{typography.code}"
  accession-tag:
    backgroundColor: "{colors.tag-light}"
    typography: "{typography.tag}"
    padding: "8pt 12pt"
  accession-number:
    backgroundColor: "{colors.accent-light}"
    textColor: "{colors.on-accent-light}"
    typography: "{typography.accession-number}"
    rounded: "{rounded.badge}"
    padding: "2pt 7pt"
  diff-row-added:
    backgroundColor: "#34C75929"
    typography: "{typography.code}"
    padding: "0 12pt"
  diff-row-removed:
    backgroundColor: "#FF3B3029"
    typography: "{typography.code}"
    padding: "0 12pt"
  change-rail:
    width: "16pt, @ScaledMetric relative to body"
  tree-change-summary:
    textColor: "{colors.accent-light}"
    typography: "{typography.summary}"
  tree-change-count:
    typography: "{typography.count}"
  code-surface:
    typography: "{typography.code}"
    padding: "16pt"
  sign-in-lid:
    backgroundColor: "{colors.lid-light}"
    rounded: "{rounded.sign-in-lid}"
    width: "max 420pt"
    height: "max 360pt"
---

<!-- Built-state record of the Liquid Glass recolour of the Specimen Vitrine (2026-12-22, Dan: "more Liquid Glass"). It keeps the layout of the direction contract in .impeccable/surfaces/duoide-rootview-swift.md and replaces its felt, linen and brass. Every app colour lives in DuoIDE/Views/Theme.swift as a dynamic UIColor with light, dark and Increase Contrast steps; -light/-dark token pairs are the two appearances of one Theme token. `added`/`removed` are system .green/.red (light values shown; the system resolves dark). Syntax colours are CSS overrides in codeColors(dark:) in DuoIDE/Highlight/Highlighting.swift. .impeccable/design.json still describes the felt and brass version. -->

# Design System: Duo IDE

## Overview

**Creative North Star: "The Specimen Vitrine"**

Every agent change is a specimen under glass. A diff is a sequence of hunks, each on its own glass lid over a soft wash of colour, numbered with a blue accession tag. The focused lid is real Liquid Glass; the others are faint panes.

The wash is what makes the glass visible: glass over a flat colour has nothing to bend. Dark is near-black with a hint of blue and teal at two corners. Light is pale sky through white to pale aqua. Blue is the app tint and the mark of what the agent touched. Green and red mean added and removed, and nothing else.

Bars, pickers, menus, sheets and alerts are stock SwiftUI containers, so their glass, vertical Duo toolbars, Dynamic Type and accessibility settings arrive for free.

**Key Characteristics:**
- One wash behind the whole app, never one per panel.
- The focused hunk is glass; the rest dim to a faint pane.
- Blue is the tint, the accession number and the touched-file mark.
- Green and red carry diff meaning only; text versions use inks that pass 4.5:1.
- One monospaced code size across File, Diff and Edit.

## Colors

A three-stop wash, translucent neutrals on top of it, one blue accent, and the reserved diff pair.

### Primary
- **Accent** (`accent-*`): the app `.tint`, the accession-number fill, small accent text ("3 changed"), and the filled symbol of any file or folder the agent touched.
- **On Accent** (`on-accent-*`): ink on an accent fill. White in light mode, deep navy in dark, where white fails.

### Secondary
- **Added Green** (system `.green`, `added`): added row bands at 0.16 opacity and trailing-half rail marks.
- **Removed Red** (system `.red`, `removed`): removed row bands at 0.16 opacity and leading-half rail marks.
- **Added Ink / Removed Ink** (`added-ink-*`, `removed-ink-*`): every `+N` / `−N` as text: tree row counts, tree summary, accession tag counts. System green and red are too light to read on light glass, so text uses these steps; bands and the rail keep the system colours.

### Neutral
- **Backdrop** (`backdrop-*`): the diagonal wash, top leading to bottom trailing.
- **Lid** (`lid-*`): the tint inside the focused lid's glass, the sign-in lid, and the open sidebar.
- **Dimmed Lid** (`lid-dimmed-*`): unfocused hunks and the closed file list.
- **Tag** (`tag-*`): the accession tag band at the top of each lid.
- **Hairline** (`hairline-*`): the single line used for every lid edge, the tag/rows divider and the rail's leading rule.
- System `.secondary` stays for line numbers, markers, hunk ranges and the rename caption.

**Increase Contrast.** The wash flattens toward white or black, the accent gets a stronger step, and translucent tokens multiply their alpha by 2.2, capped at 1, which makes the dark lid solid.

### Syntax highlighting
HighlightSwift's Xcode theme re-keyed by CSS overrides to sit on light and dark glass: keywords violet, types sky, strings amber, numbers gold, comments slate (`keyword-*`, `type-*`, `string-*`, `number-*`, `comment-*`). Every override stays out of green and red. Files over the highlight limit stay plain.

### Named Rules
**The Diff Owns Green and Red Rule.** Green and red appear only as added and removed: row bands, rail marks, counts. No syntax colour, success badge or accent uses them; system destructive button roles are the sole exception.

**The Ink Step Rule.** Any colour used as small text must pass 4.5:1 on the lid and on every wash stop; green and red get their own text steps (`added-ink`, `removed-ink`). Fills keep the brighter value.

**The Theme Owns Colour Rule.** Every app colour is a `Theme` token with light and dark values, plus Increase Contrast where it needs one. No literal colours in views.

## Typography

**Body Font:** SF Pro (system), via Dynamic Type text styles only.
**Mono Font:** SF Mono via `.monospaced()`.

**Character:** The system's own pairing; the app adds no face and no fixed point size. The specimen world shows in colour and material, not type.

### Hierarchy
- **Title** (system inline navigation title): open file name; subtitle "folder · +a −r". Sidebar title is the repo, subtitle the branch.
- **Code** (callout, monospaced): every line in File, Diff and Edit, with line numbers padded to the widest so the gutter aligns.
- **Tag** (footnote, monospaced): accession tag ranges and context.
- **Accession Number** (caption, monospaced digits, bold): "Nº n" on the accent badge.
- **Summary** (footnote, monospaced digits, semibold): "N changed +a −r" in the tree section header.
- **Body** (system list/body): tree rows, pickers, forms, empty states.
- **Footnote** (footnote, secondary): rename caption "old → new".
- **Count** (caption, monospaced digits): `+N −N` on changed tree rows.

### Named Rules
**The One Code Size Rule.** All code renders in `.callout.monospaced()`, so switching File, Diff and Edit never changes text size.

**The Accessibility Gutter Rule.** At accessibility Dynamic Type sizes, Diff shows one line-number column (new, else old) and the accession tag stacks ranges under the badge instead of squeezing it.

## Layout

**Shell.** `NavigationSplitView`: sidebar is the file tree; detail is File, Diff or Edit; both sit over the wash. Closed, it collapses to one column; open, sidebar beside detail. Sidebar width is a 260pt `@ScaledMetric` ideal (0.75× to 1.3×).

**Mode switch.** File / Diff / Edit segmented picker in the detail's bottom bar, drawn by the system as a glass capsule.

**Specimens.** Diff is a vertical stack of lids inset 12pt from the detail edge with 14pt between them. Each lid is pinned to the detail width; rows scroll sideways inside their own lid (or wrap with the shared Wrap lines toggle), so a lid keeps all four edges. Rows pin to the wider of the lid and the lid's widest row so bands line up. Bottom padding of half the viewport lets the last lid reach the middle.

**Fold.** The detail, and the signed-out sign-in lid, are framed to the largest rect clear of an active `.division` band. Half-open, the sidebar ends at the fold's leading edge. Layout never reads screen size, orientation or idiom.

**Change rail.** Flush on the trailing edge of File and Diff, outside the scroll view.

### Named Rules
**The Larger Side Rule.** Code text, and the sign-in lid, never cross an active fold.

**The System Container Rule.** Bars, pickers, menus, sheets and alerts are system containers. No custom bars.

## Elevation & Depth

Glass carries depth. The focused lid is `.glassEffect(.regular.tint(lid))` drawn behind the code, so text keeps its own colours; the system supplies its edge light and shadow. No hand-made glints, blurs or shadows.

Open, the wash is the `.navigationSplitView` container background and both columns are clear, so it runs unbroken behind them. Closed, the split view is a stack and each page carries the wash as its `.navigation` background.

### Named Rules
**The Something Behind It Rule.** Glass always sits over the wash. Never put an opaque fill between them.

**The No Glass On Glass Rule.** Controls on a lid are solid: the sign-in button is `.borderedProminent`.

**The One Lifted Specimen Rule.** Exactly one lid is lifted: the one under the middle of the viewport (or the nearest). It gets the glass; every other lid gets `lid-dimmed`, no glass and 0.55 opacity. A diff with one hunk is always lifted. Focus changes animate `.smooth(0.25s)`; none under Reduce Motion.

## Shapes

Gently rounded lids (`rounded.lid`), a softer sign-in lid (`rounded.sign-in-lid`), a capsule for the accession number (`rounded.badge`). Lids clip their content to the corner. Rows inside are full-width rectangles. Rail marks are capsules (corner = half the smaller side), minimum 4pt tall. Everything else takes its shape from system controls.

## Components

### Specimen Lid (signature)
One diff hunk. Accession tag, hairline, rows, 6pt foot. Glass tinted `lid` when lifted, a `lid-dimmed` fill otherwise; hairline edge. Tapping a lid scrolls it to centre, which is what gives it focus; VoiceOver action "Focus" does the same.

### Accession Tag
The lid's header band on `tag`: accent "Nº n" capsule in on-accent ink, then `+a` in added-ink and `−r` in removed-ink, then the ranges ("−11,15 +11,17", secondary) and the hunk's context line. One line when it fits, stacked when it doesn't. VoiceOver reads it as one header: "Change n, context, a added, r removed".

### Diff Rows
Callout monospaced, inset 12pt. Added and removed rows banded in system green and red at 0.16; context clear. Gutter of old and new numbers (one at accessibility sizes), `+`/`-` marker, `return` symbol for no newline at end of file. Rename caption above the patch.

### Change Rail
16pt scaled strip, clear over the wash, with a leading hairline. Removed marks fill the leading half in red, added the trailing half in green; mark width scales with run size (45% to 100% of the half) so the biggest edit is the biggest mark. Tap or drag jumps (bringing the hunk's lid in first in Diff); VoiceOver "Change rail", "N changes", swipe up/down steps between changes. Shown in Diff always and in File when the file changed.

### File Tree
`List` with hidden content background: system sidebar glass tinted `lid` when open, `lid-dimmed` rows over the wash when closed. Section header is the change summary ("N changed +a −r"). Files and folders the agent touched get a filled accent symbol; untouched ones stay secondary and outlined. Changed files show trailing counts in the ink steps. A file with a draft shows an accent pencil, and the header counts them ("2 drafts"). Repo, Open Folder, branch and "Changed only" live in one toolbar filter menu. A local folder has no change marks: title is the folder, subtitle "Local folder", and the mode control is File and Edit only. Offline, an "Offline, saved copy" note sits in the closed tree's bottom bar and in the open file's subtitle.

### Sign-in
Code-brackets symbol, "Duo IDE" and one line of text on a lid: max 420 × 360pt, glass tinted `lid`, 24pt margin, over the wash. One solid accent "Sign in with GitHub" with on-accent label, then plain "Sign in with Token" and an "Open Folder" menu. Large text scrolls inside the lid. Without a client ID, "Sign in with Token" takes the solid button.

While GitHub waits, the same lid shows the code: title monospaced semibold on a `tag` band with a hairline and 16pt corners, "Copy" beside it, solid "Open GitHub", a spinner line, and "Cancel".

The token sheet is a stock `NavigationStack` + `Form` at three-quarter height: secure field with "Paste", a footnote (errors above it, bold primary, never red), and a link to create a token.

### States, Buttons and Sheets
`ContentUnavailableView` or centred `ProgressView` for every empty, loading and error state; system buttons in the accent tint; the commit sheet is a stock `NavigationStack` + `Form`.

## Do's and Don'ts

### Do:
- **Do** take every colour from `Theme`, with light, dark and Increase Contrast steps for ramp values.
- **Do** leave new content surfaces clear so the wash shows, and put any lifted unit on a glass lid with a hairline.
- **Do** use `accent`, `added-ink` and `removed-ink` for small text, and system green/red only for bands and rail marks.
- **Do** keep one hairline token for every divider and edge.
- **Do** use Dynamic Type styles for all text and `.callout.monospaced()` for every line of code.
- **Do** size from the view (`GeometryReader`, `onGeometryChange`, `reservedRegions`) and re-read on every change.

### Don't:
- **Don't** use green or red for anything but added and removed, including syntax colours.
- **Don't** apply `glassEffect` to the code itself or stack glass on glass; it goes behind the focused lid only.
- **Don't** lift more than one lid at a time.
- **Don't** build custom bars, hard-code point sizes, or check orientation, idiom or screen size.
- **Don't** let code text or the sign-in lid cross an active fold.
