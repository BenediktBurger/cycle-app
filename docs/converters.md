# Hosted converters

**Status:** implemented; `pages-converters.yml` publishes it at
`/cycle-app/converters/` on the Pages site. The decision is recorded in
[ADR-0014](adr/0014-hosted-converters-github-pages.md).

The converter page is the browser-based home for data entering and leaving
the app in formats other than the app's own JSON. `pages-converters.yml`
publishes it at `/cycle-app/converters/`. It is linked from the README and
these docs, and from the landing page once the root site deploy (`pages.yml`,
release- or dispatch-driven) publishes that link. It is not linked from
inside the app (the in-app link is deferred;
see [ADR-0014](adr/0014-hosted-converters-github-pages.md)). The published
directory holds `index.html`, `styles.css`, and `converter.js`.

The page is static and client-side. It has no server, no upload, no
analytics, and no third-party scripts or fonts. The file the user selects is
processed in the browser; the page itself is served by GitHub Pages, which
sees technical connection data such as the IP address, but not the file.

## Two directions

- **Onboarding conversion** — a foreign tracker export becomes an app export
  document for import into the app.
- **Offboarding conversion** — an app export document becomes a zip of CSV
  tables for analysis. This is **not** a backup; the app's JSON export
  remains the only restorable format.

## Schema contract

- **Schema floor:** 6. The converter does not emit older document shapes.
- **Schema ceiling:** 6. It can grow, but only together with a new
  app-export version and its tests.
- **`maxSchema`:** the app-supplied hint naming the newest app export
  document version the app can read. It is not the writer version.
- Missing or invalid `maxSchema` → emit the floor (6).
- `maxSchema < 6` → reject with an “update the app” message.
- `maxSchema >= 6` → emit `min(maxSchema, ceiling)`.
- Offboarding accepts input documents `{1 .. 6}`; it never emits them.

The converter must not relabel a sparse v6 document as v1. Version 6 made
entry rows sparse, and the version bump is a loud gate because a ≤v5 reader
would silently drop bleeding-free days. A v1-labeled sparse document is
exactly that failure.

## Onboarding: drip first

The first concrete converter is the drip CSV export. It reuses the pure Dart
mapper `dripCsvToExportJson` (`lib/domain/drip_import.dart`) — the same
mapper the in-app drip importer uses. The mapped export document carries
drip's rescued structured choices as generated custom category definitions
and per-day `custom_marks` alongside entries, marks and methods, so they
import as editable custom marks in the diary (see
[docs/drip-import.md](drip-import.md)). The page shell is a registry for
one mapper per foreign format; a generic CSV column-mapping UI is not part
of this cut.

The page shows a summary before download:

- days read, empty days skipped, invalid rows;
- derived marks (the drip cycle-start replay and temperature exclusions);
- fields that cannot be carried (the drip mucus/cervix/bleeding exclude
  flags and the mucus-texture nuances).

The detailed drip mapping, including the open expert-review questions, is in
[docs/drip-import.md](drip-import.md). The converter page must not grow a
second, divergent drip mapper.

## Offboarding: analysis export

The output is a zip:

| File               | Rows                                          |
|--------------------|-----------------------------------------------|
| `entries.csv`      | one row per tracked day                       |
| `marks.csv`        | one row per analysis mark                     |
| `custom-marks.csv` | one row per day / category / label tick       |
| `methods.csv`      | one row per measurement-method snapshot       |
| `README.md`        | column dictionary, token mappings, loss notes |

`entries.csv` columns:

| Column                        | Meaning                                                                                        |
|-------------------------------|------------------------------------------------------------------------------------------------|
| `date`                        | `YYYY-MM-DD`                                                                                   |
| `bbt_c`                       | basal body temperature in °C, blank when not measured                                          |
| `measured_at`                 | measurement time of day as `HH:MM`, blank when not recorded                                    |
| `bleeding`                    | numeric level: 0 none, 1 spotting, 2 light, 3 medium, 4 heavy, 5 maximum                       |
| `disturbance_late_bed`        | `true`/`false` (app token `sp`)                                                                |
| `disturbance_frequent_waking` | `true`/`false` (app token `a`)                                                                 |
| `disturbance_alcohol`         | `true`/`false` (app token `alk`)                                                               |
| `disturbance_illness`         | `true`/`false` (app token `kr`)                                                                |
| `mucus_sign`                  | app token (`t`, `nothing`, `f`, `s`, `fs`, `a`), blank when not observed                       |
| `mucus_quality`               | app token (`w`, `mi`, `cr`, `kl`, `glb`, `g`, `ew`, `gl`, `fl`, `ns`), blank when not observed |
| `cervix_position`             | app token (`low`, `medium`, `high`, `veryHigh`, `unreachable`)                                 |
| `cervix_opening`              | app token (`closed`, `middle`, `open`)                                                         |
| `cervix_firmness`             | app token (`hard`, `halfSoft`, `soft`)                                                         |
| `pain_breast`                 | `true`/`false`                                                                                 |
| `pain_mittelschmerz`          | `true`/`false`                                                                                 |
| `sex_morning`                 | `true`/`false`                                                                                 |
| `sex_midday`                  | `true`/`false`                                                                                 |
| `sex_evening`                 | `true`/`false`                                                                                 |
| `notes`                       | free text, CSV-quoted                                                                          |

`marks.csv` columns: `entry_date`, `mark_type`, `author`. The mark vocabulary
is open; unknown future tokens pass through unchanged.

`custom-marks.csv` columns: `date`, `category`, `label`. An entry-less
category is one row with a blank `label`. The category definitions row is
not part of the export; only the ticks stored on days are. A label that was
defined but never ticked is therefore absent.

`methods.csv` columns: `date`, `method` (`vaginal`, `rectal`, `oral`,
`other`), `thermometer` (blank when none). Rows are state snapshots: the
latest row at or before a day is the method in effect for that day.

Loss notes that belong in the README:

- category definitions and unticked labels are not present;
- unknown future entry keys and unknown mask bits have no column;
- a generic `pain: true` from legacy documents has no B/M identity and is
  dropped by the app's own reader;
- the analysis export is not restorable; the JSON export is the backup.

## Content-Security-Policy

GitHub Pages cannot set response headers, so the page carries the policy in
a `<meta http-equiv="Content-Security-Policy">` tag. A meta-delivered policy
cannot enforce `frame-ancestors`; the page records that limitation instead
of claiming it as protection. `connect-src 'none'` blocks script-initiated
connections (fetch, XHR, WebSocket); it does not govern ordinary anchor
navigation. The page adds no third-party scripts, styles, fonts, or images.

## Deployment and verification

- The page is published by `pages-converters.yml` at `/cycle-app/converters/`
  on the existing Pages site. The root landing page is refreshed separately
  by `pages.yml` on release or dispatch.
- `pages-converters.yml` runs on pushes to `main` that touch converter
  sources and on `workflow_dispatch`; it shares the `pages-deploy`
  concurrency group and normally writes only `converters/`. Its path filter
  covers `lib/domain/**`, `tool/converters/**`, `tool/build_converters.dart`,
  `tool/flutter-version`, `pages/converters/**`, the pub files, and the
  workflow itself. When `gh-pages` does not exist yet, the first deployment
  also creates the root landing page and `.nojekyll`.
- `pages.yml` preserves `converters/` the way it preserves `branches/`.
- CI compiles the Dart entrypoint to JavaScript; the compiled file is not
  committed.
- Conversion logic is domain-tested: foreign export → document, document →
  tables, `maxSchema` behavior, version rejection.
- The thin web UI (file input, tabs, download) must be smoke-tested manually
  on desktop Chrome and iOS Safari before release; the checklist below is
  still open. The iOS download/share path is the part no unit test covers.

## Local preview

```sh
dart run tool/build_converters.dart
python3 -m http.server 8080 --directory build/converters
```

Open `http://localhost:8080/`. The build compiles
`tool/converters/main.dart` to `build/converters/converter.js` and copies
`index.html` and `styles.css`; `build/` is not committed. Locally the page
is served from the site root, so the links back to the app and the landing
page resolve only on the deployed site. Rebuild after changing the page,
the styles, or the entrypoint.

The static page contract is part of the normal test gate
(`flutter test test/tool/converters_page_test.dart`).

## Manual smoke checklist (pending)

The static tests cover the page source and the workflows, but the browser
UI still has to be checked by hand on desktop Chrome and iOS Safari:

- [ ] Drip onboarding: summary, JSON download, and import into the app.
- [ ] `example-cycle.json` offboarding: ZIP download and unzip.
- [ ] `?maxSchema=5` shows the update-the-app error; `?maxSchema=7`
  succeeds.
- [ ] CSP console is clean; no network requests beyond the page, JS, and
  CSS.
- [ ] The iOS Safari download/share path works.

## Deferred: in-app link

The app does not launch the converter. The drip importer in Settings remains
the offline path, so no functionality is lost. Adding an in-app
`url_launcher` link would make the converter URL permanent for every
installed app version; it is deferred until a separate decision. See the
[roadmap backlog](roadmap.md) for the proposed readiness gate.
