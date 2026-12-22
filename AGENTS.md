# AGENTS.md

Guidance for coding agents (and human contributors). Start with
[CONTRIBUTING.md](CONTRIBUTING.md) for setup, daily commands, and project
conventions; open work lives in [`docs/roadmap.md`](docs/roadmap.md),
decisions in [`docs/adr/`](docs/adr/README.md).

## Coding Style

- Write code that explains itself: good names, small functions, tight
  types. A comment is only for what a careful reader would otherwise
  misunderstand — a non-obvious constraint, a convention, a tradeoff, a
  danger. The test: if you cannot finish the sentence "without this
  comment, a reader would wrongly conclude …", delete the comment.
- A multi-sentence comment is a smell, and a multi-paragraph comment is
  not a comment at all: that explanation belongs in
  [`docs/dev-notes.md`](docs/dev-notes.md), the relevant ADR, or better
  names in the code — in that order of preference.
- **Don't copy local density.** An existing file's comment mass is not a
  precedent; while editing a block, delete comments that restate the code.
- **Never narrate a change.** Comments describe how the code behaves
  *now* — no "was/were removed/dropped", no "old" vs "new", no listing
  call sites. Git records the history; this applies to `reason:` strings
  on test assertions too.
- **Don't duplicate durable references.** Stated limitations and
  measurements live in [`docs/roadmap.md`](docs/roadmap.md); a code
  comment gets one line and a pointer, not the prose — and the same
  justification is not repeated at every occurrence, only where it isn't
  inferable from the code.
- **Never paraphrase user-facing copy.** A localized string is readable at
  its arb key; a comment restating its content goes stale with the next
  wording change.

## User-facing copy and UI

Target the primary audience in the
[Audience section](docs/product/vision.md#audience): non-technical women.
Write plain language, but keep NER terms exact — use
[`docs/NER/rules.md`](docs/NER/rules.md) and explain terms instead of renaming
them. Icon-only controls are fine only for universally understood icons with
an accessible label; domain or NER actions always carry a visible text label.
Keep the exported PDF compatible with the INER paper forms.

## NER vocabulary

Cite book rules by their German names from
[`docs/NER/rules.md`](docs/NER/rules.md) and app behavior by the English
conventions from
[`docs/NER/app-conventions.md`](docs/NER/app-conventions.md). Do not
introduce ad-hoc rule labels such as plan-derived numbers or single letters.

## Tests

Test the replacement behavior, not the removal. An absence assertion is
temporary scaffolding during a removal — delete it in the same change once
the replacement is covered. Keep an absence assertion only when absence is
itself the contract (privacy, permission, or no-network guarantee). Layer
choice and harness precedents: [CONTRIBUTING.md](CONTRIBUTING.md),
"Test layers".

Tests own behavior, not structure. A test name states the scenario and the
user-visible outcome; a failure names a behavior, not a widget or function.
In feature and widget tests, mount the feature with its real providers and
in-memory database; do not assert on private widgets, call counts, or
exact widget trees. Doubles are allowed only at a real I/O boundary
(platform channel, clock, network). Before writing a new `pumpWidget`,
extend the harness in `test/support/` instead of inlining another setup.

Never change an expectation and the implementation in the same commit
unless the expectation itself is the bug.

## Refactoring

A change either alters behavior or structure, never both. A structure-only
change passes without editing an existing assertion: it may add tests, but
adjusted expectations mean the change was behavioral. Keep the two in
separate commits, and split mixed PRs.

Name the cost before refactoring — a recurring bug class, a file every
change grows, or behavior reachable only through a full pump. A refactor
without a named cost is cosmetic; leave it. One seam per change, no
drive-by renames, and extracted logic moves to `lib/domain`, not to a
private helper in the widget file. Before restructuring a stateful screen,
pin today's behavior in characterization tests, quirks included.

## Module boundaries

- `lib/domain` is pure: no Flutter, `db`, `ui`, or `platform` imports.
- `lib/db` may import `domain`, never `ui`.
- `lib/ui` reaches persistence through providers, not `db` directly.
- `lib/pdf` reads `domain` models only.
- `lib/platform` hides plugin and OS seams behind stubs.

Files past roughly 800 lines need a cohesive reason to keep growing; past
roughly 1200, split by seam before adding to them. These are guard rails
against append-only agent growth, not style targets. Both rules are
enforced by `tool/check_layering.dart` and `tool/check_file_sizes.dart`;
their allowlists cover existing debt and may only shrink.

## Improvement notes: three destinations, never lost

Issues, dislikes, and improvement ideas go where they can actually take
effect, not into a generic pile:

- **Agent behavior you want changed** → a rule in **this file**. Do not
  backlog it — a backlog entry would let it recur instead of fixing it.
- **Doubt about a decision** → the ADR in question (unresolved assumptions
  are marked there, e.g. `TODO(user-review)`; they are questions for INER
  experts, not settled behavior).
- **Actual work items** (bugs, missing features, conveniences) → the
  `## Backlog` section of [`docs/roadmap.md`](docs/roadmap.md), grouped as
  bugs / necessary / convenience. No work-package IDs there: backlog items
  are not derived from the plan file. Necessary items take priority over
  convenience items unless the owner decides otherwise.
- **Backlog readiness convention**: a plain bullet means *needs discussion*
  — not startable; the line says what must be resolved first. An unchecked
  checkbox (`- [ ]`) means *ready to be implemented*. Agents pick work only
  from checkbox rows, never from plain bullets, and never by guessing the
  scope of an unclear item — asking or converting a bullet into a checkbox
  is the owner's job (except pure mechanical fixes, where the checkbox row
  itself states the caveat).

## Work-package IDs stay in docs/roadmap.md only

The internal plan file that defines the `WP1.x` / `WP2.x` numbering is
ephemeral and not versioned; [`docs/roadmap.md`](docs/roadmap.md) is the
single durable mapping of those IDs. Therefore:

- **Do not** put `WPx.y` identifiers in code comments, test headers,
  docstrings, `pubspec.yaml`, CI configs, commit-scoped prose docs
  (`README.md`, `CONTRIBUTING.md`), error messages, or tool/file names.
- Refer to work in plain language ("the drift database tests", "the Phase 2
  data-layer wiring") and link `docs/roadmap.md` when the schedule matters.
- Tagging a **commit message** `(WP2.1)`-style is fine — git history is
  milestone-appropriate context, source code is not.
- When an item lands, rewrite comments that deferred to it so they describe
  current behavior instead of the plan, and tick the roadmap checkbox only
  until the item is folded into history (see the roadmap preamble). The same
  applies to the backlog section: **done backlog items are removed** — the
  roadmap is a queue, git history is the diary.

## Running tests

In a fresh checkout or git worktree, run `flutter pub get` before any
`flutter`/`dart` command (`.dart_tool/` is not version-controlled). Edited
riverpod/drift annotations need the committed `.g.dart` outputs rebuilt
(`dart run build_runner build`) before the full gate; `.arb` edits need
nothing — l10n regenerates automatically — see [CONTRIBUTING.md](CONTRIBUTING.md),
"Codegen and generated files".

### Reusable worktrees

Numbered sibling worktrees are reused across tasks:
`../cycle-app-wt<NN>` (`wt1`, `wt2`, …). Check
`git worktree list` first and reuse the first free number; create a missing
one from the main repo with `git worktree add ../cycle-app-wt<NN> -b <branch>`
(branch name from the task, e.g. `wt/diary-tab-cleanup`). Never
clobber an occupied or dirty tree — report back instead. After creating a
fresh worktree, run `flutter pub get` there (see above) before any
`flutter`/`dart` command.

Run tests with `flutter test`; the default `compact` reporter redraws one
line with carriage returns, so captured agent logs end up mangled and
failures only surface in a summary at the end. Instead:

- **Iteration** (fixing one thing, fast loop):
  `flutter test test/domain/<file>_test.dart --fail-fast --no-pub -r expanded`
  (`--plain-name '<substring>'` or `--name '<regexp>'` to narrow further).
- **Full gate** before "done": run `flutter analyze`, then
  `dart format --output=none --set-exit-if-changed .`, then
  `flutter test --no-pub -r expanded` — drop `--fail-fast` here so the whole
  suite still runs. Add `dart run tool/check_layering.dart` and
  `dart run tool/check_file_sizes.dart`; they are cheap and catch the
  boundary and size rules below. All of these are judged by exit code only
  (the format check exits non-zero when any file would be reformatted).
  Before declaring done, also do the **comment self-review**: list every
  comment added in the change and name the misunderstanding it prevents (see
  Coding Style); delete the rest.
- **Judge by the exit code, not the text.** `flutter test` exits non-zero on
  failure; a green-looking log tail can still hide a failure (and packages
  like `libsqlite3-dev` missing on Linux fail the `test/db/` suite at load
  time, which only `expanded`/`json` output shows clearly).
- **Machine-readable results**: `--file-reporter json:<path>` plus
  `-r failures-only` — keep this for scripted parsing (counts, timings,
  failure attribution). `-r expanded -r json`? No: use one reporter for
  stdout and `--file-reporter` for the JSON file. `flutter test --machine`
  is a hidden legacy alias for `-r json` (it even prepends one non-JSON
  handshake line) — prefer `-r json`/`--file-reporter` directly.
- **Sandbox note (resolved)**: an earlier omac sandbox denied `flutter test`
  (loopback bind) — that restriction is lifted; run `flutter test` directly
  (see [`docs/dev-notes.md`](docs/dev-notes.md) for the dated lesson). The
  host-VM smoke scripts remain useful fallbacks when hunting failures:
  `dart run tool/db_smoke.dart` / `dart run tool/smoke_export_import.dart`.

## File roles

- `docs/roadmap.md` — the to-do list: open work only, no diaries.
- `docs/NER/rules.md` — the condensed book rule-set in German, one short
  statement plus a source line per rule.
- `docs/NER/app-conventions.md` — the app's evaluation and rendering
  conventions, implementation map, settled interpretations, the statistics
  ruling and the open NER questions.
- `CONTRIBUTING.md` — timeless setup and conventions; nothing
  milestone-specific.
- `docs/adr/` — one ADR per decision; unresolved working assumptions stay
  marked (e.g. `TODO(user-review)`) and are questions for INER experts, not
  settled behavior.
