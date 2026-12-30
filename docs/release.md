# Release & publishing runbook

Enactable companion to
[ADR-0009](adr/0009-release-pipeline-and-signing.md): commands, checklists,
and decision gates for getting the app distributed — local test APKs,
official F-Droid distribution (live), and Google Play; iOS later. Work items
point here from [`docs/roadmap.md`](roadmap.md).

Aim of this document: every step should be executable later *without*
re-deriving the reasoning. Reasons live in the ADR; this file is the how.

Routine distribution updates start at the per-release checklist immediately
below; one-time setup, decision gates, and deferred workstreams follow.

## Per-release checklist (every distribution update)

1. **Dependency-maintenance gate — lock-file maintenance is recent
   (manual)** — confirm the last lock-file maintenance was done some time
   before this release and merged through the normal branch/CI path, **not**
   immediately before the release. If it was not, stop: land it through the
   normal branch/CI path first rather than doing it on the release branch.
   Procedure and rationale:
   [CONTRIBUTING.md §8 "Dependency maintenance"](../CONTRIBUTING.md#8-dependency-maintenance).
2. **Pre-release upstream alignment check** — on an up-to-date `main`,
   before cutting the release branch, run the upstream-drift checker and
   confirm it reports aligned:

   ```sh
   git switch main
   git pull
   dart run tool/check_fdroid_upstream.dart
   ```

   Run it on `main` with a clean working tree (`git status` shows no local
   changes), not a feature or stale branch: the checker reads this repo's
   defining files from the checkout, so uncommitted changes alter the local
   result. Any upstream fix or refreshed pin it calls for must be merged to
   `main` before cutting the release branch.

   Equivalent: dispatch `.github/workflows/fdroid-upstream.yml` from `main`
   (also scheduled weekly), which checks the committed release inputs,
   writes drift to the job summary, opens or updates the
   `fdroid-upstream-drift` issue, and closes it once aligned.
   Exit codes: `0` aligned (review notes may still be listed), `2` drift
   detected with a report, `1` fetch/parse error (no drift report; resolve
   connectivity/upstream/parse first). Every finding carries
   commit-specific clickable GitLab links (metadata/buildserver files,
   commits, compare views) and, where a repo definition is involved, local
   `path:line` pointers. Findings that compare an explicit upstream
   literal against this repo's defining files are **mechanical mismatches**
   (checkout path, signing fingerprint, ABI output set and build count,
   recipe split versionCode mapping (per-ABI code with multiplier, one
   shared base per versionName), recipe literal Flutter/NDK hints when
   present, and explicit upstream JDK/NDK/Gradle/build-tools literals);
   `--refresh-pin` refuses to write
   while one exists. Other findings are drift findings that exit `2` and
   are non-mechanical, so reviewable and refreshable after review: upstream
   commit SHAs, buildserver file additions/removals, changed watched
   `buildserver/` file content (with pinned and current blob links plus a
   compare link), and recipe facts/build entries. The separate
   "Upstream review notes (informational, not drift)" section lists only
   implicit upstream toolchain choices and cases with no repo literal or
   recipe hint to compare; review them, but they are not drift.

   Fix every mechanical mismatch before refreshing: change the wrong side
   — this repo's defining file (`.github/workflows/release.yml` pins/drift
   guard, `tool/flutter-version`, `tool/release_fingerprint.txt`,
   `android/app/build.gradle.kts`, or the Gradle wrapper) or open an MR
   against upstream `fdroiddata` for the recipe. Once the upstream changes
   are reviewed and no mechanical mismatch remains, refresh the reviewed
   pin and commit it:

   ```sh
   dart run tool/check_fdroid_upstream.dart --refresh-pin
   git add tool/fdroid_upstream_pin.json
   git diff --cached tool/fdroid_upstream_pin.json
   ```

   Before committing, compare the written upstream commit SHAs with the
   SHAs you reviewed and review any additional written changes.

   The checker prints this command at the end of its report;
   `--refresh-pin` rewrites `tool/fdroid_upstream_pin.json` (reviewed
   upstream SHAs, buildserver file list, recipe facts) and prints what
   changed. It refuses to write while a mechanical mismatch exists (exit
   `2`), when the upstream recipe lacks a required top-level fact (exit
   `2`), or on fetch/parse errors (exit `1`), leaving the pin untouched.
   Defining-file pointers and the monitor live in the
   [F-Droid buildserver alignment invariant](#release-invariants--hard-gates-supporting-detail).
3. **Release branch + version bump (manual)** — cut the dedicated release
   branch off an up-to-date `main` and commit the version bump on
   it:

   ```sh
   git switch main
   git pull
   git switch -c release/vX.Y.Z
   ```

   Version bump: `version: X.Y.Z+N` in `pubspec.yaml` — always bump the
   versionCode `+N`; change the versionName `X.Y.Z` depending on the
   change — and commit it on the branch. The branch name `release/vX.Y.Z`
   triggers the Release workflow, and the download-and-sign script selects
   the run by exactly this branch.
4. **Changelog files (release notes, manual)** — for a **full (feature)
   release**, write the authoring changelog file
   `fastlane/metadata/android/<locale>/changelogs/<versionName>.txt`
   (versionName from pubspec, e.g. `0.2.5.txt`) for all locales present
   under `fastlane/metadata/android/`. Content: a short plain-text summary
   of what shipped (keep it ≤ 500 characters) — this file is the F-Droid
   store changelog and the basis for the Play release notes. Next to it,
   each locale carries the hand-maintained `changelogs/default.txt`, which
   the stores show for any versionCode without its own file; keep it short
   like the release entries. The store-facing filenames are versionCodes, so

   ```sh
   dart run tool/fdroid_changelog_links.dart
   ```

   generates the per-ABI versionCode entries (`N*10 + abiCode`, e.g.
   `71.txt` for build number 7 and armeabi-v7a) as relative symlinks to the
   authoring file. Skipping this step never
   reaches a tag: the download-and-sign script refuses to run when the
   changelog set is not complete at the run's commit. Store-metadata layout
   context: Phase E and
   [`fastlane/metadata/android/README.md`](../fastlane/metadata/android/README.md).

   For a **minor release** (bugfix-only, nothing note-worthy per version),
   skip the authoring file and the links run entirely — each locale's
   `changelogs/default.txt` is the whole F-Droid changelog set. Run
   `tool/download_and_sign.dart` with `--default-changelog-only` on the
   release branch: the changelog gate then verifies only `default.txt` per
   locale, and the decision travels in the handoff manifest
   (`defaultChangelogOnly`) — `tool/publish_release.dart` inherits it, so
   both helpers verify the same (narrowed) set. Do not run
   `tool/fdroid_changelog_links.dart` in this mode: it requires the
   authoring file, which is exactly the loud failure that catches an
   accidental full-release run.
5. **Push the branch → CI builds unsigned (NO tag exists yet)** —

   ```sh
   git push -u origin release/vX.Y.Z
   ```

   The push triggers the
   Release workflow (`.github/workflows/release.yml`): the full
   correctness gate (analyze, format, test —
   [ADR-0006](adr/0006-ci.md) conventions), then the three **unsigned**
   per-ABI APKs built with plain `--split-per-abi` (no
   `--target-platform`) at the fixed checkout path (invariants below),
   uploaded as workflow artifacts `cycle-app-<version>-<abi>-unsigned`.
   The version in those names comes from the branch's `pubspec.yaml` —
   nothing is derived from a ref, because no tag exists at build time.
   Wait for the run to finish green (`gh run watch` or the Actions page).
   Reruns and rehearsals need no tag either: `workflow_dispatch` on the
   release branch is an ordinary full run, and when several runs exist
   for the branch the download-and-sign script picks newest-first — or
   explicitly via `--run-id <id>` (the re-attach path, step 8).
6. **Sign — download, validate, sign (`tool/download_and_sign.dart`)**;
   runs NO builds and NO tests —

   ```sh
   dart run tool/download_and_sign.dart vX.Y.Z
   # keystore password: the APKSIGNER_STORE_PASSWORD env var, or the
   # gitignored android/key.properties (the same file the Gradle release
   # signing reads; interactive apksigner prompting is not possible from
   # the script's process harness)
   ```

   On a minor release, run the same command with `--default-changelog-only`
   (mechanics: the changelog-files step).

   The artifact already passed the CI gate, so the script here is pure
   download, validation, and signing. It verifies the changelog files
   are complete at the run's
   head commit (GitHub API, loud gate — see the changelog-files step) before
   downloading anything. It downloads the three artifacts, re-checks each
   APK's
   embedded versionName (`X.Y.Z`) and versionCode (`N*10 + abiCode`, via
   `aapt`) against the requested version and the pubspec
   `version: X.Y.Z+N` **at the CI run's own commit** (fetched via the
   GitHub contents API — the local checkout may sit on any branch), and
   signs into the gitignored `build/gh-release/` under the publish names
   `cycle-app-<version>-<abi>.apk` — exactly the URLs the F-Droid
   metadata's `binary:` field downloads (Phase E). The signature comes
   from apksigner in build-tools within the major-version cap defined in
   `tool/download_and_sign.dart` (invariants below), with the v1 (JAR)
   scheme signed off on purpose — v1 would
   embed a randomized ECDSA signature inside the zip entries (the release
   key is EC) and defeat the determinism sanity, and v1 is unnecessary at
   minSdk 24 (Android 7+ verifies v2 natively). Every signature is
   verified against the pinned fingerprint in
   `tool/release_fingerprint.txt` (hard gate: mismatch = wrong key —
   never attach; the CI build's debug-keyed signature blocks are replaced
   during local signing), and one APK is signed a second time and compared
   with the staged one everywhere except the signing-block interior
   (determinism sanity,
   aborts on any other difference — byte-for-byte equality is not
   attainable given the ECDSA randomization above; identical ZIP content
   still is). Mismatched or corrupt
   artifacts abort before anything is staged. The script ends by writing
   the handoff manifest `build/gh-release/source.json` (the run id and
   head SHA the publish step will use) and printing the adb install
   lines below — it publishes nothing and opens no PR.
7. **Device install + DB-migration test** — the download-and-sign script
   printed the exact install commands, device-default ABIs first:

   ```sh
   adb install -r build/gh-release/cycle-app-<version>-armeabi-v7a.apk
   adb install -r build/gh-release/cycle-app-<version>-arm64-v8a.apk
   ```

   Run the Phase D upgrade test against the **previously installed
   release**, installing the newly signed device-matching APK from
   `build/gh-release/` over it with `adb install -r`. These CI-built,
   locally signed files are exactly what users download. The publish
   script (Publish step) runs
   only once this test passed — the break is a real script boundary, the
   checklist order is the run order (attach is reversible; a data-loss
   incident is not).
8. **Publish — tag + release + assets, atomically at the built commit
   (`tool/publish_release.dart`)** —

   ```sh
   dart run tool/publish_release.dart vX.Y.Z
   ```

   Optional rehearsal first: `dart run tool/publish_release.dart vX.Y.Z --dry-run`
   is print-only and computes REAL checksums from the
   staged APKs, so every printed `gh` command (the release-create with
   `--target`, or the `--clobber` re-attach, plus the PR payloads)
   comes with the exact hashes the real run will publish — nothing is
   uploaded or edited.

   A release that does not exist yet is **created** with one command
   that authors **the tag `vX.Y.Z` as well**:

   ```sh
   gh release create vX.Y.Z build/gh-release/cycle-app-<version>-<abi>.apk … \
     --repo BenediktBurger/cycle-app --target <the manifest's head SHA> \
     --generate-notes --notes-file build/gh-release/notes-vX.Y.Z.md
   ```

   The head SHA comes from the handoff manifest
   `build/gh-release/source.json` (written by the download-and-sign
   script from the resolved run — not re-resolved, so a newer run on the
   branch or a `flutter clean` cannot retarget the release), pointing at
   the exact commit the CI run built, so tag, release, and signed assets
   appear atomically and a failed publish leaves no dangling tag; the
   CI build stays the only thing a push triggers. The publish script
   re-checks the changelog files at the manifest's head commit (scope per
   the manifest) before touching the release. The notes body is three
   layers, top to bottom: the pinned fingerprint line plus one
   `APK SHA-256:` line per APK (the fingerprint is the trust anchor
   F-Droid metadata cross-checks, so it stays first); below it, the
   `## What's new` summary block — the text of the English (`en-US`)
   fastlane changelog at that same head commit, the authoring
   `<versionName>.txt` on a full release and the hand-maintained
   `default.txt` on a minor release — fenced by the
   `<!-- release-summary -->` … `<!-- /release-summary -->`
   HTML-comment markers; and GitHub's auto-generated changelog, which
   `gh release create --generate-notes` appends after this body. An
   already existing release is **re-attached** instead: the signed APKs
   are uploaded with `--clobber`, the fresh checksum lines are spliced
   into the existing notes body, and the summary block between the
   markers is replaced wholesale (a body predating the summary gets the
   block inserted after the checksum lines; everything else
   preserved). The re-attach path needs no tag
   delete/re-push games: re-sign from the original run via the
   download-and-sign script's `--run-id <original run>` (when the
   artifacts still exist) or re-dispatch a Release run on a release
   branch whose head is reset to the original commit, then run the
   publish script as usual.
9. **Web deploy to GitHub Pages (automatic)** — publishing the release in
   step 8 triggers the **Pages** workflow: it checks out the published
   tag, rebuilds the web app (same `tool/flutter-version` pin as the APK
   build), and publishes it under
   `https://BenediktBurger.github.io/cycle-app/app/`, so the released
   demo mirrors the shipped APK version with no extra operator step;
   the deploy replaces `app/` wholesale and the development deploys
   under `branches/` carry through untouched.
   Fallback for a failed run or a re-deploy: Actions → **Pages** → Run
   workflow, branch `main`, `ref` input = the published tag (or any
   tag, branch name, or commit SHA to publish that ref's build).
10. **Post-release PR into `development` (automated; verify it)** — after
   publishing (create or re-attach), the publish script opens the PR
   `release/vX.Y.Z` → `development` (title "Release vX.Y.Z") and queues
   its auto-merge. What the operator verifies:

   - **Merge commit, never squash or rebase** — the tag points at the
     release commit, which must stay an ancestor of `development`; F-Droid
     build-recipe metadata and the version bookkeeping pin that exact
     SHA, so a squash/rebase would leave the tag pointing at a SHA the
     history no longer contains.
   - **Auto-merge prerequisite:** switch on **"Allow auto-merge"** in the
     GitHub repo Settings (General → Pull Requests), otherwise `--auto`
     cannot queue the merge.
   - The `pull_request` trigger in `.github/workflows/ci.yml` vets the
     PR; `--auto` queues it until the required checks are green.
   - PR plumbing failures are **soft failures**: the release is already
     published, so the script prints the exact manual fallback commands
     (`gh pr create …` / `gh pr merge --merge --auto release/vX.Y.Z`)
     instead of aborting, and an "already exists" answer is handled
     leniently (it just ensures auto-merge).
11. **F-Droid distribution & verification (automatic build; verify)** —
   pushing the `vX.Y.Z` tag in step 8 is enough: the upstream `fdroiddata`
   metadata builds the three ABI splits from the tagged commit
   automatically (no per-release MR or `Builds:` edit). The operator
   verifies the post-release safety net:
   - the per-versionCode verification JSONs under
     `https://verification.f-droid.org/io.github.benediktburger.cycleapp_<versionCode>.apk.json`
     report verified for each shipped versionCode (`N*10 + {1, 2, 3}`);
   - the F-Droid package page and index show the new version.
   Silence is not success: if the new version does not appear, investigate
   the upstream build logs and metadata before assuming anything shipped.
   On a verification mismatch iterate on the CI side only (JDK /
   build-tools / NDK alignment; the `libdartjni.so` build-id diff is
   already suppressed — the Android Gradle config appends
   `-Wl,--build-id=none` to the jni plugin's CMake shared-linker flags, so
   only the remaining knobs above are open) and
   rerun the loop: re-dispatch → re-sign → re-attach → re-verify.
12. **Distribute & observe** — sideload to testers first; Play internal
   track when involved (its AAB is built locally,
   `flutter build appbundle --release`; no automated Play upload); F-Droid
   ships automatically once the build verifies. Confirm the store
   dashboards show the intended version; observe crash reports (Play) /
   F-Droid comments in the days after. Only point testers at the release
   once it is visible and the upgrade test is done. (Git history is the
   release diary; the roadmap stays a queue.)

### Release invariants & hard gates (supporting detail)

- **Signing fingerprint pin (`tool/release_fingerprint.txt`)** — the
  release-certificate SHA-256 is pinned in the committed file; the
  download-and-sign script refuses to attach any APK signed with another
  key, and the F-Droid
  metadata carries the same value (`AllowedAPKSigningKeys`). Custody
  rules: Phase C.
- **apksigner only from build-tools within the cap in
  `tool/download_and_sign.dart`** — a newer apksigner's signature cannot
  be handled by the F-Droid buildserver's signature copying, hence the
  hard cap defined there; the download-and-sign script resolves the newest
  qualifying directory under `$ANDROID_HOME/build-tools` and aborts loudly
  when none qualifies.
- **Keystore never on GitHub** — CI only produces debug-keyed artifacts
  via the Gradle signing gate's explicit `-PallowDebugSigning` opt-in
  (without it, a release build fails rather than silently falling back to
  the debug key; the fingerprint pin above is the real publish gate);
  apksigner replaces those signature blocks during local signing, so they
  never reach the published assets. Custody rules:
  Phase C.
- **Checkout-path invariant (byte-equality load-bearing for
  `libapp.so`):** the CI checkout path and the fdroiddata build path must
  stay identical. The fdroiddata recipe mirrors the checkout path defined
  in `.github/workflows/release.yml` (the checker derives it from that
  workflow's `PUB_CACHE`); any change of the CI workspace directory (e.g.
  a repo rename) must be mirrored in the same change to the fdroiddata
  recipe — and vice versa.
- **F-Droid buildserver alignment (upstream pin, live recipe)** — F-Droid
  builds from the upstream
  [`fdroiddata` metadata](https://gitlab.com/fdroid/fdroiddata/-/blob/master/metadata/io.github.benediktburger.cycleapp.yml)
  (auto-updated from tags) as the three-ABI splits defined by
  `android/app/build.gradle.kts`, with toolchain definitions in
  [`fdroidserver/buildserver/`](https://gitlab.com/fdroid/fdroidserver/-/tree/master/buildserver)
  (`Dockerfile`, `provision-apt-get-install`, `provision-android-sdk`,
  `provision-android-ndk`, `provision-gradle`). The checker compares the
  pinned upstream commit SHAs, buildserver file list, and recipe facts
  (`tool/fdroid_upstream_pin.json`) against live upstream, detects changed
  content in the watched `buildserver/` files at the pinned and current
  commits, and compares upstream against this repo's defining files
  wherever both sides state an explicit literal:
  `.github/workflows/release.yml` (JDK, NDK/clang drift guard, checkout
  path, `PUB_CACHE`), `tool/flutter-version`,
  `tool/release_fingerprint.txt` (recipe `AllowedAPKSigningKeys`),
  `android/app/build.gradle.kts` (ABI outputs/build count, split
  versionCode mapping, optional build-tools pin), and
  `android/gradle/wrapper/gradle-wrapper.properties`
  (Gradle distribution). Upstream implicit toolchain selections — Debian's
  default JDK package, NDK installed on demand via Flutter/Gradle,
  auto-installed build-tools, NDK-bundled clang — and recipe cases with no
  repo literal to compare have no literal to check and surface only as
  review notes in the "Upstream review notes (informational, not drift)"
  section, not drift. Changed watched `buildserver/` file content is a
  drift finding with pinned/current blob links and a compare link; it is
  not a mechanical mismatch, so it is reviewable and refreshable after
  review. Each finding carries commit-specific clickable GitLab links,
  plus local `path:line` pointers where a repo definition is compared, and
  the report ends with the exact refresh command.

  The scheduled `.github/workflows/fdroid-upstream.yml` workflow runs
  the checker weekly and on manual dispatch: it fetches the live upstream
  commits, the `buildserver/` file list, and the metadata recipe facts,
  compares them with `tool/fdroid_upstream_pin.json`, and on drift writes
  the report to the job summary, opens or updates an issue labelled
  `fdroid-upstream-drift`, and fails the job; an aligned run closes an
  open drift issue.

  **Refreshing the pin:** after reviewing the upstream changes behind the
  findings and fixing any mechanical mismatch (this repo's defining files
  or an `fdroiddata` MR), run
  `dart run tool/check_fdroid_upstream.dart --refresh-pin` and commit the
  refreshed `tool/fdroid_upstream_pin.json`. The checker refuses to write
  the pin while a mechanical mismatch exists (exit `2`), when the upstream
  recipe lacks a required top-level fact (exit `2`), or on fetch/parse
  errors (exit `1`), leaving it untouched; it never silently adopts a
  conflicting signing key or checkout path. Locally,
  `dart run tool/check_fdroid_upstream.dart` prints the drift report and
  exits `0` once the pin matches (`2` on drift, `1` on fetch/parse errors).

## Prepare Release

Preparing the first release to the different app stores.

### Where we stand

| Channel                      | Role                             | Blocked by                                                                  |
|------------------------------|----------------------------------|-----------------------------------------------------------------------------|
| Sideload APK                 | development/testing, demo builds | nothing (built on CI unsigned; signed + published locally via the two helper scripts)   |
| Google Play                  | primary store                    | Gate G3 (Phase F)                                                           |
| F-Droid (official)           | intermediate, possibly permanent | nothing (live: upstream metadata auto-builds from tags; operator verifies each release) |
| iOS (TestFlight → App Store) | deferred workstream              | macOS + Apple Developer Program (Phase G)                                   |

Phase A (Android toolchain), Phase C (signing), and Phase E (official
F-Droid distribution) are complete; Phase D is ongoing discipline.
One-time setup still open: Phase B's adaptive launcher icon and Phases
F, G behind their gates. Routine releases skip the
phases and follow the
[per-release checklist](#per-release-checklist-every-distribution-update)
**above**: push a `release/**` branch and CI builds the unsigned per-ABI
release artifacts; the local helper pair (`tool/download_and_sign.dart`,
then — after the mandatory device test — `tool/publish_release.dart`)
downloads, validates, and signs them with the release keystore, and
publishes tag + GitHub Release + assets plus the release-branch PR. The
release keystore never enters GitHub — CI only produces **unsigned**
artifacts (ADR-0009).

### Decision gates — resolve before the first Play upload

These are one-way doors; F-Droid already runs under the settled G1/G2
choices, and Play waits on the remaining gates below.

- **G1 — applicationId / namespace.** **RESOLVED:
  `io.github.benediktburger.cycleapp`** — the GitHub user "BenediktBurger"
  lowercased per reverse-domain convention. `org.iner.*` remains possible
  as a **one-way migration** (applicationIds are frozen after the first
  store upload; a move would need INER's explicit written consent and
  would orphan existing sideload installs unless staged carefully) — only
  if INER ever formally takes over publishing. See ADR-0009 §4.
  - Related: the app **display name** (what users see) is free to change at
    any time — it is explicitly **not decided** yet (working title
    "NER Cycle App" in the store metadata `title.txt` etc., shown to test
    users during testing). Do not treat the identifier as naming the
    product: the package name `cycle_app` remains an internal placeholder
    (ADR-0002) and does not affect the shown name.
- **G2 — license.** Chosen: **Apache-2.0** — the
  `LICENSE` file at the repo root carries the full text. F-Droid
  distribution runs under Apache-2.0; the residual **final confirmation
  before the first Google Play upload is still open** (Apache-2.0 is
  F-Droid-acceptable — a free-software license).
- **G3 — publisher/account shape.** Individual Play account first (ADR-0009
  §3). Open sub-question: EU DSA **trader status** for both stores (INER
  endorsement may make "trader" mandatory) and whether/when INER itself
  becomes the publisher of record. If an org registration (Play or Apple)
  becomes real: start the **D-U-N-S** application immediately — it is the
  long-lead-time item.
- **G4 — branding assets** (app name, icon, screenshots) — can be redone at
  will; not a true gate, listed here only because store listings need them.

### Phase B — application identity rename

Preparation principle (from [ADR-0002](adr/0002-package-name-cycle-app-placeholder.md)):
everything is coded against the placeholder `cycle_app`, so the rename is
mechanical. Current identity: `pubspec.yaml` is at `version: 0.1.0+1`
(`name:` stays `cycle_app` per ADR-0002; bump `+N` per distributed build —
per-release checklist); `applicationId` + `namespace` are
`io.github.benediktburger.cycleapp` in `android/app/build.gradle.kts`;
`MainActivity.kt` lives at
`android/app/src/main/kotlin/io/github/benediktburger/cycleapp/`
(manifest uses `.MainActivity` relative to the namespace); and the
manifest label is the direct string `android:label="NER Cycle App"`
(working title; no localized `strings.xml` resource), in
`android/app/src/main/AndroidManifest.xml`.

Remaining, in order — run the full test gate between sensible stages and
commit stepwise:

1. **Adaptive launcher icon** (replaces the default mipmaps): it must exist
   for any store listing; generate from a vector foreground + background
   (G4), e.g. via Android Studio once or an icon-generation tool.
2. **Before Play upload (hard deadline):** the identifier must be final —
   afterwards it is frozen (ADR-0009 §4).
3. iOS note (Phase G): reuse the exact `applicationId` string as the iOS
   bundle identifier.

Regression check after the rename: full analyze/test gate, then web build +
release APK both build.

### Phase C — signing

The release keystore is at `~/keystores/cycleapp-release.jks` (alias
`cycleapp-release`), and the signing wiring in
`android/app/build.gradle.kts` reads the gitignored
`android/key.properties`. **Release builds fail without that provisioning**:
the Gradle signing gate
raises instead of signing a release artifact with the debug key. The one
opt-in is `-PallowDebugSigning` (the release workflow's CI build passes it —
["Keystore never on GitHub"](#release-invariants--hard-gates-supporting-detail) explains how a
keystore-less CI run still produces publishable assets). The F-Droid
buildserver recipe passes the same explicit opt-in in its Gradle
invocation.

**Still outstanding before the first signed build:** fill the two literal
`CHANGE-ME` passwords in `android/key.properties` from the password
manager. Also check `storeFile` in `key.properties`: it must name the
keystore as an absolute path (outside the repo), and the signing gate
verifies the path exists at build time. The release certificate
fingerprint is pinned in the committed
`tool/release_fingerprint.txt`; the
[download-and-sign script](#per-release-checklist-every-distribution-update)
refuses to attach any APK whose certificate does not match that pin (see
the sign step of the per-release checklist), and the F-Droid metadata
carries the same value (`AllowedAPKSigningKeys`).

**Custody rules (ADR-0009 §2 — non-negotiable):**

- keystore file + `key.properties` **never** enter the repo
  (`android/.gitignore` already ignores `key.properties`, `**/*.keystore`,
  `**/*.jks`; store the keystore under `~/keystores` anyway, not inside any
  checkout);
- password + keystore backup file(s) into the password manager, **plus two
  offline encrypted copies** on separate media;
- a one-page "how to release from scratch on a new machine" note lives at
  the bottom of this file
  ([Fresh-machine recovery](#fresh-machine-recovery-the-handover-note)) —
  this is also the handover doc for a later INER takeover.

### Phase D — build, install, upgrade discipline

Build variants (from the repo root):

```sh
flutter build apk --release                 # universal APK — one file, quick for local tests
flutter build apk --release --split-per-abi # smaller per-ABI APKs — the shape the CI release build and the F-Droid recipe use
flutter build appbundle --release           # .aab for Google Play
```

Artifacts land under `build/app/outputs/flutter-apk/`: the universal
`app-release.apk`, and with `--split-per-abi` the three per-ABI APKs
`app-armeabi-v7a-release.apk`, `app-arm64-v8a-release.apk`, and
`app-x86_64-release.apk` (and `.../bundle/release/` for the AAB). The
universal APK stays valid for quick local testing; GitHub Releases attach
the three per-ABI APKs only.

Install on a device:

```sh
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

(the per-ABI APK matching the device; the universal APK installs the same
way via `app-release.apk` — see
[CONTRIBUTING.md](../CONTRIBUTING.md), "Running on your own Android
device", for which ABI a device needs).

**Upgrade test (mandatory for every distribution update, ADR-0009 §5):**

1. Install the previous released version (keep one APK of every release
   under `~/keystores`-adjacent storage or a release tag), open the app,
   enter representative data (bleeding, temperature, marks, journal).
2. `adb install -r` the new release **over it**.
3. Verify: journal/chart intact, schema migration ran, export → import
   round-trip still works (`tool/smoke_export_import.dart` mirrors this
   logic).
4. Only then ship.

**Numbers discipline: `version: X.Y.Z+N` in `pubspec.yaml`** — bump `+N`
for every distributed build (Play uses `N`; F-Droid's ABI splits derive
`N*10 + abiCode`).

- `X.Y.Z` is the **versionName** (the user-visible version string); `N`,
  the integer after the `+`, is the **base versionCode** — the only number
  stores, F-Droid, and fastlane changelog naming actually care about.
- The versionCode is monotonically increasing with every published version
  regardless the used versionName.
- How `N` flows: pubspec `+N` → Gradle's `flutter.versionCode` → the
  versionCode embedded in the APKs (wired as `versionCode =
  flutter.versionCode` in the `defaultConfig` of
  `android/app/build.gradle.kts`). The universal APK embeds **exactly
  `N`**; each of the three split APKs embeds `N*10 + abiCode` with
  abiCode 1 = armeabi-v7a, 2 = arm64-v8a, 3 = x86_64 — set explicitly by
  the abiCodes override (an `applicationVariants.configureEach` block) in
  `android/app/build.gradle.kts`; the universal APK has no ABI filter and
  is untouched by that block.
- The ABI splits and the versionCode offsets distinguishing them exist on
  request of the F-Droid maintainers — their ask for the official
  distribution shapes this scheme, not any Play requirement; pubspec's
  `+N` stays the single anchor for every consumer regardless.
- Equalities to maintain: `pubspec.yaml` is the single source — the
  upstream recipe is split-based and the three published assets carry the
  matching `N*10 + abiCode` versionCodes; the download-and-sign script's
  `aapt` validation (sign step of the per-release checklist) verifies each
  split APK's embedded versionCode against `N*10 + {1, 2, 3}`, and the
  pre-release alignment step checks the upstream metadata's recipe and
  version fields.
- The F-Droid recipe is split-based and anchors the per-ABI APKs, so the
  store-facing changelog files are matched per shipped versionCode
  `N*10 + abiCode` when the file exists — authored once as
  `<versionName>.txt` (the changelog-files step) and linked to the numeric
  names by `tool/fdroid_changelog_links.dart`. A versionCode with no file
  of its own shows the hand-maintained `changelogs/default.txt` instead:
  fastlane supply documents the fallback ("You can also provide default
  notes that will be used if no files match the version code by adding a
  `default.txt` file", fastlane supply docs, Changelogs section), and
  fdroidserver applies it for F-Droid ("Use default.txt as fallback
  changelog when inserting fastlane metadata", fdroidserver CHANGELOG
  2.2.0; MR !1240 closing issue
  [fdroid/fdroidserver#1061](https://gitlab.com/fdroid/fdroidserver/-/issues/1061)).
  This fallback is what a **minor release** can lean on: skip the
  authoring file and the links run and ship only default.txt
  (changelog-files step). Play is exempt on both counts: it
  consumes the AAB whose versionCode is the bare `N`, and its release notes
  travel through a Play-specific metadata tree at upload time — never the
  F-Droid fastlane tree, whose all-digits filenames are F-Droid
  versionCodes.

### Phase E — official F-Droid distribution (live)

F-Droid builds **from source** from the upstream metadata in
[`fdroid/fdroiddata`](https://gitlab.com/fdroid/fdroiddata):
`metadata/io.github.benediktburger.cycleapp.yml`. `AutoUpdateMode: Version`
with `UpdateCheckMode: Tags …` makes the buildserver add a `Builds:` entry
for each released `vX.Y.Z` tag automatically and build the three ABI
splits at the tagged commit; it verifies them against the GitHub Release
APKs named by the metadata's `binary:` URLs
(`https://github.com/BenediktBurger/cycle-app/releases/download/v<version>/cycle-app-<version>-<abi>.apk`)
using the pinned `AllowedAPKSigningKeys` fingerprint — so those upstream
APKs must stay byte-reproducible against the F-Droid build (see the
[per-release checklist](#per-release-checklist-every-distribution-update);
on a mismatch F-Droid silently skips publishing that version).
`pubspec.yaml` stays the single source of the versionCode, and the recipe
parses the Flutter pin from `tool/flutter-version` at the tagged commit —
a Flutter bump needs no `fdroiddata` edit.

- **Pre-release operator role:** run step 2 of the per-release checklist
  (`dart run tool/check_fdroid_upstream.dart`, or dispatch the scheduled
  `fdroid-upstream` workflow) and follow its report: fix mechanical
  mismatches in this repo's defining files or open an MR against upstream
  `fdroiddata` for recipe changes (typical reviewer asks: reproducibility
  notes, version-code scheme explanation), then refresh and commit the
  reviewed pin with
  `dart run tool/check_fdroid_upstream.dart --refresh-pin`.
- **Per-release operator role:** after publishing, verify the
  per-versionCode verification JSONs and the F-Droid package/index (step
  11 of the per-release checklist); silence means investigate, not
  success.
- **Store-facing metadata:** follows the fastlane/triple-T structure under
  `fastlane/metadata/android/<locale>/` — full/short description,
  changelogs per versionCode, text+image assets, German-first with English
  mirrored per the app's language policy. Every distributed version gets
  one changelog file per locale at release time (authoring and naming:
  changelog-files step; layout context:
  [`fastlane/metadata/android/README.md`](../fastlane/metadata/android/README.md)).
- **Local keystore:** remains authoritative for sideloads and Play;
  F-Droid's signature copying cross-checks the same fingerprint pinned in
  `tool/release_fingerprint.txt` and carried as `AllowedAPKSigningKeys` in
  the upstream metadata.

### Phase F — Google Play (after Gates G1 + G3)

1. **Account:** Play Console, individual account (G3). Budget one-time fee.
2. **Create the app entry** with the final applicationId — frozen from here.
3. **Signing:** first AAB upload enrolls Play App Signing; our upload key =
   the Phase C keystore. Back up the keystore *before* this point.
4. **Store listing (DE-first, EN mirrored):** title (App Store name is
   claimable — register the final name early once it exists), screenshots
   phone + 7", feature graphic, description, INER endorsement/logo per
   whatever agreement exists.
5. **Compliance:**
   - Privacy policy URL (needs a web address — the G1 domain naturally
     serves; GitHub Pages from this repo is an acceptable fallback).
   - Data Safety form: trivially "no data collected/shared" — no network,
     no analytics (verify against the dependency list before submitting!).
   - Content rating questionnaire; target-audience declaration (fertility
     awareness apps ≠ kids' apps, state 18+/ uninstructed accordingly).
   - EU DSA trader status per G3 outcome.
6. **Rollout:** internal testing track (self + testers, fast turnaround) →
   verify upgrade path → closed/open test if useful → production, staged
   rollout preferred (data-loss risk mitigation mirrors the Phase D
   discipline).
7. Per-release: version bump → `flutter build appbundle --release` →
   internal track first, production only after the device upgrade test.

### Phase G — iOS (deferred workstream)

Do **not** start until Android went through Phases B–F at least once.

- Prerequisites: macOS + Xcode (this Linux machine cannot build iOS),
  Apple Developer Program (annual fee), G1 (bundle id = same string),
  G3 analogs (Apple org account → same D-U-N-S number).
- Signing is account-based (certificates + profiles; reissuable) — lighter
  than the keystore story, but TestFlight/App Store review is stricter.
- Path: local build/test → TestFlight internal → external testers → App
  Store review. Prepare the App Privacy "nutrition label" and review
  answers from the same facts used for Play's Data Safety (fully offline
  app — consistent claims across stores).
- Health-adjacent app note: expect privacy/health scrutiny in review; the
  no-network/no-tracking story is the strongest card.

## Stakeholder branches (branch deploys on GitHub Pages)

Feature branches can be published as web deploys next to the released
demo ([ADR-0012](adr/0012-public-web-demo-github-pages.md), "Branch
deploys"): publish before merging, compare side-by-side, never disturb
the rest of the site — a deploy writes only its own branch's directory
under `branches/`.

**Owner setup when `gh-pages` does not exist (fresh setup, after
deletion, or a fork):** a push to `main` boots the whole site — the
**Pages branch** workflow finds no `gh-pages` branch and creates it in
one commit: the landing page at the root, `.nojekyll`, and the `main`
deploy. Then switch repo Settings → Pages → Source to
**Deploy from branch** (branch `gh-pages`, folder `/`), and protect
the branch against
accidental deletion with a branch ruleset without bypass actors
(Settings → Rules → Rulesets → New branch ruleset; target branches by
name `gh-pages`; status Active; only **Restrict deletions** enabled —
content stays unrestricted (see [ADR-0012](adr/0012-public-web-demo-github-pages.md))).
Actions-artifact and branch publishing are mutually exclusive;
afterwards the URLs stay the same (`/cycle-app/app/`,
`/cycle-app/branches/main/`, landing page at the root). `/app/` itself
stays absent until a release publishes (or the owner dispatches
the Pages workflow with `ref` — see the web-deploy step of the
per-release checklist), so the landing page's released-demo link 404s
until then.

Per branch:

1. **Publish** — dispatch the **Pages branch** workflow (Actions tab →
   Pages branch → Run workflow → select your branch; mode `deploy`).
   CI builds the web app with the deploy's base href and commits it to
   `gh-pages`. `main` needs no dispatch: every push to `main` redeploys
   `/cycle-app/branches/main/` automatically.
2. **Share the URL** — the slug is the branch name lowercased, every
   non-`[a-z0-9-]` character replaced by a dash, published at
   `https://BenediktBurger.github.io/cycle-app/branches/<slug>/`. Each
   deploy keeps its own browser storage, derived from that slug, so a
   branch demo is separated from the released app and from other
   branches; see the ADR's update.
3. **Clean up** — dispatch the same workflow with mode `cleanup`, or just
   delete the branch: the delete event removes `branches/<slug>/`
   automatically. Several deploys coexist under `branches/`; removing
   one leaves the others untouched.

## Fresh-machine recovery (the handover note)

For a later INER takeover or lost laptop — the minimum to rebuild a release
machine:

1. Flutter SDK + Android toolchain per
   [CONTRIBUTING.md](../CONTRIBUTING.md) (§1 and its "Android toolchain"
   section) — needed for day-to-day development and local builds; the
   release build itself runs on GitHub Actions (unsigned), so publishing
   depends only on a local Android SDK with build-tools within the cap
   enforced by `tool/download_and_sign.dart` (apksigner/aapt, resolved via
   `ANDROID_HOME`), an authenticated `gh`
   CLI, and the restored keystore below — not on a full local release
   build. No tag is needed to rebuild a release: dispatch a Release run
   (`workflow_dispatch`) on a `release/**` branch (or push the branch
   again), and the CI artifacts are there to download — the tag is
   authored only at publish time, by `tool/publish_release.dart`, at the
   head SHA the manifest from the download-and-sign script carries (see
   the publish step). A Flutter-version bump is a one-file edit: change
   `tool/flutter-version` (both CI workflows and the upstream F-Droid
   recipe read it; see the F-Droid buildserver alignment invariant).
2. Restore the **keystore** from the offline backup (custody rules, Phase C)
   — without the `.jks` no update can be signed for the installed base.
3. Recreate `android/key.properties` from the password-manager record
   (needed for locally signed release builds during development, not for
   the publish path).
4. Follow the per-release checklist above — its two-script flow
   (`download_and_sign` → device test → `publish_release`) is the same
   on a fresh machine; F-Droid metadata lives upstream in
   `fdroid/fdroiddata` (`metadata/io.github.benediktburger.cycleapp.yml`,
   separate git repo), Play listing lives in the console.

---

Related: [ADR-0002](adr/0002-package-name-cycle-app-placeholder.md)
(placeholder name), [ADR-0003](adr/0003-target-platforms-web-iteration.md)
(platform targets), [ADR-0006](adr/0006-ci.md) (CI scope),
[ADR-0009](adr/0009-release-pipeline-and-signing.md) (this document is its
enactable companion),
[ADR-0012](adr/0012-public-web-demo-github-pages.md) (the released demo,
its development mirror, and the stakeholder branch deploys are all served
from GitHub Pages).
