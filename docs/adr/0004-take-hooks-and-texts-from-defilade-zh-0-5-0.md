# ADR 0004: Take the hooks and new texts of Defilade_zh v0.5.0

- Status: accepted
- Date: 2026-12-22

## Context

Defilade_zh v0.5.0 changes no loader script and no `hid.dll`.
It adds hooks (`data/sinks.json`) and the English texts of game version 0.1.261 (`data/defilade.pot`).
Our catalogue still carried the hooks of the version before the v0.4.1 merge, so the newer patcher code had fewer screens to work on.

## Decision

- `sinks` in `messages_es.json` is the one of v0.5.0, plus the six menu files that only our base translation listed.
- Every text that v0.5.0 added and we lacked is translated by us; no Chinese text is reused.
- Words with several meanings (UP, LEFT, CLEAR, LOADING, TAKE OFF) get an entry per screen instead of one global translation.

## Consequences

- The loader checks 92 files instead of 80.
- `data/defilade.pot` is the reference to find missing texts: compare it with our catalogue on every loader release.
- That comparison also found about 1,220 older texts still in English; they were translated right after this decision.
- Rules in `patterns_es.json` need an index word (`node tools/index-patterns.js`): 364 new rules without one made every unknown text cost 1.7 ms instead of 0.5 ms.
