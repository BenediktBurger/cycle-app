# ADR-0015: Drip structured tokens become generated custom categories

- **Date:** 2026-12-16
- **Status:** Accepted

## Context

The drip CSV export encodes mood, pain kinds and sex details as boolean
columns. Among these columns, the app has native fields only for breast pain
(`pain.tenderBreasts` → `pain_breast`), ovulation pain (`pain.ovulationPain`
→ `pain_mittelschmerz`) and partner sex without contraception
(`sex_timings`, mapped to midday). The remaining structured choices have no
native field, so the drip mapper flattens them into `[pain]`, `[sex]` and
`[mood]` note tokens. Note text is not structured data: it does not render
as editable chips, and the tokens share a line with the family's free note
text.

The app already has user-defined diary categories: an ordered settings list
of definitions (`name`, `visible`, `items`) and per-day `custom_marks` label
ticks. Both travel in the JSON export document as `customCategories` and
entry `custom_marks`, and imported definitions merge under
[ADR-0013](0013-custom-category-import-merge.md).

## Decision

Map drip's rescued structured tokens to three generated custom categories,
with stable, language-independent English data vocabulary (category names
Title Case, entry labels lowercase drip column suffixes):

| Drip family                          | Generated category (visible: true) | Full entry vocabulary                                                                               | Rescued to custom marks        |
|--------------------------------------|------------------------------------|-----------------------------------------------------------------------------------------------------|--------------------------------|
| `mood.*` flags                       | `Mood`                             | `happy`, `sad`, `stressed`, `balanced`, `fine`, `anxious`, `energetic`, `fatigue`, `angry`, `other` | every `mood.*=true` column     |
| `pain.*` kinds without native fields | `Pain kinds`                       | `cramps`, `headache`, `backache`, `nausea`, `migraine`, `other`                                     | every rescued pain-kind column |
| `sex.*` note-rescued choices         | `Sex details`                      | `solo`, `partner`, `condom`, `pill`, `iud`, `patch`, `ring`, `implant`, `diaphragm`, `other`        | see the per-day sex rule below |

- **Stable vocabulary, full list.** Generated names and labels are data
  identity, not localized copy. A definition carries the complete family
  vocabulary above, not only labels observed in the CSV, so imported ticks
  stay within the rendered chip set and remain editable.
- **Data-only emission.** Definitions are emitted only for families with at
  least one emitted custom mark in the imported entries — not merely for a
  present column, and never for a native-only family. They appear in the
  fixed catalog order `Mood`, `Pain kinds`, `Sex details`; each day's
  `custom_marks` keys and label lists follow the same catalog order. A
  document with no rescued marks carries no `customCategories` key.
- **Visible by default.** Every generated definition is `visible: true`.
- **Native fields take precedence.** `pain.tenderBreasts` /
  `pain.ovulationPain` remain native `pain_breast` / `pain_mittelschmerz`,
  and `sex_timings` remains the native partner-without-method midday bit.
  None of these are duplicated into generated marks.
- **Per-day sex rule.** `solo` is emitted when `sex.solo=true` (never
  native). `partner` is emitted only when partner sex is not represented by
  the native `sex_timings` mask, i.e. a contraception method is present.
  Each true method column is emitted as a method label; the app has no
  native contraception mask, so methods are rescued. If a native
  contraception field is introduced later, its columns take precedence and
  are excluded from custom marks. `sex.none` is ignored: it is a "no
  method" answer, not data.
- **Rescued marks count as data.** A row with only custom marks (for example
  a mood flag only, solo only, or method only) imports as an entry; a lone
  `sex.none` or a lone `false` flag still skips as empty.
- **Free notes and desire stay notes.** `*.note` text stays in notes. The
  `[pain]`, `[sex]` and `[mood]` lines carry only their free note text when
  present; `[desire] <value>` remains a note line and gets no category
  because numeric intensity fits poorly as ticks. The other note lines keep
  their fixed order.
- **Collision handling uses ADR-0013 exactly.** Exact-name identity (no trim
  or case fold), stored category position kept, imported `visible: true`
  wins, labels union stored-first then missing generated labels, new names
  append in document order, and UI write caps are not enforced at import.

The detailed mapping and re-import behavior live in
[docs/drip-import.md](../drip-import.md).

## Consequences

- Imported drip choices become editable diary chips. The full generated
  vocabulary keeps imported labels valid on save; a definition limited to
  observed labels would drop labels the user had not yet ticked.
- The mapping is one-way: the app does not write drip CSVs, and user changes
  to generated categories are not reflected back into drip. A later drip
  export maps its boolean columns again under the rules above.
- Re-importing the same CSV restores the generated state for imported days
  and definitions while preserving unrelated categories and user-added
  labels. Editing generated categories in settings is therefore not durable
  across re-import: a hidden generated category becomes visible again, a
  removed generated label returns through the label union, and a renamed or
  deleted generated category results in the canonical name being added again
  (sane accepted, not optimized). Removed ticks on imported days return
  because day rows overwrite stored `custom_marks` under the entries
  overwrite policy.
- Generated categories are visible by default and count toward the diary
  form's sections. Unlike UI editing, import does not enforce the category,
  label, or length caps of ADR-0013.
- Intentional omissions: `sex.none` renders nothing, `partner` is omitted
  from custom marks when the native `sex_timings` bit represents it, and the
  numeric `desire.value` stays in notes.

## Amendment 2026-12-19: ADR-0016 adds the native contraception mask

**Status: Accepted (amends the "Per-day sex rule" in the Decision and the
earlier "no native contraception mask"/"excluded from custom marks"
statements; the rest of this ADR is unchanged).** The original text above is
kept for the record; where it conflicts with this amendment, the amendment
governs.

Since this ADR was written, [ADR-0016](0016-contraception-timing-mask.md)
introduced the native per-slot `sex_contraception_timings` mask. The per-day
sex rule now sets that mask's midday bit for partner sex with a method, while
the `partner` and method labels still rescue into `Sex details` alongside the
mask: the mask records only that contraception happened, and the category
keeps the method detail editable. The earlier statements that the app has "no
native contraception mask" and that such columns would be "excluded from
custom marks" no longer apply.
