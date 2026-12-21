# Importing drip CSV exports

The settings screen can import a **CSV export of the drip cycle tracker**
(a sibling project). Paste the CSV anywhere (a file picker is offered on
the web).

The same mapper is available as a browser-based
[onboarding converter](converters.md) at
`/cycle-app/converters/`; it reuses `dripCsvToExportJson`. The in-app path
stays the offline one, and the converter page has no in-app link yet.

## What is mapped

Per day, drip's bleeding (heaviness carries over level by level, spotting
to heavy), temperature, mucus (including the `S+` → slippery egg-white
decode), desire, sex, pain, mood, cervix words, and notes are mapped into
the NFP diary. Native fields carry what the app already models; the
remaining boolean mood and pain-kind columns and the sex-detail labels
become generated custom categories.

## Structured tokens as custom categories

The decision is recorded in
[ADR-0015](adr/0015-drip-structured-tokens-as-custom-categories.md).
Generated custom categories are stable, language-independent English data
vocabulary (not UI copy): category names use Title Case like existing user
categories, and entry labels use drip's column-suffix tokens verbatim in
lowercase, matching the app's lowercase chip-label style.

| Drip family | Generated category (visible: true) | Full entry vocabulary | Rescued to custom marks |
| --- | --- | --- | --- |
| `mood.*` flags | `Mood` | `happy`, `sad`, `stressed`, `balanced`, `fine`, `anxious`, `energetic`, `fatigue`, `angry`, `other` | every `mood.*=true` column |
| `pain.*` kinds without native fields | `Pain kinds` | `cramps`, `headache`, `backache`, `nausea`, `migraine`, `other` | every rescued pain-kind column; `pain.tenderBreasts` / `pain.ovulationPain` remain native `pain_breast` / `pain_mittelschmerz` and are never in the category |
| `sex.*` note-rescued choices | `Sex details` | `solo`, `partner`, `condom`, `pill`, `iud`, `patch`, `ring`, `implant`, `diaphragm`, `other` | see the per-day sex rule below; `sex.none` is not a choice and never renders |

- **Definitions are emitted per observed family.** A definition appears only
  for a family with at least one emitted custom mark in the imported
  entries — not merely for a column being present, and never for a
  native-only family. Each emitted definition carries the complete
  vocabulary above, not only labels observed in the CSV, and is
  `visible: true`. If no family has a rescued mark, the document carries no
  `customCategories` key.
- **Order is fixed.** Definitions follow catalog order (`Mood`, `Pain kinds`,
  `Sex details`); a day's `custom_marks` keys follow the same order, and
  its label lists follow catalog order.
- **Native fields take precedence.** `pain.tenderBreasts` /
  `pain.ovulationPain` and `sex_timings` are never duplicated into generated
  marks.
- **Per-day sex rule.** The native `sex_timings` mapping stays
  `partner && no methods -> midday`; partner sex with any method sets the
  sibling `sex_contraception_timings` midday bit instead. `solo` is emitted
  when `sex.solo=true` (never native). `partner` is emitted only when the
  day's partner sex is **not** represented by the native `sex_timings` mask,
  i.e. a contraception method is present; partner-without-method days carry
  the native bit and do not duplicate `partner` as a custom mark. Each method
  column is emitted when true (`condom` … `other`) as a `Sex details` label,
  so the activity and method stay editable even though the mask records only
  that contraception happened. `sex.none` is ignored (a "no method" answer,
  not data).
- **Rescued marks count as data.** A row with only custom marks (for example
  a mood flag only, solo only, or method only) still imports as an entry; a
  lone `sex.none` or a lone `false` flag still skips as empty.

## Merge policy

Rows merge into the **main profile** with the same overwrite-by-date policy
as the JSON import: an imported row overwrites that day's existing entry.
Re-importing the same export therefore adds no duplicates.

### Custom category collision and re-import

Generated definitions merge under the existing
[ADR-0013](adr/0013-custom-category-import-merge.md) policy exactly:
exact-name identity (no trimming or case folding), stored category position
kept, imported `visible: true` wins, labels union stored-first then missing
generated labels, new category names append in document order, and UI write
caps are not enforced at import.

Re-importing the same CSV therefore restores the generated state for the
imported days and definitions while preserving unrelated user categories and
user-added labels. Editing generated categories in settings before a
re-import has these consequences:

- a pre-existing hidden generated category (for example `Mood`) becomes
  visible;
- user-added labels survive the union;
- a user-renamed or deleted generated category causes re-import to add the
  canonical name again (sane accepted, not optimized) — an exact-name rename
  leaves the old category in place and appends the canonical one;
- a generated label removed from a generated category returns on re-import,
  because the union re-adds missing generated labels;
- imported day rows still overwrite those days' stored `custom_marks` under
  the entries overwrite policy, so removed ticks on imported days return.

## Derived cycle starts

From the merged rows the import derives the foreign `cycleStart` marks
(author `import`) the way drip derives its own cycle starts: a bleeding
day is a start unless a non-excluded bleeding day sits within the previous
two calendar days — so a single bleeding-free day does not end an episode,
a gap of two days does. A
`bleeding.exclude` day cannot open a cycle and is transparent in that
lookback (the bleeding behind it suppresses through it); whether excluded
or not, every day keeps its stored bleeding level. A temperature
exclusion never affects this replay (it derives its own
`ignoreTemperature` mark instead).

## What is lost

- Mucus texture nuances: the decode works on drip's combined NFP number, so
  any NFP 4 — including one drip derived from a slippery feeling — imports
  as S with egg-white quality (≙ S+), whereas a slippery feeling recorded
  without a texture imports no mucus at all (mirroring drip; the creamy
  nuance is likewise lost).
- The exclude flags of mucus, cervix, and bleeding are not stored as their
  own flags: a mucus or cervix exclusion folds into that family's
  `[mucus]`/`[cervix]` note line as an `excluded` token, a bleeding
  exclusion into its own `[bleedingExclude]` note line when a bleeding
  value rides under the flag — without a value, the exclusion only makes
  the day count as skipped in the cycle-start replay. Only the
  temperature exclusion becomes a real mark.
- `sex.none` is ignored: a "no method" answer is not a choice, mark, or
  note.
- On partner-without-method days the `partner` token is not emitted as a
  custom mark; the native `sex_timings` midday bit represents it.
- The numeric `desire.value` stays in the `[desire]` note line and gets no
  custom category (numeric intensity fits poorly as ticks).

## Note lines

Whatever a structured entry column cannot carry rides into the day note as
a `[tag]`-prefixed line after the day's own note, in this fixed order:
`[temp]`, `[bleedingExclude]`, `[mucus]`, `[cervix]`, `[desire]`, `[pain]`,
`[sex]`, `[mood]`. The `[pain]`, `[sex]` and `[mood]` lines carry only their
free `*.note` text when present (no structured token duplication);
`[desire] <value>` remains a note line. A family with no free note produces
no line. Symptom note text is appended this way — not lost.

## Open expert-review questions

Two mapping decisions are awaiting NFP expert (INER) review; the decision
points carry `TODO(user-review)` markers in the code
(`lib/domain/models.dart`, `lib/domain/drip_import.dart`):

- The `period` bleeding entry means "menstruation, heaviness unknown";
  it degrades to `medium` (3), the central menstruation level. INER experts
  may prefer a different default.
- Out-of-range cervix values are handled asymmetrically: an out-of-range
  position or opening leaves no stored observation (its raw cell rides
  into the `[cervix]` note line), while an out-of-range firmness clamps to
  the nearest valid value and leaves a `firmness <i> → soft` trace in the
  note line. Whether that asymmetry is acceptable is the open question.
