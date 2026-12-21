# ADR 0003: Merge the loader scripts of Defilade_zh v0.4.1

## Context

ADR 0001 shipped the loader of Defilade_zh v0.3.1 unchanged.
Since then our copies of `bootstrap.gd`, `patcher.gd` and `translator.gd` gained Spanish-only code (map legends, battle report, Latin subtitles).
Defilade_zh v0.4.1 fixed texts that the game shows only after `to_lower()`, `capitalize()` or a capital first letter, which stayed in English for us too.
It also stopped translating player chat lines, translated live coaching tips, and kept credit names as they are.

## Decision

- Merge the three scripts from v0.4.1 with a three-way merge against v0.3.1, keeping our Spanish code.
  `hid.dll` did not change between those versions and stays as it is.
- Adapt the case fallback to Spanish.
  Upstream returns the translation of the upper-case key, which is fine in Chinese but would put capitals in the middle of a Spanish sentence.
  `_match_case` gives the translation the shape of the original: all lower case, each word capitalised, or only the first letter, keeping acronyms such as RTS and format markers such as `%d`.
- Use the "ON THE SCREEN NOW" rule only when our catalog has that text, because otherwise it drops the start of the line.

## Consequences

- Every catalog text translates exactly as before, checked by comparing the old and new translator over the whole catalog and its lower-case and capitalised variants.
- Many lower-case and capitalised variants that stayed in English now translate.
- A later Defilade_zh update needs the same three-way merge; the v0.3.1 and v0.4.1 copies are the merge bases.
