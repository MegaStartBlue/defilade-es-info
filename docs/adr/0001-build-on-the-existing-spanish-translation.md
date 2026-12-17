# ADR 0001: Build on the existing Spanish translation and its loader

## Context

Defilade has no Spanish and no official mod support, and its game pack is protected.
linkdeb had already published a Spanish translation, built on Minidoracat's Defilade_zh loader.
Players also asked what each unit does before buying it, which the game does not show.

## Decision

- Start from linkdeb's translation (CC BY 4.0) and merge the later fixes of Defilade_zh, instead of translating from zero.
- Ship the loader of Defilade_zh v0.3.1 unchanged.
- Keep the folder name `defilade_zh`, because the loader looks for it.
- Add the F2 panel as a separate script, loaded so that a failure in it never breaks the translation.
- Read unit data only from the running interface.
  The protected game pack is never extracted or redistributed.
- Use one repository for source and downloads: unlike Alfa Launcher, the mod's files are readable text anyway.

## Consequences

- Credits to linkdeb and Minidoracat must stay in the game menu, the package and the README, and the mod cannot be "all rights reserved".
- A game update can break the loader or the panel until it is adapted.
- Weapon damage and fire rate are not in the unit cards, so the panel does not show them all.
