---
name: Duo IDE
description: Native SwiftUI code-review IDE for the iPhone Duo; every agent change is a specimen lifted on a lid over felt, brass for the tint, green and red only for change.
colors:
  felt-deep-light: "#E4DDCE"
  felt-deep-dark: "#0F1424"
  felt-light: "#EEE8DC"
  felt-dark: "#141B2E"
  lid-light: "#FAF7F0"
  lid-dark: "#1E2740"
  lid-dimmed-light: "#F5F1E8"
  lid-dimmed-dark: "#1A2238"
  tag-light: "#F2EDE2"
  tag-dark: "#252F4C"
  hairline-light: "#1B223324"
  hairline-dark: "#E9E4D829"
  glint-light: "#FFFFFFE6"
  glint-dark: "#E9E4D838"
  brass-light: "#8C6A24"
  brass-dark: "#C9A55A"
  brass-text-light: "#6B4F14"
  on-brass-light: "#FAF7F0"
  on-brass-dark: "#141B2E"
  added: "#34C759"
  removed: "#FF3B30"
  added-ink-light: "#1B6E2F"
  added-ink-dark: "#30D158"
  removed-ink-light: "#B3261E"
  removed-ink-dark: "#FF6961"
  keyword-light: "#6B3A8C"
  keyword-dark: "#C7A6F0"
  type-light: "#255A86"
  type-dark: "#8FC3E8"
  string-light: "#8A5300"
  string-dark: "#E5B567"
  number-light: "#7A4E12"
  number-dark: "#E9C98A"
  comment-light: "#5D6C79"
  comment-dark: "#8C93A8"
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
  badge: "4pt"
  lid: "14pt"
  sign-in-lid: "20pt"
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
    backgroundColor: "{colors.brass-light}"
    textColor: "{colors.on-brass-light}"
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
    backgroundColor: "{colors.felt-deep-light}"
    width: "16pt, @ScaledMetric relative to body"
  tree-change-summary:
    textColor: "{colors.brass-text-light}"
    typography: "{typography.summary}"
  tree-change-count:
    typography: "{typography.count}"
  code-surface:
    backgroundColor: "{colors.felt-light}"
    typography: "{typography.code}"
    padding: "16pt"
  sign-in-lid:
    backgroundColor: "{colors.lid-light}"
    rounded: "{rounded.sign-in-lid}"
    width: "max 420pt"
    height: "max 360pt"
---

<!-- Built-state record of the Specimen Vitrine world (direction contract: .impeccable/surfaces/duoide-rootview-swift.md). Every app colour lives in DuoIDE/Views/Theme.swift as a dynamic UIColor with light, dark and Increase Contrast steps; -light/-dark token pairs are the two appearances of one Theme token. `added`/`removed` are system .green/.red (light values shown; the system resolves dark). Syntax colours are CSS overrides in codeColors(dark:) in DuoIDE/Highlight/Highlighting.swift. Supersedes the "System Reviewer" record. -->

# Design System: Duo IDE

## Overview

**Creative North Star: "The Specimen Vitrine"**

Every agent change is a specimen under glass. A branch's diff is not a flat sheet of tinted rows; it is a sequence of hunks, each lifted on its own lid over a deep felt ground, numbered with a brass accession tag. The focused lid sits lifted and catches the light; the others step back toward the felt. This refuses the category default of white sheet, grey hunk bars and blue accent.

The world is felt, linen, ink and brass. Dark felt is ink-blue; light felt is linen. Bone ink in dark, deep navy ink in light. Brass is the app tint and the mark of what the agent touched. Green and red remain reserved for added and removed, and nothing else. Light and dark are equally first-class, each with its own tuned depth.

The chrome is still the system's. Bars, pickers, menus, sheets and alerts are stock SwiftUI containers, so iOS 27's Liquid Glass, vertical Duo toolbars, Dynamic Type and accessibility settings arrive for free. The app's own surfaces sit under that chrome: felt grounds, opaque lids, a change rail.

**Key Characteristics:**
- Felt ground under everything; the sidebar sits one step deeper than the detail.
- Each hunk is an opaque lid with a glint, a hairline and an offset shadow; the focused one lifts, the rest dim.
- Brass is the tint, the accession number and the touched-file mark.
- Green and red carry diff meaning only; text versions use darker inks that pass 4.5:1.
- Stock system containers and Liquid Glass bars; no hand-rolled blur over content.
- One monospaced code size across File, Diff and Edit.

## Colors

One stepped neutral ramp per appearance (felt-deep, felt, lid-dimmed, tag, lid), one brass accent, and the reserved diff pair.

### Primary
- **Brass** (`brass-light` / `brass-dark`): the app `.tint` on the signed-in shell and sign-in (buttons, segmented control, selection), the accession-number badge fill, and the filled folder/doc symbol of any file or folder the agent touched. Light brass is darker so it holds on linen.
- **Brass Text** (`brass-text-light`; dark reuses `brass-dark`): brass used as small type, e.g. "3 changed" in the tree summary. Exists because `brass-light` does not reach 4.5:1 on linen.
- **On Brass** (`on-brass-light` / `on-brass-dark`): ink on a brass fill: the Nº badge and the "Sign in with GitHub" label. Replaces white, which fails on light brass in dark mode.

### Secondary
- **Added Green** (system `.green`, `added`): added row bands at 0.16 opacity and trailing-half rail marks.
- **Removed Red** (system `.red`, `removed`): removed row bands at 0.16 opacity and leading-half rail marks.
- **Added Ink / Removed Ink** (`added-ink-*`, `removed-ink-*`): every `+N` / `−N` as text: tree row counts, tree summary, accession tag counts. System green and red are too light to read on linen, so text uses these steps; bands and the rail keep the system colours.

### Neutral
- **Deep Felt** (`felt-deep-*`): sidebar background and change-rail track.
- **Felt** (`felt-*`): detail ground behind File, Diff, Edit and sign-in.
- **Lid** (`lid-*`): the focused specimen and the sign-in lid.
- **Dimmed Lid** (`lid-dimmed-*`): unfocused specimens, one step back toward the felt.
- **Tag** (`tag-*`): the accession tag band at the top of each lid.
- **Hairline** (`hairline-*`): the single line used for every lid edge, the tag/rows divider and the rail's leading rule.
- **Glint** (`glint-*`): the bright top edge of a focused lid, faded to clear by the lid's middle.
- System `.secondary` stays for line numbers, markers, hunk ranges and the rename caption.

**Increase Contrast.** Felt-deep, felt, lid and tag swap to wider-spaced steps (light: #D8CFBC, #E6DECE, #FFFFFF, #E6DCC8; dark: #090C17, #0E1322, #2C3858, #384670), and translucent tokens (hairline, glint) multiply their alpha by 2.2, capped at 1. Lid-dimmed, brass and the inks have no contrast variant.

### Syntax highlighting
HighlightSwift's Xcode theme re-keyed by CSS overrides to sit on linen and ink-blue: keywords plum, types steel blue, strings brown/amber, numbers bronze, comments slate (`keyword-*`, `type-*`, `string-*`, `number-*`, `comment-*`). Every override stays out of green and red. Files over the highlight limit stay plain.

### Named Rules
**The Diff Owns Green and Red Rule.** Green and red appear only as added and removed: row bands, rail marks, counts. No syntax colour, success badge or accent uses them; system destructive button roles are the sole exception.

**The Ink Step Rule.** Any colour used as small text on linen gets its own text-strength step that passes 4.5:1 (`brass-text`, `added-ink`, `removed-ink`). Fills keep the brighter value.

**The Theme Owns Colour Rule.** Every app colour is a `Theme` token with light, dark and (for ramp steps) Increase Contrast values. No literal colours in views.

## Typography

**Body Font:** SF Pro (system), via Dynamic Type text styles only.
**Mono Font:** SF Mono via `.monospaced()`.

**Character:** The system's own pairing; the app adds no face and no fixed point size. The specimen world shows in colour and material, not type.

### Hierarchy
- **Title** (system inline navigation title): open file name; subtitle "folder · +a −r". Sidebar title is the repo, subtitle the branch.
- **Code** (callout, monospaced): every line in File, Diff and Edit, with line numbers padded to the widest so the gutter aligns.
- **Tag** (footnote, monospaced): accession tag ranges and context.
- **Accession Number** (caption, monospaced digits, bold): "Nº n" on the brass badge.
- **Summary** (footnote, monospaced digits, semibold): "N changed +a −r" in the tree section header.
- **Body** (system list/body): tree rows, pickers, forms, empty states.
- **Footnote** (footnote, secondary): rename caption "old → new".
- **Count** (caption, monospaced digits): `+N −N` on changed tree rows.

### Named Rules
**The One Code Size Rule.** All code renders in `.callout.monospaced()`, so switching File, Diff and Edit never changes text size.

**The Accessibility Gutter Rule.** At accessibility Dynamic Type sizes, Diff shows one line-number column (new, else old) and the accession tag stacks ranges under the badge instead of squeezing it.

## Layout

**Shell.** `NavigationSplitView`: sidebar is the file tree on deep felt; detail is File, Diff or Edit on felt. Closed, it collapses to one column; open, sidebar beside detail. Sidebar width is a 260pt `@ScaledMetric` ideal (0.75× to 1.3×).

**Mode switch.** File / Diff / Edit segmented picker in the detail's bottom bar, drawn by the system as a glass capsule.

**Specimens.** Diff is a vertical stack of lids inset 12pt from the detail edge with 14pt between them. Each lid is pinned to the detail width; rows scroll sideways inside their own lid (or wrap with the shared Wrap lines toggle), so a lid keeps all four edges. Rows pin to the wider of the lid and the lid's widest row so bands line up. Bottom padding of half the viewport lets the last lid reach the middle.

**Fold.** The detail, and the signed-out sign-in lid, are framed to the largest rect clear of an active `.division` band. Half-open, the sidebar ends at the fold's leading edge. Layout never reads screen size, orientation or idiom.

**Change rail.** Flush on the trailing edge of File and Diff, outside the scroll view.

### Named Rules
**The Larger Side Rule.** Code text, and the sign-in lid, never cross an active fold.

**The System Container Rule.** Bars, pickers, menus, sheets and alerts are system containers. No custom bars.

## Elevation & Depth

Hybrid: tonal steps carry structure, shadows carry focus. Grounds and lids are opaque ramp steps, never blur, because the iOS guidance bans hand-rolled glassmorphism over content and code must stay legible. The lid's "glass" is built from three parts: a top glint gradient on the stroke (glint at the top, clear by the middle), the single hairline, and a soft offset shadow. Liquid Glass itself stays on system bars, the bottom-bar picker and the glass-prominent sign-in button.

### Shadow Vocabulary
- **Lid lift, light** (SwiftUI `.shadow(.black 0.22, radius 14, y 8)`): the focused lid on linen.
- **Lid lift, dark** (`.shadow(.black 0.6, radius 24, y 12)`): the focused lid on ink-blue felt; dark felt swallows a light shadow, so it goes deeper and wider.
- **Sign-in lid** (`.shadow(.black 0.3, radius 24, y 12)`): the signed-out lid, both appearances.
- Dimmed lids cast no shadow.

### Named Rules
**The Opaque Lid Rule.** Lids are opaque tonal steps. No `glassEffect`, material or blur on content.

**The One Lifted Specimen Rule.** Exactly one lid is lifted: the one under the middle of the viewport (or the nearest). It gets `lid`, the glint and the shadow; every other lid gets `lid-dimmed`, no glint, no shadow and 0.55 opacity. A diff with one hunk is always lifted. Focus changes animate `.smooth(0.25s)`; none under Reduce Motion.

## Shapes

Gently rounded lids (`rounded.lid`), a softer sign-in lid (`rounded.sign-in-lid`), a small badge corner on the accession number (`rounded.badge`). Lids clip their content to the corner. Rows inside are full-width rectangles. Rail marks are capsules (corner = half the smaller side), minimum 4pt tall. Everything else takes its shape from system controls.

## Components

### Specimen Lid (signature)
One diff hunk. Accession tag, hairline, rows, 6pt foot. Background `lid` when lifted, `lid-dimmed` otherwise; stroke glint (lifted only) plus hairline; lift shadow per Elevation. Tapping a lid scrolls it to centre, which is what gives it focus; VoiceOver action "Focus" does the same.

### Accession Tag
The lid's header band on `tag`: brass "Nº n" badge in on-brass ink, then `+a` in added-ink and `−r` in removed-ink, then the ranges ("−11,15 +11,17", secondary) and the hunk's context line. One line when it fits, stacked when it doesn't. VoiceOver reads it as one header: "Change n, context, a added, r removed".

### Diff Rows
Callout monospaced, inset 12pt. Added and removed rows banded in system green and red at 0.16; context clear. Gutter of old and new numbers (one at accessibility sizes), `+`/`-` marker, `return` symbol for no newline at end of file. Rename caption above the patch.

### Change Rail
16pt scaled strip on deep felt with a leading hairline. Removed marks fill the leading half in red, added the trailing half in green; mark width scales with run size (45% to 100% of the half) so the biggest edit is the biggest mark. Tap or drag jumps (bringing the hunk's lid in first in Diff); VoiceOver "Change rail", "N changes", swipe up/down steps between changes. Shown in Diff always and in File when the file changed.

### File Tree
`List` on deep felt with hidden content background. Section header is the change summary ("N changed +a −r"). Files and folders the agent touched get a filled brass symbol; untouched ones stay secondary and outlined. Changed files show trailing counts in the ink steps. Repo, branch and "Changed only" live in one toolbar filter menu.

### Sign-in
`ContentUnavailableView` ("Duo IDE", code-brackets symbol) on a lid: max 420 × 360pt, `lid` fill, hairline, sign-in shadow, 24pt margin, on felt. One glass-prominent brass "Sign in with GitHub" with on-brass label.

### States, Buttons and Sheets
`ContentUnavailableView` or centred `ProgressView` for every empty, loading and error state; system buttons in brass tint; the commit sheet is a stock `NavigationStack` + `Form`.

## Do's and Don'ts

### Do:
- **Do** take every colour from `Theme`, with light, dark and Increase Contrast steps for ramp values.
- **Do** put any new content surface on felt, and any lifted unit on an opaque lid with glint, hairline and shadow.
- **Do** use `brass-text`, `added-ink` and `removed-ink` for small text, and system green/red only for bands and rail marks.
- **Do** keep one hairline token for every divider and edge.
- **Do** use Dynamic Type styles for all text and `.callout.monospaced()` for every line of code.
- **Do** size from the view (`GeometryReader`, `onGeometryChange`, `reservedRegions`) and re-read on every change.

### Don't:
- **Don't** use green or red for anything but added and removed, including syntax colours.
- **Don't** put `glassEffect`, materials or blur on content; glass belongs to system bars and the sign-in button.
- **Don't** lift more than one lid at a time.
- **Don't** build custom bars, hard-code point sizes, or check orientation, idiom or screen size.
- **Don't** let code text or the sign-in lid cross an active fold.
