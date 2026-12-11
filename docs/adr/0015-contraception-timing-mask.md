# ADR-0015: Contraception timings as a sibling per-slot mask

- **Date:** 2026-12-11
- **Status:** Accepted

## Context

The diary records full intercourse (X) per time-of-day slot in
`DailyEntry.sexTimings` — a 0..7 bitmask over the `SexTiming` bits (morning,
midday, evening). Users also record intercourse **with contraception** on the
same time slots, and the two can coincide (for example a condom in the
morning and unprotected intercourse in the evening, or both recorded for the
same slot). Nothing in the current model can express that: X is defined as
full intercourse with ejaculation into the vagina, and a day either carries a
slot bit or it does not.

The NER book supplies the symbol vocabulary. Its list sits on **printed
p. 63** as body text introduced by „Eine französische Gruppe hat folgende
Zeichen vorgeschlagen:“ (Rötzer/Rötzer, *Natürliche Empfängnisregelung*,
überarbeitete Neuausgabe 2021, ISBN 978-3-451-60097-5; PDF page = printed
page): ○ outer touching or shallow insertion without perceptible ejaculation /
Karezza; Ⓐ „Aufpassen“ with subsequent ejaculation outside the vagina
(withdrawal, interrupted intercourse, coitus interruptus); Ⓜ condom; Ⓕ
female barrier (diaphragm, cervical cap, ointment, jelly); X full intercourse
with ejaculation into the vagina. The list is **not a numbered table**.

**Citation caution.** The book's printed „Tabelle 12“ is „Zyklusverlauf bei
Erkrankung“ on p. 62 — the illness/fever chart that
[`docs/NER/rules.md`](../NER/rules.md) cites for that rule („Tabelle 12“,
S. 62), which is correct. The contraception symbols are not that table. The
owner's reference to a „Tabelle 12“ for the symbols cannot be matched to a
printed table number in the book; the verified citation is the p. 63 body
text above. The owner also reports that the INER form instructs deviations
from the standard scheme to use these symbols. The form itself is not in this
repository, so this ADR records the form's instruction as supplied and the
book citation as verified — it does not renumber anything in
`rules.md`, where „Tabelle 12“, S. 62 stays the illness chart.

## Decision

- **Contraception is a sibling mask, not a reinterpretation of X.**
  `DailyEntry.sexContraceptionTimings` is an independent 0..7 integer mask
  over the same `SexTiming.bit` values (0 = no contraception recorded). X
  keeps its meaning unchanged: full intercourse with ejaculation into the
  vagina. The column `sex_contraception_timings` sits next to `sex_timings`
  with the same engine `CHECK (… BETWEEN 0 AND 7)`; `sex_timings` is not
  widened.
- **Overlap is stored, not normalised.** A timing may carry both bits. There
  is no cross-column constraint, no constructor disjointness assert and no
  overlap sanitizer; both masks keep their bits through storage, export,
  import and the diary form.
- **O is generic and provisional.** O means any measure intended to prevent
  conception — condom, pill, IUD, patch, ring, implant, diaphragm, other, and
  also petting, Karezza, coitus interruptus. The method itself is not
  modelled; notes or a custom category carry it. The generic glyph is
  provisional because the book distinguishes the methods symbolically (see
  the open question below).
- **The input row is default-off and dependent.** `DiaryTrack.sexContraception`
  defaults to false and only shows its second timing row while the sex
  section is tracked. The settings switch is a sub-option under the sex
  switch and is disabled while sex is off; turning sex off keeps the stored
  sub-option, and hiding the row never clears a stored mask (view-only
  hiding, the same rule as every other track item).
- **One glyph authority, X precedence on the chart and PDF.** The shared
  mapper `chartDayMarks` chooses one glyph per timing: X when the full bit is
  set, else O when the contraception bit is set, else no slot. Screen and PDF
  render that glyph; neither spells X or O itself. An overlap therefore shows
  X on both surfaces while the stored data keeps both masks. Rationale: full
  intercourse is more likely to cause pregnancy than a contraception-covered
  act, so the more consequential observation wins the pixel; the diary form
  and the stored data stay lossless.
- **The export key is additive; the schema version stays 6.** The sparse
  writer emits `sex_contraception_timings` only when non-zero. The reader
  applies the same lenient int-in-0..7 rule as `sex_timings`: a missing key,
  a non-int, a negative or out-of-range value collapses to 0 and never kills
  the row. Older documents and full maps stay valid; older readers ignore the
  unknown key. The onboarding sparse projection drops a neutral (0) key.
- **Drip mapping.** Partner sex with any contraceptive-method column maps to
  O at the middle time of day (drip carries no time of day), with full
  intercourse at 0; partner sex with no method flag maps to X; solo and
  method-only rows stay note-only with both masks at 0. `sex.none` is a
  method-radio answer and is not read for the mask; in the malformed
  `none + method` case the method wins. The method name stays in the rescued
  `[sex]` note line.
- **Naming: “contraception”, not “protection”.** O names everything intended
  to prevent conception; “protection” would suggest STI protection and
  overlaps with the app's other uses of the word. The German UI uses
  „Verhütung“. The field, column, export key and glyph constant all follow
  this name.

## Consequences

- Storage gains one NOT NULL DEFAULT 0 column in schema version 16: a v15 →
  v16 `ADD COLUMN` and a pre-v12 table-recreation entry. Existing rows read 0
  and need no data conversion.
- The masks are only meaningful together: a consumer that reads one must not
  assume the other is 0. Chart and PDF are the only places that resolve the
  overlap; every other surface (export, import, diary form, converter) keeps
  both values.
- The generic O cannot be split retroactively by method. If INER later
  requires the book's per-method symbols, the stored mask still says only
  “contraception happened here”; the method would have to come from notes,
  custom categories, or a new field decided then.
- Because the mapper is the single glyph authority, an INER-driven change to
  the symbol is a one-line change there plus the legend wording; screen and
  PDF follow automatically.
- The export stays schema version 6. A pre-feature v6 reader silently ignores
  the new key (the same additive rule as the Muttermund fields), so no data
  is lost in either direction.

## Open question (`TODO(user-review)`)

- **Generic O vs. the book's method symbols.** The book lists four distinct
  contraception symbols (○, Ⓐ, Ⓜ, Ⓕ) plus X on p. 63, while the app stores
  and renders one generic O. Questions for the INER experts: (a) is a generic
  O acceptable for the INER-compatible mode, or are the method-distinct
  symbols required to conform? (b) does the INER form's instruction name a
  table number for these symbols, and if so which printed table/page — the
  repository's verified citation is the p. 63 body text, and „Tabelle 12“,
  S. 62 is the illness chart. Until answered, O stays provisional; a
  confirmation or rejection lands as an amendment/superseding ADR, and the
  single-glyph mapper is the change point.
