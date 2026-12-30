# Contributing

Contributions are very much appreciated — there are many ways to help, and
several need no code at all:

- **Translations** — add or improve strings in the `.arb` files
  (German-first with English mirrored).
- **Bug reports and feature suggestions**
- **Fixing texts** — wording, grammar, and clarity in UI strings and docs.
- **Improving the UI** — usability, layout, visual polish.
- **Implementing features**

Whatever you take on, a few expectations keep the project consistent; the
details live in [AGENTS.md](AGENTS.md). In brief:

- **Improvement notes have fixed destinations**: agent behavior you want
  changed → a rule in AGENTS.md; doubts about a decision → the ADR in
  question; actual work items → the backlog of
  [`docs/roadmap.md`](docs/roadmap.md).
- **Roadmap readiness**: only checkbox items (`- [ ]`) are ready to
  implement; plain bullets are under discussion — ask instead of guessing
  scope.
- **No work-package IDs** in code, docs, or tool/file names.
- **Run the full test gate** before you consider work done:
  `flutter analyze` and `flutter test --no-pub -r expanded`
  (why that reporter: [AGENTS.md](AGENTS.md); commands: section 4 below).

Setup path and daily commands below; open work is tracked in
[`docs/roadmap.md`](docs/roadmap.md), architecture decisions in
[`docs/adr/`](docs/adr/README.md). Release and publishing (local APKs,
F-Droid, Google Play) follow the runbook in
[`docs/release.md`](docs/release.md), with the decisions recorded in
[ADR-0009](docs/adr/0009-release-pipeline-and-signing.md). The app is under
Apache-2.0 (chosen 2026-09; final confirmation before the first Google Play
publishing still open — see the [`LICENSE`](LICENSE) file); contributions
are offered under that license only.

## 1. Install the Flutter SDK (stable channel)

The official quick-start guide at
<https://docs.flutter.dev/install/quick> is **the** source of truth for
installing the stable SDK. We do **not** require a specific folder — any
location works as long as `<sdk>/bin` is on your PATH — but we recommend
`~/flutter` as a typical path. Put the `PATH` export into your shell profile
(`~/.bashrc` / `~/.zshrc`) so it persists, then verify:

```sh
export PATH="$HOME/flutter/bin:$PATH"
flutter --version
```

`flutter doctor` will complain about missing Android Studio / Xcode etc. —
that is fine for the web iteration target. What you need for everything below
is only the Flutter SDK itself.

## 2. Platform scaffolding

`android/`, `ios/`, `.metadata` and the IDE module files exist at the repo
root (project name `cycle_app`). You do not need to regenerate them normally.

If platform files ever go missing or need (re)generation, run from the repo
root:

```sh
flutter create --platforms=android,ios --project-name cycle_app .
```

`flutter create .` **preserves already-existing files**, so it is always the
safe route.
Always run `git status` right afterwards.

## 3. Fetch dependencies and run

```sh
flutter pub get
flutter run -d chrome
```

`-d chrome` runs the app as a Flutter web app in Chrome — that is the
iteration/test target (see
[ADR-0003](docs/adr/0003-target-platforms-web-iteration.md)); the product
targets Android + iOS.

### Web assets (drift wasm database)

On web the app opens its database through drift's WebAssembly SQLite
(`WasmDatabase`). This needs two files **vendored into `web/`** (committed to
the repo so the build never depends on a CDN):

- `web/sqlite3.wasm`
- `web/drift_worker.js`

Both come from the [drift release]
(https://github.com/simolus3/drift/releases) tag matching the resolved drift
version (the constraint in `pubspec.yaml`, the exact version in
`pubspec.lock`). **When bumping drift, re-download both files from the new
release tag** into `web/` (names unchanged). They are referenced from
`lib/db/database_opener.dart` (`DriftWebOptions`); if they are missing from
a served build, the app shows the database error screen instead of silently
losing persistence. The persistence medium is picked per browser (OPFS when
supported, else IndexedDB) — data survives a normal page reload, but
clearing site data/private windows do not (expected browser behaviour).

### Android toolchain (required for releases — also for device iteration and local builds)

Only needed for running the app on an Android device or emulator — and
for building APKs locally, which includes the release builds themselves:
releases are built and signed on this machine (local build + sign; see
the per-release checklist in
[`docs/release.md`](docs/release.md)), so the
toolchain is **required for releases**. It stays optional for web-only
iteration (§3 above).

Android Studio is a valid alternative: it bundles its own JDK and installs
the Android SDK through its setup wizard (Settings → Languages &
Frameworks → Android SDK); `flutter doctor` picks both up automatically.
The leaner default is the command-line-tools route below (no IDE install).

1. **JDK 21.** Gradle 9.x refuses Java 25 (the system default here); install
   an LTS alongside it:

   ```sh
   sudo apt install openjdk-21-jdk
   /usr/lib/jvm/java-21-openjdk-amd64/bin/java -version
   ```

   Tell only Flutter about it (does not change the system default):

   ```sh
   flutter config --jdk-dir=/usr/lib/jvm/java-21-openjdk-amd64
   ```

2. **Android SDK, command-line tools** (no Android Studio needed):

   ```sh
   mkdir -p ~/android-sdk/cmdline-tools
   # download https://dl.google.com/android/repository/commandlinetools-linux_<ver>_latest.zip
   unzip commandlinetools-linux_*.zip -d ~/android-sdk/cmdline-tools
   mv ~/android-sdk/cmdline-tools/cmdline-tools ~/android-sdk/cmdline-tools/latest
   ```

   Add to the shell profile:

   ```sh
   export ANDROID_HOME="$HOME/android-sdk"
   export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
   ```

3. **SDK packages + licenses.** The platform/build-tools versions must match
   what the Flutter Gradle plugin selects (`flutter.compileSdkVersion`);
   check `flutter doctor -v` and install:

   ```sh
   sdkmanager --list | grep -E 'platforms;android|build-tools' | tail
   sdkmanager platform-tools 'platforms;android-<N>' 'build-tools;<N>.0.0'
   flutter doctor --android-licenses
   flutter doctor -v   # must show the Android toolchain without warnings
   ```

4. **Device.** Preferred: a real phone via USB (Developer options → USB
   debugging). Emulator alternative: create with `avdmanager`; usable speed
   requires KVM (`ls -la /dev/kvm`, `sudo apt install cpu-checker && kvm-ok`).

Gate for local builds: `flutter build apk --debug` in the repo root
succeeds. Release APKs additionally need the maintainer signing
provisioning (`android/key.properties`; the release build fails without
it so that a debug-signed release artifact can never be produced by
accident) — release signing is maintainer business —
[`docs/release.md`](docs/release.md), Phase C.

### Running on your own Android device

Set up the optional toolchain (subsection above) once. Once `flutter
devices` lists your phone (or emulator), you can run the app directly on
it:

```sh
flutter devices                        # connected devices / emulators
flutter run -d <device-id>             # debug build with hot reload
flutter run --release -d <device-id>   # closer to production behaviour (also needs the signing provisioning; a debug run avoids that)
```

To install without a running session, build an APK once and either install
via adb or sideload manually:

```sh
flutter build apk --release            # universal APK — requires the maintainer signing provisioning (android/key.properties); without it the build fails by design, use the debug variant for quick local testing
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

The universal APK is the simple one-file path for local testing. To build
exactly what a release ships, use the per-ABI splits instead:

```sh
flutter build apk --release --split-per-abi
# produces app-armeabi-v7a-release.apk, app-arm64-v8a-release.apk, and
# app-x86_64-release.apk in build/app/outputs/flutter-apk/
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Install the split APK matching your device (`arm64-v8a` for most phones;
check with `adb shell getprop ro.product.cpu.abi`) — it is smaller, and it
is what a release publishes: the release script copies these canonical
build files byte-identically under the download-friendly
`cycle-app-<version>-<abi>.apk` names before attaching them to the GitHub
Release (phase D of
[`docs/release.md`](docs/release.md) and its per-release checklist's
publish step have the details). The version-code
scheme behind the splits is described in
[`docs/release.md`](docs/release.md), Phase D "Numbers discipline".

Sideload without adb: copy the APK (the universal one, or the split APK
matching your device) to the phone (USB file
transfer, KDE Connect, …), open it with the file manager, and allow
"install unknown apps" for that app when prompted.

**adb over Wi-Fi (Android 11+):** enable *Developer options → Wireless
debugging* on the phone, then:

```sh
adb pair <ip>:<pair-port>   # pairing code shown under "Pair device with pairing code"
adb connect <ip>:<port>     # port from "IP address & port"
```

Phone and machine must be on the same Wi-Fi network. The pairing port and
the connect port are different numbers — both are shown on the Wireless
debugging screen. Pairing is a one-time step; the connect port changes
whenever wireless debugging is toggled or the phone reboots, so re-run
`adb connect` with the current port. Afterwards `flutter run -d
<device-id>` works over Wi-Fi as well.

## 4. Analyze, test, build

The local gate runs the same checks as
[.github/workflows/ci.yml](.github/workflows/ci.yml) — the two-layer local + CI
gate decided in [ADR-0006](docs/adr/0006-ci.md).

```sh
flutter pub get    # prerequisite of test runs (also runs gen-l10n)
flutter analyze
dart run tool/build_converters.dart
dart format --output=none --set-exit-if-changed .   # check-only
flutter test --no-pub -r expanded
flutter build web
```

Local runs keep package:test's default worker count so the machine stays
usable, while CI passes `-j "$(nproc)"` deliberately to use all cores.
All five checks must pass before you push. To fix formatting instead of
merely checking it, run a plain `dart format .` (only the check variant is
part of the gate).

`flutter build apk --debug` is available locally as well once the local
Android toolchain is green (§3 above, "Android toolchain") — the web build
remains the primary correctness gate until then.

**Linux note (database tests):** the drift tests under `test/db/` open the
real SQLite engine on the host. The `hooks: user_defines: sqlite3`
block in `pubspec.yaml` supplies that engine: the sqlite3 build hook
compiles the SQLite3MultipleCiphers amalgamation vendored under
`native/sqlite3mc/` (provenance and refresh steps in
`native/sqlite3mc/README.md`; no network needed — nothing is fetched
from a GitHub release at build time), so no `libsqlite3-dev` install is
needed — the system SQLite (which has no cipher support) is not used
for these runs. Two host-VM smoke scripts
execute core assertions without the test runner (useful when hunting
failures):

```sh
~/flutter/bin/dart run tool/db_smoke.dart            # schema/DAO/domain
~/flutter/bin/dart run tool/smoke_export_import.dart # export/import round trip
```

### Converter page preview

The hosted converter page is static; its Dart entrypoint compiles separately
from the app:

```sh
dart run tool/build_converters.dart
python3 -m http.server 8080 --directory build/converters
```

Open `http://localhost:8080/`. The build writes `index.html`, `styles.css`,
and `converter.js` to `build/converters/` (not committed). The page's static
contract runs with the normal suite; to check it alone:

```sh
flutter test test/tool/converters_page_test.dart
```

### Test layers

Pick the cheapest layer that can prove the behavior:

- **domain / db / pdf / tool unit tests** — pure logic, storage contracts,
  and export shapes. They are the cheapest layer per behavior, so they are
  the first choice; run them in a tight loop while iterating.
- **Widget tests** — wiring and interaction: a screen with its providers,
  then pump, tap, assert. Shared pump shapes live in `test/support/`; reuse
  [`chart_pump.dart`](test/support/chart_pump.dart) for the chart and
  [`cycle_list_harness.dart`](test/support/cycle_list_harness.dart) for the
  day list instead of mounting the shell.
- **One layout test per widget** owns geometry (sizes, offsets, ordering);
  the widget's other tests do not repeat it.
- **The full shell (`CycleApp`) is a thin integration tier** — navigation,
  lifecycle, hydration, and snackbar placement only.
- **Absence assertions are temporary** unless absence is itself the contract
  (privacy, permission, or no-network guarantee) — the rule and its wording:
  [AGENTS.md](AGENTS.md), "Tests".

## 5. JSON export/import limits

- **Export routes** — Settings → Export shows the whole document as
  copyable text on ALL platforms; a real save-as dialog additionally
  exists on every native target (the `file_picker` plugin — desktop file
  choosers and Android's SAF alike; web uses the browser download instead).
  On the native targets the system share sheet (via `share_plus`) stays
  available alongside the save dialog as a second hand-off.
- **Import:** paste the exported JSON into the settings import dialog, or
  pick a file — every platform except the bare stub offers the picker
  (web: browser file input; native/Android: `file_picker`, SAF-backed on
  Android). Merge policy: merges by
  (profile, day) with **overwrite** of conflicting days; known marks are
  skipped (idempotent); unknown profiles are re-created. A summary counts
  new/overwritten/skipped rows.
- The JSON document format is schema-versioned (`schema_version`); the
  codec and merge planner are pure logic under `lib/domain/export_import.dart`
  (unit-tested in `test/domain/`), the database adapter lives in
  `lib/db/export_adapter.dart`.

If `flutter analyze` or `flutter test` fails with hand-written code, please
report the full analyzer/test output back so issues can be fixed promptly.

## 6. Codegen and generated files

Two generators run on this repo, with opposite policies for their output:

- **Localizations** are regenerated automatically: `generate: true` in
  `pubspec.yaml` makes every `flutter pub get`/`test`/build run
  `gen-l10n` (configured via `l10n.yaml`, output under `lib/l10n/`), so
  the only sources you edit are `app_en.arb`/`app_de.arb` (wording rules:
  the Localization convention below). The generated files are
  **gitignored** — they appear freshly on every checkout — and a manual
  `flutter gen-l10n` is only the fallback when something wedges.
- **build_runner outputs** are **committed** and rebuilt by hand:
  `dart run build_runner build` after editing an annotated source —
  `lib/db/*.g.dart` from the drift table definitions, `lib/providers/*.g.dart`
  from the riverpod_generator annotations. Why committed at all: a fresh
  checkout must compile with no pub-dev round trip first, which the F-Droid
  build-from-source recipe ([`docs/release.md`](docs/release.md), Phase E)
  depends on — and CI and agent worktrees compile directly.

Stale committed output fails **silently** at compile time: worst case, a
new drift column is simply absent from the generated schema while
everything still compiles — riverpod's generated provider copies (source
hash, doc comments) drift just as invisibly. Regenerate in the same commit
as the annotation change and inspect the `.g.dart` diff; CI re-runs
build_runner and fails the gate on any diff.

## 7. Branch previews on the demo site

Any branch can be published as a web preview next to the released demo:

- In GitHub: Actions → "Pages branch" → Run workflow. The **branch dropdown
  selects what gets built** — pick the branch to deploy, not `main`
  (deploying from `main` republishes the development tier). Leave `mode` at
  `deploy`; `slug` is optional and only names the destination directory,
  never the source code.
- The preview appears at
  `https://BenediktBurger.github.io/cycle-app/branches/<slug>/` (slug
  defaults to the sanitized branch name).
- Deleting the branch removes its deploy automatically; to remove one
  manually, run the workflow with `mode: cleanup`.
- Design and ownership model (why two branches can't clobber each other's
  deploy): [ADR-0012](docs/adr/0012-public-web-demo-github-pages.md).

## 8. Dependency maintenance

Versions live in the `pubspec.yaml` constraints, `pubspec.lock`, and
[`tool/flutter-version`](tool/flutter-version); the procedures below describe
how to change them.

### Renovate vs local resolution

- Renovate updates direct pub dependencies and GitHub Actions.
- Renovate's pub lock-file maintenance is deliberately disabled
  ([`renovate.json`](renovate.json)): Renovate resolves with its own
  toolchain rather than the Flutter SDK pinned in `tool/flutter-version` —
  see [ADR-0006](docs/adr/0006-ci.md), "lockfile reproducibility under the
  pinned SDK".
- Direct-dependency Renovate PRs still re-resolve transitives with Renovate's
  toolchain, so re-resolve their lockfile locally under the pinned SDK before
  merge. CI's `flutter pub get --enforce-lockfile` is the backstop.

### Flutter SDK bump

1. Verify/switch to the `stable` channel, then `flutter upgrade` locally to
   the latest stable.
2. Put the bare `X.Y.Z` from `flutter --version` into
   `tool/flutter-version`. The parser accepts comment lines, but the last
   non-comment line must be bare `X.Y.Z`.
3. Update the pin before resolving, then run dependency resolution
   ("Lock-file maintenance" below) so the committed `pubspec.lock` is
   produced by the pinned SDK.

### Lock-file maintenance

1. Start from a clean branch.
2. `flutter pub outdated`
3. `flutter pub upgrade` (within the `pubspec.yaml` constraints).
   `--major-versions` covers direct dependency majors only and must not be
   expected to move transitive-only updates.
4. Review the `pubspec.lock` diff.
5. Run `dart run build_runner build` and commit any changed committed
   `.g.dart` outputs.
6. If the resolved drift version changes, re-download the drift web assets
   (`web/sqlite3.wasm`, `web/drift_worker.js`) from the matching drift
   release tag (§3, "Web assets").
7. Run the full local gate from §4 plus `flutter pub get --enforce-lockfile`
   (proves the lock installs under the pin).
8. When plugins or Flutter change, check the Android toolchain/build (§3).

### Environment SDK floor sync

Whenever the lockfile changes, mirror the lower bounds of the `sdks:` block
from `pubspec.lock` into the `environment:` lower bounds (`sdk:` and
`flutter:`) in `pubspec.yaml`, or set them deliberately higher for a
stricter support policy — never lower. `flutter pub upgrade --tighten` is a
different thing: it tightens direct package constraint lower bounds, not the
SDK floor.

### Transitive-only upgrades

In `flutter pub outdated`, an entry whose `Latest` is newer than its
`Resolvable` is constrained by a consumer package or the Flutter SDK; wait
for upstream or the Flutter upgrade. Avoid `dependency_overrides`
casually.

### When lock-file maintenance is required

Recently — merged through the normal branch/CI path — before a release,
after a Flutter pin bump, and when reconciling Renovate pub PRs. Do not do
lock-file maintenance immediately before a release.

## Conventions

- **Architecture decisions** get an ADR under
  [`docs/adr/`](docs/adr/README.md) — one numbered Markdown file with the
  sections Title / Date / Status / Context / Decision / Consequences; the
  status vocabulary (Accepted / Hypothesis / Proposed) is defined there.
- **Adding a persisted setting** (one row of the app_settings key-value
  table hydrated into a provider and written back on change) is
  deliberately boring — four steps, no schema change:
  1. `lib/db/settings_store.dart`: a `SettingKeys` constant, a typed
     persist helper, a `PersistedSettings` field and a `load()` decode
     case. The file header documents the per-key corrupt-row rule.
  2. `lib/providers/<feature>.dart`: declare an
     `@Riverpod(keepAlive: true)` notifier implementing `SettableSetting<T>`
     (the pattern is `LocaleNotifier` in `lib/providers/settings.dart`).
     `build()` returns the untouched sentinel the registrar's fill rule
     compares against, so pass that same value as `untouched:` in the
     registrar entry; `set(value)` is the single external write — hydration
     and the UI both call it.
  3. `lib/providers/settings.dart`: add ONE entry to the hydration registrar's
     table — hydration and write-through both follow it (`flutter analyze`
     catches type mismatches). Import the feature library there so the
     provider and its notifier are in scope, and add the library to the
     exports in `lib/providers.dart` unless it is already exported — callers
     reach providers through that facade.
  4. [`test/settings_persistence_test.dart`](test/settings_persistence_test.dart)
     is the pattern file: each persisted setting has a hydration case, a
     write-through case and — where relevant — a live-choice-precedence
     case there.
- **Localization** is German-first via `flutter gen-l10n` (`l10n.yaml`,
  `lib/l10n/`), with English mirrored. Add new UI strings to both
  `.arb` files: new keys start in `app_en.arb` (it is the gen-l10n
  template, so the fallback language is English), but the German wording
  is authoritative once translated — when the two languages diverge, fix
  German first and mirror the correction into English (see
  [ADR-0007](docs/adr/0007-language-policy.md) for the wording-authority
  clarification).
- **Package name** `cycle_app` is a placeholder ([ADR-0002](docs/adr/0002-package-name-cycle-app-placeholder.md));
  do not rely on it in code
- **NER vocabulary**: cite book rules by their German names from
  [`docs/NER/rules.md`](docs/NER/rules.md) and app behavior by the English
  conventions from
  [`docs/NER/app-conventions.md`](docs/NER/app-conventions.md). Do not
  introduce ad-hoc rule labels (plan-derived numbers or single letters for
  individual rules) in comments, tests, docs or UI strings.
- **Unresolved working assumptions** are marked in code and docs — in
  particular the open questions (`TODO(user-review)`) in
  [ADR-0008](docs/adr/0008-cycle-start-as-mark.md), the statistics
  bucket edges (`lib/domain/statistics.dart`), and the NER interpretation
  questions in
  [`docs/NER/app-conventions.md`](docs/NER/app-conventions.md) (the
  overall "Mode M" product shape itself is settled —
  [ADR-0001](docs/adr/0001-iner-mode-m-hypothesis.md), Accepted). Treat
  marked comments like `// TODO(user-review)` as questions to bring to
  INER experts, not as settled behavior.
