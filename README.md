# NER Cycle App (Arbeitstitel)

[![GitHub Release](https://img.shields.io/github/v/release/BenediktBurger/cycle-app)](https://github.com/BenediktBurger/cycle-app/releases)
[![F-Droid Version](https://img.shields.io/f-droid/v/io.github.benediktburger.cycleapp)](https://f-droid.org/de/packages/io.github.benediktburger.cycleapp)
[![CI](https://github.com/BenediktBurger/cycle-app/actions/workflows/ci.yml/badge.svg)](https://github.com/BenediktBurger/cycle-app/actions/workflows/ci.yml)

<p align="center">
  <img src="design/logo.svg" width="200" alt="cycle-app logo">
</p>

---

## What it is

A local-first, open-source cycle app for **Android and iOS** (primary
targets) and the browser ([web app](#web-app), supported secondary
target), to track menstrual-cycle symptoms and evaluate them manually per
**NER rules (Rötzer), in the INER spirit**: the app computes and
visualizes, the user stays the decision-maker. The full posture is
described in [docs/product/vision.md](docs/product/vision.md) and
[ADR-0001](docs/adr/0001-iner-mode-m-hypothesis.md).

> **This app is in beta: the core is stable, the details still change.**
> Storage and evaluation logic are settled and no larger database changes
> are planned. Screens, controls, and features are still being revised and the
> final name, icon, and colour scheme are not decided yet. Data loss cannot
> be ruled out entirely, so export your data **regularly and before every
> update** — via Export in the settings screen. See
> [Backup, migration & recovery](#backup-migration--recovery).

## Screenshots

The current app — cycle chart and diary, shown in English to match the
en-US store listing:

<p align="center">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/01.png" width="270" alt="Cycle chart">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/02.png" width="270" alt="Diary">
</p>

## Installation (Android)

Install the app on an **Android** device — no Flutter SDK, no development
setup needed. (An iOS build does not exist yet.) The app is fully offline:
no network access, no analytics; all data stays on your device.

You can get it via one of the following methods:

- The easiest route is [F-Droid](https://f-droid.org/de/packages/io.github.benediktburger.cycleapp):
  install the app from the F-Droid client,
  and future updates arrive through the client as well.
- Download it here from GitHub and install it manually, see below.

### Manual Installation

Alternatively, download an APK from the
[GitHub releases page](https://github.com/BenediktBurger/cycle-app/releases).
Each release carries three release-signed APKs — one per device
architecture (ABI), named `cycle-app-<version>-<abi>.apk` where `<version>`
is the release's version number, e.g. `cycle-app-0.2.0-arm64-v8a.apk`. Pick
the one matching your phone:

- `cycle-app-<version>-arm64-v8a.apk` — modern phones (the right choice for
  most devices),
- `cycle-app-<version>-armeabi-v7a.apk` — older 32-bit devices,
- `cycle-app-<version>-x86_64.apk` — mainly emulators.

Not sure which? Check *Settings → About phone* for the processor
information, or — with the phone connected to a computer and
developer options enabled — run `adb shell getprop ro.product.cpu.abi`.
All three APKs are signed with the same release key. Every release note
lists each APK's SHA-256 checksum plus the signing certificate's SHA-256
fingerprint, so you can verify the download if you want to.

1. Download the APK matching your device (see above) from the latest release.
2. Open the downloaded file on the device.
3. Android will warn about installing apps from an external source
   (sideloading / "unknown sources") — accept it to continue.
4. Expect an additional "unknown developer" / "unsafe app" style
   Play-Protect remark: the app is signed with the project's own key.
   This is expected, not a sign that something is wrong with the file.

### Manual Updating

Download the most recent APK for your device's architecture (the same one
you installed before) from the releases page and install it over the
existing version. Because the signing certificate stays the same, Android
updates the app in place instead of treating it as a new install, and your
data stays. Export your data first anyway (Export in the settings screen —
see [Backup, migration & recovery](#backup-migration--recovery)).

## Web app

The **web app** is a **supported secondary target**: data entry,
statistics, the cycle view, PDF, and JSON export/import work there, and it
installs as a PWA. **Android and iOS remain the primary targets**; the web
app is a second way to use the same app, not a replacement for the native
apps.

The public deployment is at
[BenediktBurger.github.io/cycle-app](https://BenediktBurger.github.io/cycle-app/).
`/app/` mirrors the latest published release; `/branches/main/` is the
current development build, next to branch previews under
`/branches/<branch>/`.

Only the **installed** web app is the durable web mode. A normal Safari tab
is not guaranteed to keep its data: WebKit deletes script-writable storage
after seven days of Safari use without interacting with the site. Install
the app before entering real data — on iOS Safari via *Share › Add to Home
Screen*, on Android/Chrome via the browser's install action — and treat the
tab as a quick look, not as storage.

The JSON export in Settings is the **only backup** — on the web app as on
every other platform, with a default backup reminder of **quarterly**. There
is **no sync**: each browser and device keeps its own copy, and nothing
moves between deployments. The app does **not encrypt** browser storage:
anything that can read the browser profile can read the entries, and
exported JSON is plaintext.

All deployments share the `BenediktBurger.github.io` origin. Their storage
slots are separate, so the released app, the development build, and branch
previews never see each other's database — but same-origin scripts are
inside the trust boundary: a script served by another Pages project or a
branch preview under that origin could read this browser profile's storage.
The site stays static and free of third-party scripts for that reason. No
custom domain is planned.

The landing page there states the details.

## Example data

Sample files in [`examples/`](examples/README.md) — in the app's JSON
export format and some in the drip CSV format — can be loaded into the app
or the web app for a first look. Both import paths merge by date with an
overwrite policy, so don't import into a profile with real data without
exporting first.

## Import from drip

The settings screen can import a **CSV export of the drip cycle tracker**
(a sibling project): paste it anywhere (a file picker is offered on the
web). Rows merge into the main profile by date, with the same
overwrite-by-date policy as the JSON import. The mucus texture nuances are
lost, and symptom details without a stored field (the mucus, cervix, and
bleeding exclude flags) fold into the day's note instead. The full
per-day mapping, the merge policy, and the open expert-review items are in
[docs/drip-import.md](docs/drip-import.md).

## Converters (web)

The hosted [converter](https://BenediktBurger.github.io/cycle-app/converters/)
runs entirely in your browser and covers two directions:

- **Onboarding:** foreign tracker exports (currently drip) become an app
  export document for import into the app.
- **Offboarding:** an app export document becomes a zip of CSV tables for
  spreadsheet or notebook analysis. This is a convenience view, **not a
  backup** — the JSON export remains the only restorable format.

The page is static, uploads nothing, and loads no third-party scripts or
fonts. It is served from the same GitHub Pages origin as the web app and
states the privacy details there. The app itself stays network-free; there is
no in-app link yet, and the drip importer in Settings remains the offline
path. Details: [docs/converters.md](docs/converters.md) and
[ADR-0014](docs/adr/0014-hosted-converters-github-pages.md).

## Backup, migration & recovery

Backup, data migration to another device, and data recovery all happen
through **Export and Import in the Einstellungen (settings) pane — and
nowhere else**:

- Export regularly to a file you control (Einstellungen › Export) and
  import it on the target device to restore/re-migrate your data there.
- **Never copy the database file itself** (Android/iOS): there the database
  is encrypted with a device-bound key (see
  [ADR-0005](docs/adr/0005-storage-and-encryption.md)), so a copied file is
  unopenable data on anything else — not a backup.
- On the **web app** the browser storage (OPFS/IndexedDB) is not encrypted
  by the app, and exported JSON is plaintext on every platform — durability
  and same-origin caveats are in [Web app](#web-app).

Export/import is the only backup path on **all** platforms — web
included.

## Feedback

Found an issue or have a suggestion? Please open an issue at
[github.com/BenediktBurger/cycle-app/issues](https://github.com/BenediktBurger/cycle-app/issues)
— feedback is very welcome.

## Installation (Deutsch)

Deutsche Fassung des Wichtigsten für deutschsprachige Nutzer —
Installationsweg, Beta-Hinweis, Aktualisierung, Beispieldaten, Feedback.
Einzelheiten zur Sicherung:
[Backup, migration & recovery](#backup-migration--recovery) (auf Englisch).

Die App unterstützt die Beobachtung des Zyklus: Sie erfassen jeden Tag Ihre
Daten, und die App rechnet und zeigt an — sie schlägt nichts vor und
entscheidet nichts. Methodenkenntnisse (aus einem Lehrbuch oder einer
Schulung) sind Voraussetzung für eine zuverlässige Beurteilung.

**Beta-Hinweis:** Der Kern der App ist stabil — Datenspeicherung,
Datenmodell und Auswertungslogik sind gesetzt, größere Datenbankänderungen
sind nicht zu erwarten. Oberfläche und Bedienung werden aber weiter
überarbeitet, Funktionen kommen hinzu, und Name, Symbol sowie Farbschema
stehen noch nicht fest („NER Cycle App“ ist ein Arbeitstitel). Ganz
ausgeschlossen ist Datenverlust nicht — exportieren Sie Ihre Daten deshalb
weiterhin **regelmäßig und vor jedem Update** über den Export in den
Einstellungen; der Export ist auf allen Plattformen der einzige Backup-Weg
(Einzelheiten: [Backup, migration & recovery](#backup-migration--recovery)).

**Installation (Android):** Eine iOS-Version gibt es noch nicht. Am
einfachsten installieren Sie die App über
[F-Droid](https://f-droid.org/de/packages/io.github.benediktburger.cycleapp) —
Updates kommen dann ebenfalls über den F-Droid-Client.
Alternativ installieren Sie die App manuell.

### Manuelle Installation

1. Laden Sie die zu Ihrem Gerät passende APK von der
   [GitHub-Releases-Seite](https://github.com/BenediktBurger/cycle-app/releases)
   herunter. Jedes Release enthält drei APKs — eine pro Gerätearchitektur:

   - `cycle-app-<version>-arm64-v8a.apk` — moderne Telefone (die richtige
     Wahl für die meisten Geräte),
   - `cycle-app-<version>-armeabi-v7a.apk` — ältere 32-Bit-Geräte,
   - `cycle-app-<version>-x86_64.apk` — hauptsächlich Emulatoren.

2. Öffnen Sie die heruntergeladene Datei auf dem Gerät und bestätigen Sie
   die Warnung zum Installieren aus einer externen Quelle (Sideload /
   „unbekannte Quellen“).
3. Ein zusätzlicher Play-Protect-Hinweis („unbekannter Entwickler“) ist zu
   erwarten: Die App ist mit dem eigenen Schlüssel des Projekts signiert
   — das ist normal und kein Zeichen für ein Problem.

Beispieldaten zum Ausprobieren finden Sie unter
[`examples/`](examples/README.md) (auf Englisch).

### Manuelle Aktualisierung

Laden Sie die neueste APK für dieselbe Architektur herunter und
installieren Sie sie über die bestehende Version. Da der
Signaturschlüssel gleich bleibt, wird die App an Ort und Stelle
aktualisiert und Ihre Daten bleiben erhalten — aber: exportieren Sie
vorher (siehe Beta-Hinweis oben).

**Konverter (Web):** Der
[Konverter](https://BenediktBurger.github.io/cycle-app/converters/) läuft in
Ihrem Browser und wandelt Exporte anderer Zyklus-Apps (derzeit drip) in eine
Datei für diese App um; außerdem erzeugt er aus einem App-Export CSV-Tabellen
zur Auswertung. Er ist **kein Backup** — der JSON-Export bleibt der einzige
Sicherungsweg. Die Seite lädt nichts hoch und bindet keine
Drittanbieter-Skripte ein;
Einzelheiten stehen auf der Seite und in
[docs/converters.md](docs/converters.md). Der Drip-Import in den Einstellungen
bleibt offline verfügbar; einen Link in der App gibt es noch nicht.

Fehler gefunden oder Verbesserungsvorschlag? Bitte öffnen Sie ein Issue auf
[GitHub](https://github.com/BenediktBurger/cycle-app/issues).

## For developers

### Getting started

```sh
flutter pub get
flutter run -d chrome
```

Requires a Flutter stable SDK (any location with `<sdk>/bin` on PATH). See
[CONTRIBUTING.md](CONTRIBUTING.md) for the full setup, platform
scaffolding, and the analyze/test/build commands — notably
`flutter pub get` before `flutter test`.

### Tech stack

- **Flutter** stable (web as iteration target and supported secondary
  target, per [ADR-0003](docs/adr/0003-target-platforms-web-iteration.md);
  product targets Android + iOS)
- **flutter_riverpod** for state management
  ([ADR-0004](docs/adr/0004-riverpod-flchart-flutter.md))
- **drift / SQLite** for local-first storage
  ([ADR-0005](docs/adr/0005-storage-and-encryption.md))
- **`flutter gen-l10n`** for localization, German-first with English mirrored

### Project layout / docs

- [docs/product/vision.md](docs/product/vision.md) — product vision and
  requirements.
- [docs/adr/README.md](docs/adr/README.md) — architecture decision records
  (ADR-0001 … ADR-0014).
- [docs/dev-notes.md](docs/dev-notes.md) — operational lessons and how-tos.
- [docs/NER/rules.md](docs/NER/rules.md) — condensed book rule-set (German)
  with a source line per rule.
- [docs/NER/app-conventions.md](docs/NER/app-conventions.md) — the app's
  evaluation and rendering conventions, implementation map and open NER
  questions.
- [docs/roadmap.md](docs/roadmap.md) — open work / upcoming milestones
  (to-do list; history lives in git).
- `.github/workflows/ci.yml` — GitHub Actions CI: `flutter analyze`,
  `flutter test`, `flutter build web` (ADR-0006).

### Status

Working app: Tagebuch / Zyklus / Statistik / Einstellungen on a local drift
database, with JSON export/import; the UI is German-first with an English
switch, including the Mode-M marking UI (temperature-rise mark, mucus peak,
sicher unfruchtbare Zeit). Open work is tracked in
[docs/roadmap.md](docs/roadmap.md).

## License

**Apache-2.0**: the full text is in the [`LICENSE`](LICENSE) file at the
repo root. (The final license confirmation before the first Google Play
release is still open.)

One shipped asset carries its own license: the bundled Noto Sans Regular
font (used by the PDF export so note text renders beyond Latin-1) is
licensed under the SIL Open Font License 1.1 — see
`assets/fonts/LICENSE-NotoSans.txt`.
