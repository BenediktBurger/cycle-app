# ADR-0005: Storage drift/SQLite; encryption split native-SQLCipher vs. web-none

- **Date:** 2026-09-15
- **Status:** Accepted

## Context

Cycle data is highly sensitive personal data. Storage requirements: local-only
(no cloud, no analytics — req. 7), Android + iOS + web (web = iteration target,
ADR-0003), versioned schema migrations, typed queries, streams for reactive
UI. Candidates: raw SQLite helpers, drift (over SQLite), Hive/Isar-style
NoSQL, plain JSON files.

Encryption: on native mobile, at-rest encryption of the DB is highly desirable
(SQLCipher). On web, there is **no equivalent** for a transparently encrypted
browser-local database (IndexedDB/OPFS-backed storage cannot be
SQLCipher-encrypted; a WASM SQLCipher would still leave browsers' storage
plumbing uninitialized outside our control and is out of scope).

## Decision

- **Storage: drift (SQLite)** — type-safe, works on Android/iOS/web/desktop,
  built-in versioned migrations; native SQLite via `sqlite3_flutter_libs`;
  on web drift's `WasmDatabase` (IndexedDB/OPFS-backed). The DB lands in
  Phase 2; the M1 app shell intentionally runs **without** a database.
- **Encryption plan is a documented split, not symmetric:**
  - **Native (Android/iOS): SQLCipher later**, via `sqlcipher_flutter_libs`
    — deliberately **kept OUT of the M1 pubspec** (it arrives when encryption
    is wired up in a later milestone; adding it earlier would break the web
    build anyway since it is native-only).
  - **Web: no at-rest encryption** — a **documented limitation**. The browser
    environment is trusted as-is for the iteration target; mitigation is
    **PIN lock only on web** at app level (real password/biometric lock uses
    `flutter_secure_storage` on native later — req. 6, native/web asymmetry
    per ADR-0003).

## Consequences

- Pros: strongly typed schema, DAOs, migrations for schema evolution across
  milestones; one storage API for mobile and web; reactive streams map
  cleanly to Riverpod providers.
- WIP exception — destructive upgrades while the app is unpublished: until
  the first published release, every schema upgrade recreates the database
  from the current schema and discards all data (a change is just a
  schema-version bump). From that release on, upgrades must be real
  incremental migrations, one version step at a time, that preserve user
  data.
- Web limitation must be surfaced to the user visibly (PIN lock placeholder +
  docs), and it is acceptable because web is the **iteration target**, not the
  product's privacy guarantee — native mobile is where the real
  confidentiality bar applies and SQLCipher later meets it.
- The export/import feature (JSON in Settings) doubles as a user-controlled
  backup path, which also mitigates browser-storage risks on web. Export
  documents carry an explicit `schema_version` that is gated REJECT-first:
  entry rows are sparse from v6 on (neutral-valued keys omitted), so a ≤v5
  reader would silently drop every bleeding-free day of a sparse document,
  temperatures included — failing visibly with "unsupported schema_version"
  is preferred over losing data invisibly.
- Migration to SQLCipher later must include a data-remigration/story from
  unencrypted → encrypted DB (handled in the later milestone that introduces
  it, not swept under the rug).

## Amendment 2026-09-21: SQLite3MultipleCiphers instead of SQLCipher, always-on

**Status: Accepted (amends the encryption decision above; storage choice
unchanged).** The original text above is kept for the record; where it
conflicts with this amendment, the amendment governs.

Since this ADR was written, the `sqlite3` package (3.x) gained build hooks:
a pubspec-level user-define supplies **SQLite3MultipleCiphers** as the
SQLite library drift's `NativeDatabase` uses — no `sqlcipher_flutter_libs`
and no separate native plugin (the drift ≥ 2.32 pattern, documented at
[drift → platforms → encryption](https://drift.simonbinder.eu/platforms/encryption/)).
SQLCipher is no longer supported with a straightforward setup in that
toolchain.

Decision change:

- **Native (Android/iOS): at-rest encryption is always-on.** There is no
  settings toggle and no opt-out. `lib/db/database_opener.dart` applies the
  key via `PRAGMA key` in the native database's `setup`, before drift
  issues any statement, and verifies the cipher build's presence on every
  open (`PRAGMA cipher` empty → the open fails loudly, since the key would
  silently no-op on a SQLite build without cipher support).
- **Key: a random 32-byte value** (hex-encoded) stored in the platform's
  protected store via `flutter_secure_storage` (Android Keystore-backed
  storage / iOS Keychain) — see `lib/db/db_key.dart`. There is **no user
  passphrase**. Key-store failures are fatal at open time (the app must
  never fall back to an unencrypted database silently).
- **No migration shipped.** The feature landed pre-release, so there are
  no published devices to migrate: dev devices simply get a one-time
  app-data wipe (the old plaintext file is discarded, not re-keyed).
  From the first published release on, any change to the encryption setup
  needs a real migration story, like every other schema-adjacent change
  (see the WIP exception in the consequences above).
- **Web: unchanged — still unencrypted**, the documented limitation above.
  The hook user-define only affects the ffi/dart side, not the vendored
  wasm assets.
- **Residual risk (accepted):** the key is device-bound. A platform-level
  restore that carries the database file to a new device without the
  platform key makes that file permanently unreadable; losing or wiping
  the key store while the file survives has the same effect. The mitigation
  is the existing user-level **JSON export** (Settings), which remains the
  backup path for such cases.
- **Not yet verified:** the encryption feature has never run on a physical
  Android/iOS device (no device was available when it was implemented).
  On-device verification is pending: the key flow through the real
  `flutter_secure_storage` (Android Keystore / iOS Keychain behavior) is
  exercised only by host-side integration tests so far.

## Amendment 2026-09-22: first releases published — destructive upgrades no longer permitted

**Status: Accepted (amends the storage decisions above, including the
"WIP exception" paragraph in the consequences and the "No migration
shipped" paragraph of the 2026-09-21 amendment; encryption decisions
unchanged).** The original and amended text above is kept for the record;
where it conflicts with this amendment, the amendment governs.

The pre-release WIP exception has run out: the first versions of the app
are now published on GitHub, so real users' databases carry personal data.

Operative rule from now on: every schema upgrade (drift `onUpgrade`) is a
graceful, incremental migration — one schema-version step at a time,
preserving user data. Dropping and recreating tables / erasing the
database on upgrade is no longer an acceptable way to land schema changes,
regardless of the change's size or the schema-version distance it would
skip.

### Implementation note (same amendment): the mc engine is compiled, not downloaded

The user-define is realized as `source: source` with the
SQLite3MultipleCiphers amalgamation vendored under `native/sqlite3mc/`
(the package's default `sqlite3mc` source would download a prebuilt
library from a GitHub release at build time). The vendored build is
network-free and self-contained (no extra libraries), which also keeps
an F-Droid build-from-source recipe free of scanignore carve-outs
(docs/release.md Phase E). Provenance, licensing, and refresh steps:
`native/sqlite3mc/README.md`.

## Update 2026-09-25: bleeding column gets an engine-level CHECK; converter stays fail-loud

**Status: Accepted (owner decision 2026-09-25; refines the migration
consequence above).** The `bleeding` column's range guard lives at BOTH
the write and the read edge:

- **Write edge:** schema v12 adds the engine-level CHECK
  (`bleeding BETWEEN 0 AND 5`) via a table-recreation migration that
  preserves the rows and the day-keyed unique index. The CHECK is the
  corrupt-data guard for foreign data (e.g. a future import path);
  the other constrained columns already had it.
- **Read edge: unchanged.** The owner decision keeps the deliberate
  fail-loud `BleedingLevelConverter` — an unknown stored level still
  throws. There is NO read-side graceful degradation (no clamping, no
  mapping-to-nearest), not even during the migration: if a
  pre-existing out-of-range row exists in an old database, the table
  copy fails loudly and the open surfaces the error on the startup
  database gate, which is consistent with the fail-loud posture —
  such a row means the converter-driven streams were already broken.

## Update 2026-09-28: same storage situation on the public web demo

The web build runs as a
[public demo on GitHub Pages](0012-public-web-demo-github-pages.md).
Everything stated above about unencrypted web storage applies there too:
entries stay in the browser (OPFS/IndexedDB, unencrypted at rest in the
browser profile, readable by same-origin scripts), nothing is uploaded, and
the residual-risk acceptance for the demo is an owner decision recorded in
ADR-0012.

## Amendment 2026-10-12: the settings PIN-lock placeholder is removed

**Status: Accepted (amends the "Web limitation must be surfaced visibly"
consequence above).** The disabled "PIN lock" switch in the settings pane
was removed: a control that is visibly non-interactive signals a protection
that does not exist, and the at-rest limitation itself is unchanged and
stays documented here (and in the app's README/dev docs). The
user-facing lock story ("PIN lock only on web", the native
password/biometric lock) remains open and gets no placeholder surface in
the meantime.

## Amendment 2026-10-20: unencrypted web storage accepted for a supported target

**Status: Accepted (amends the web-encryption decision and the "web is the
iteration target" rationale above; the native always-on encryption of the
2026-09-21 amendment is unchanged).** The original text above is kept for
the record; where it conflicts with this amendment, the amendment governs.

Web storage stays **unencrypted** now that web is a supported target rather
than only an iteration target. The browser provides OPFS/IndexedDB as it
does for every site; the app adds no at-rest encryption on top.

Supported: data entry, statistics, the cycle view, PDF, JSON export/import,
and the installed PWA. Not guaranteed: Safari-tab durability, at-rest
encryption, sync, raw database-file copy, and background notifications.

- **No passphrase, no PIN, no unlocked-device warning.** The original
  "PIN lock only on web" mitigation is not a protection and was already
  removed (2026-10-12); this amendment rules out replacing it with another
  credential prompt. A tab left unlocked on a shared device therefore has no
  in-app guard beyond the operating system's screen lock.
- **Native encryption is unchanged:** Android/iOS databases stay
  always-on-encrypted with the device-bound key from the 2026-09-21
  amendment, with no settings toggle.
- **Exported JSON is plaintext on every platform**, web included — the
  export is a portable file, not an encrypted container, and it is the only
  backup path.
- **The risk is surfaced, not hidden:** onboarding states it on a web first
  start, the Settings web storage card reports the backend and the
  persistence state with a diagnostics copy, and the README documents the
  same limitation.
- **No migration and no schema change** accompany this amendment: no new
  drift columns, no schema-version bump, and existing browser databases are
  read as they are.

## Update 2026-12-03: the analysis export is not a backup

[ADR-0014](0014-hosted-converters-github-pages.md) adds an offboarding
converter that turns an app export document into CSV tables for analysis.
The JSON export remains the only restorable backup; the CSV/Markdown
analysis view is a convenience format, is not restorable, and carries no
new encryption guarantee.
