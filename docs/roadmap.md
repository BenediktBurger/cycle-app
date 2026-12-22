# Roadmap

**Open work only** — this is a to-do list, not a diary. What has landed is
git history; *why* it landed that way is in
[\`docs/adr/\`](adr/README.md). When an item is done, its checkbox gets
ticked only until it is folded into the next release note/commit — unchecked
items are the queue.

Work-package numbering comes from the internal plan file (ephemeral, not
versioned); the durable record of that numbering is git history, in the
commit messages tagged with it. Any legacy or remaining IDs are mapped
here and appear nowhere else: not in code comments, prose docs, or tool
names (see [`AGENTS.md`](../AGENTS.md)).

## Backlog — issues & improvements

Collector for real issues and improvement ideas that are not (yet) part of a
milestone or the internal plan. Readiness convention: **a plain bullet means
needs discussion** — not startable, the line states what must be resolved
first; **an unchecked checkbox means ready to be implemented** — an agent may
pick it up. When an item is done, it is **removed** from here, not ticked —
the sections above track planned work, git history keeps the record (see
[`AGENTS.md`](../AGENTS.md)).

### Bugs

#### Android

### Necessary

- **Files touched by the statistics work sit at their size limits**:
  `test/domain/statistics_test.dart` sits exactly at the 1200-line hard cap,
  and `test/domain/evaluation_test.dart` (2299),
  `test/domain/pdf_export_model_test.dart` (1258),
  `test/pdf/pdf_cycle_pages_test.dart` (2160) and `lib/pdf/cycle_pdf.dart`
  (1379) sit exactly at their allowlisted counts, so the next edit that
  would grow them needs a split-by-seam decision first; shrink-only edits
  are allowed. Needs discussion; not startable.

### Convenience

- **Diary icon pass** — decorative icons beside diary section headers and
  row labels only, never replacing labels or NER/book signs; the exact icon
  set must be proposed for approval first. Needs discussion; not startable.
- **Navigation and diary ordering review** — do only with a concrete
  problem, preserving NER/paper-sheet familiarity. Needs discussion; not
  startable.
- **Revisit app icon and branding** — once the temporary logo is replaced. Do
  not add this to `design/README.md`. Needs discussion; not startable.
- **Confirm or adjust theme tokens** — when INER replies with its official
  palette. Needs discussion; not startable.

### Deferred for later

- **In-app link to the hosted converter** — deliberately deferred; the
  converter is linked from the README and docs now, and from the landing page
  once the root site has been published. `pages.yml` normally publishes it on
  release or dispatch; the converter workflow normally writes only
  `converters/`, but its first bootstrap deploy (when `gh-pages` was absent)
  also creates the root landing page and `.nojekyll`. Adding the link makes
  `/cycle-app/converters/` permanent for every installed app version, so a
  later move needs a redirect. Revisit after the converter is public, the iOS
  Safari smoke test passes, and one real onboarding or offboarding cycle has
  been exercised. Needs discussion; not startable.
