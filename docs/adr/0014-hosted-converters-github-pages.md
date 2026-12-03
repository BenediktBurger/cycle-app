# ADR-0014: Hosted converters on GitHub Pages — foreign-tracker onboarding and analysis offboarding

- **Date:** 2026-12-03
- **Status:** Accepted
  (amends [ADR-0012](0012-public-web-demo-github-pages.md)'s origin and
  trust-boundary clause and clarifies [ADR-0005](0005-storage-and-encryption.md)'s
  web-storage/export note; the app remains network-free and the JSON export
  remains the only restorable backup)

## Context

The app is local-first and network-free. The release manifest carries no
`INTERNET` permission, the README states that the app is fully offline, and
the product vision rules out cloud, analytics, and network permissions
([ADR-0003](0003-target-platforms-web-iteration.md),
[ADR-0005](0005-storage-and-encryption.md)). Data leaves the app through the
JSON export/import path, which is also the only restorable backup, and
through the in-app drip CSV importer — a small pure-Dart mapper
(`lib/domain/drip_import.dart`).

Two user needs sit outside that path:

- **Onboarding:** users arriving from another cycle tracker need their
  foreign export turned into an app export document. Each in-app importer
  adds UI, localization, tests, and format-specific mapping debt to the app.
- **Offboarding:** users leaving the app for spreadsheet or notebook analysis
  need readable tables. The JSON document is complete but not convenient for
  that purpose.

A static, client-side converter page can serve both directions without
growing the app binary. The page is hosted on GitHub Pages next to the web
app. That placement brings the existing origin constraints into play:

- The Pages site uses the shared `BenediktBurger.github.io` origin.
  [ADR-0012](0012-public-web-demo-github-pages.md) accepts shared-origin
  scripts inside the trust boundary, and web storage is unencrypted and
  same-origin-readable ([ADR-0005](0005-storage-and-encryption.md)).
- A separate repository under the same GitHub account is **not** a separate
  origin. A converter page with JavaScript is therefore first-party code on
  the app's origin; it could technically read the web app's OPFS/IndexedDB.
  The page can be written not to, but that is a code property, not browser
  isolation.
- No second origin or custom domain is available for the current test-user
  stage. The converter is linked from the landing page, README, and docs
  only; no app version contains a link to it yet. The landing-page link goes
  live when the root Pages workflow (`pages.yml`) publishes the root site on
  release or manual dispatch. `pages-converters.yml` normally writes only
  `converters/`; on the first deployment, when `gh-pages` is absent, it also
  creates the root landing page (with the link) and `.nojekyll`.

The app's reader accepts exactly schema versions `{1 .. 6}` and rejects
newer documents (`lib/domain/export_import.dart`). Version 6 made entry rows
sparse, and the version bump is deliberately a loud gate: a ≤v5 reader would
silently drop bleeding-free days from a sparse document. A converter must
therefore not relabel a v6-sparse document as an older version. The current
writer version is 6.

## Decision

- **A hosted converter page** lives at
  `/cycle-app/converters/` on the existing Pages site. It is static and
  client-side: no server, no upload, no analytics, no third-party scripts or
  fonts. It handles two directions:
  - **Onboarding conversion:** a foreign tracker export becomes an app
    export document for import into the app.
  - **Offboarding conversion:** an app export document becomes a zip of CSV
    tables for analysis. The analysis export is explicitly **not** a backup;
    the JSON export remains the only restorable format.
- **Same-origin is accepted for the test-user stage, not claimed as
  isolation.** The page is first-party code on the app origin and is written
  without storage, `fetch`/XHR, WebSocket, or third-party resources, under a
  strict CSP. ADR-0012's trust-boundary acceptance covers it; a later move to
  a separate origin requires a new ADR and a static redirect at the old path.
- **The page discloses the situation in plain language:** the file is
  processed in the browser and not uploaded; the page is served by GitHub
  Pages, which sees technical connection data but not the file; the converter
  belongs to the same site as the web app and is written not to read its
  stored data; the app itself sends no data. The technical detail (same
  origin, no storage APIs, CSP) sits behind “Mehr erfahren” and in this ADR.
- **No in-app link for now.** Installed app versions do not launch the
  converter. The landing page, README, and docs link to it; the drip importer
  remains the offline path. Adding an in-app `url_launcher` link is deferred
  until a separate decision; the URL would become permanent for every
  installed app version, so the deferral is deliberate. The deferral is
  recorded in the roadmap backlog.
- **The first concrete converter is drip.** It reuses the pure Dart mapper
  `dripCsvToExportJson`; the page shell is a registry that can grow one
  mapper per foreign format. A generic CSV column-mapping UI is not part of
  this decision.
- **One mapper per foreign format.** Each foreign format has one pure Dart
  mapper, reused by the in-app importer and the converter page; no JavaScript
  reimplementation. The in-app drip card stays until a deliberate removal;
  removing the card must not remove the mapper or its tests, because the
  converter page needs them.
- **Schema contract.** The converter has a schema floor of **6** and a
  ceiling of **6** today. `maxSchema` is the app-supplied hint naming the
  newest app export document version the app can read. A missing or invalid
  `maxSchema` emits the floor (6); a value below the floor is rejected with
  an “update the app” message; a value at or above the floor emits
  `min(maxSchema, ceiling)`. The converter never writes an older shape to
  imitate compatibility: a v1-labeled sparse document is exactly the
  silent-loss case the v6 gate prevents. Offboarding accepts input documents
  `{1 .. 6}` because old exports exist; it does not emit them.
- **Offboarding output** is a zip containing `entries.csv`, `marks.csv`,
  `custom-marks.csv`, `methods.csv`, and a `README.md` data dictionary. The
  columns are decoded for analysis (numeric bleeding level, one boolean per
  disturbance and sex timing, stored mucus/cervix tokens, notes), not raw
  bitmasks. The README documents the mappings and the losses; the format is
  an analysis view, not a restorable backup.
- **Deployment is continuous but path-scoped.** A dedicated
  `pages-converters.yml` runs on pushes to `main` that touch converter
  sources and on `workflow_dispatch`; it shares the `pages-deploy`
  concurrency group and normally writes only `converters/`. On the first
  deployment, when `gh-pages` is absent, it also creates the root landing
  page and `.nojekyll`; the release deploy preserves `converters/` the way
  it preserves `branches/`. CI compiles the Dart entrypoint to JavaScript;
  the compiled file is not committed.
- **Discovery stays outside the app.** The landing page (once the root
  `pages.yml` deploy publishes it), README, `docs/converters.md`, and a
  cross-link from `docs/drip-import.md` point to the converter. There is no
  in-app link.

## Consequences

- The app stays lean: no new permissions, no new plugin, no converter UI in
  the binary. The drip importer keeps working offline, so no existing
  functionality is lost.
- The converter is inside the app origin's trust boundary. If the page or its
  deployment is compromised, same-origin code could read unencrypted web-app
  storage. The mitigation is first-party dependency-free code, no storage or
  network APIs, a strict CSP, and review of the converter deploy; it is not
  structural isolation. Moving to a separate origin is the structural fix.
- No in-app link means limited discoverability. That is accepted for the
  test-user stage and is the price of not freezing a URL that may move.
- A user on an app older than schema 6 cannot import the converter's output,
  but the page only knows that when the request carries `maxSchema` below 6
  (the app-supplied hint); only then does it tell them to update. Without
  the hint the page emits schema 6 and shows no warning, so an older app
  opening the plain URL gets no signal. Offboarding still reads their old
  exports.
- The analysis export is lossy by design: category definitions, future
  unknown keys, and anything a flat table cannot express are documented as
  losses. The JSON export remains the only backup, and the converter page
  says so.
- Per-tracker mappings live in documentation (`docs/converters.md`,
  `docs/drip-import.md`), not in this ADR. The ADR records the shared
  contracts; a new tracker adds a mapper and its fixtures without reopening
  the origin or schema decision.
- **Implemented 2026-12-03.** `pages-converters.yml` publishes the page at
  `/cycle-app/converters/`. The landing-page link ships with the root site,
  which `pages.yml` refreshes on release or dispatch; the README and docs
  links are in the repository. The in-app link stays deferred as decided
  above.
