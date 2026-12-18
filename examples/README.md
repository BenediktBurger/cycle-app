# Example data

Sample files to load into the app for a first look — anonymized real data
from publicly available NFP training material. Both import paths merge by
date with an overwrite policy — importing into a profile with real data
replaces the matching days. Export first, or import into an empty profile.

## JSON export format

Import via the Import button in the settings screen.

- [`example-cycle.json`](example-cycle.json) — one complete cycle with BBT,
  mucus, cervix and marks, as a schema-v6 document: the importer's legacy
  canary, still carrying the legacy temperature-rise mark token that
  import translates.
- [`pregnancy-cycles.json`](pregnancy-cycles.json) — a multi-cycle series
  in the same JSON format: an anovulatory pregnancy gap and the
  postpartum return while breastfeeding (three `cycleStart` marks).
- [`realistic-cycles.json`](realistic-cycles.json) — 12 consecutive
  non-pregnancy cycles for one person, concatenated from book cycle sheets
  with date shifts and temperature baseline shifts (some cycles are shifted
  variants where fewer than 12 distinct sheets were usable). Includes the
  user marks needed for evaluation, statistics and PDF checks. For the two
  cycles derived from the book's Tabelle 19.1, the mucus peak sits on day 14
  based on cervix findings, though the sparse entries omit cervix
  observations.

## Drip CSV format

Import via the drip CSV import (also in the settings).

- [`example-cycle-drip-format.csv`](example-cycle-drip-format.csv) — the
  example cycle transposed into the drip cycle tracker's CSV export format.
- [`drip-export-sample.csv`](drip-export-sample.csv) — a fuller drip export
  specimen (symptoms, exclusions, notes).
