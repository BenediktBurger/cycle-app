# Architecture Decision Records

This directory holds the project's ADRs, numbered `0001`, `0002`, … .

Every ADR uses the same sections: **Title**, **Date**, **Status**, **Context**,
**Decision**, **Consequences**.

## Status vocabulary

A record is in exactly one of these states:

| Status         | Meaning                                                                                                                                                                                                                                                                                          |
|----------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| **Accepted**   | A real decision. The team/project treats it as settled; changing it requires a new ADR that supersedes this one.                                                                                                                                                                                 |
| **Hypothesis** | A **working assumption**, *not* a settled decision. It records a shape/posture under test that is explicitly not confirmed by external authority (e.g. INER experts) or by practice yet. Hypotheses are expected to change or be validated into an Accepted decision later, via a follow-up ADR. |
| **Proposed**   | Under discussion; not yet decided. Nothing depends on it in a guaranteed way.                                                                                                                                                                                                                    |

A status is never "silently downgraded": when a Hypothesis is validated (or
rejected), a new ADR is written that supersedes the old one and references it.
A promotion from Hypothesis to Accepted may also be made **in place**, however,
when the owner of the unanswered assumption settles it themselves — in that
case the status line must record the decision date and the decision-maker (as
[ADR-0001](0001-iner-mode-m-hypothesis.md) does), and any INER-validation
question remains visible wherever the ADR marks unresolved assumptions.

## Index

| ADR | Title | Status |
|-----|-------|--------|
| [0001](0001-iner-mode-m-hypothesis.md) | INER-compatible "Mode M" product shape | Accepted |
| [0002](0002-package-name-cycle-app-placeholder.md) | Package name `cycle_app` is a placeholder | Accepted |
| [0003](0003-target-platforms-web-iteration.md) | Web app as a supported secondary target (installed PWA, amended 2026-10-20) alongside Android + iOS; web also stays the iteration/test target | Accepted |
| [0004](0004-riverpod-flchart-flutter.md) | Riverpod for state management; fl_chart for the temperature curve | Accepted |
| [0005](0005-storage-and-encryption.md) | Storage drift/SQLite; native at-rest encryption always-on (SQLite3MultipleCiphers, amended 2026-09-21), web unencrypted | Accepted |
| [0006](0006-ci.md) | Automated verification — local testing AND GitHub Actions CI (analyze + test + build web) | Accepted |
| [0007](0007-language-policy.md) | Language policy — English code, multilingual app | Accepted |
| [0008](0008-cycle-start-as-mark.md) | Cycle start is a user-owned mark; bleeding only suggests | Accepted |
| [0009](0009-release-pipeline-and-signing.md) | Release pipeline — Android-first publishing, signing custody, store accounts | Accepted |
| [0010](0010-settings-key-value-table.md) | General settings persist in a drift key-value table (`app_settings`) | Accepted |
| [0011](0011-license-bundling.md) | License texts bundled as assets behind the in-app license page (package licenses auto-collected) | Accepted |
| [0012](0012-public-web-demo-github-pages.md) | Public web deployment on GitHub Pages — supported secondary target (amended 2026-10-20), docs landing at Pages root, app under /app/, shared origin accepted, iPhone check pending | Accepted |
| [0013](0013-custom-category-import-merge.md) | Imported custom category definitions merge into the stored ones (name-keyed, in place, label union, imported visibility wins) | Accepted |
| [0014](0014-hosted-converters-github-pages.md) | Hosted converters on GitHub Pages — foreign-tracker onboarding and analysis offboarding, same-origin staged, no in-app link yet | Accepted |
| [0015](0015-drip-structured-tokens-as-custom-categories.md) | Drip structured tokens become generated custom categories (amended 2026-12-19: ADR-0016 adds the native contraception mask) | Accepted |
| [0016](0016-contraception-timing-mask.md) | Contraception timings — sibling per-slot mask, generic provisional O, X precedence on chart/PDF, additive export key | Accepted |
