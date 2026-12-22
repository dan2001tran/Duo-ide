---
version: 1
slug: "duoide-rootview-swift"
primary_target: "DuoIDE/RootView.swift"
related_targets: ["DuoIDE/Views/DiffView.swift","DuoIDE/Views/FileTreeView.swift"]
---

Scope: the whole signed-in app shell (tree, File, Diff, Edit) and sign-in, closed and open Duo. Mode: Operate.
Audience and job: Dan reviews an agent's branch on the phone, light and dark equally.

## Direction contract

THESIS: Every agent change is a specimen under glass. The diff stops being a flat list of tinted rows and becomes a sequence of hunks, each lifted on a glass lid over a deep felt ground. Refuses the category default: white sheet, grey hunk bars, blue accent.

OWN-WORLD: Felt ground (dark: ink-blue #141B2E to #0F1424; light: linen #EEE8DC), bone ink #E9E4D8 / ink #1B2233, brass accent #C9A55A (light #8C6A24) as app tint. One stepped tonal ramp for neutrals. Glass lid: translucent fill, 1px hairline, top highlight, soft offset shadow. Green and red stay reserved for added and removed.

STORY: Dan opens a branch, sees which files changed (brass mark, +/− counts), opens one, and reads its hunks one specimen at a time; the focused hunk lifts, the rest dim; the rail jumps between them.

FIRST VIEWPORT: Open: system sidebar on deep felt, file rows with brass changed-dot and counts; detail on felt with the first hunk as a lifted lid, accession tag (Nº, range, +a −r) on top; change rail at the edge, marks sized by lines changed; segmented File/Diff/Edit in the bottom bar. Closed: the same lids in one column.

FORM: candidate 7 of 7 (Specimen Vitrine); raises: tonal ramp (Zone Sheets), focus lift and dim (Title Card Wall), size-coded rail (Star Atlas), single hairline system (Annual Plates). seed:b01690df941698ce. Signature interaction: tapping a lid or jumping by rail focuses it with a lift; others dim.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
