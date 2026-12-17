# ADR 0002: Merge linkdeb's later versions selectively

## Context

This mod started from linkdeb's es5-beta4, and linkdeb kept improving that translation.
Its beta12 words the performance test and the lorry notices better, and has about 500 texts this mod lacked.
Its unit names differ from the ones the F2 panel and the manual use here.

## Decision

- Take the texts and patterns this mod lacks, and the wording linkdeb revised since beta4.
- Keep this mod's unit names and the one-word labels shared by several screens.
- Take the contrast band of the infantry cards, drawn with this mod's names.
- Drop from `tools/fixes.txt` the entries that would undo the adopted wording.

## Consequences

- Both projects can be compared again at every linkdeb release; the credits name the version merged.
- A name changed here must still be changed in the manual too.
