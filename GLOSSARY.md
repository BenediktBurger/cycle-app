# cycle-app

A local-first cycle-tracking app. This glossary covers the interchange
vocabulary around the app and its hosted converter.

## Language

**Onboarding conversion**:
Turning a **foreign tracker export** into an **app export document** for
import into the app.
_Avoid_: switching users, migration, import (for the hosted page)

**Offboarding conversion**:
Turning an **app export document** into an **analysis export** for use
outside the app.
_Avoid_: backup, export (for the analysis view)

**Foreign tracker export**:
A data file produced by another cycle-tracking app, used as the input to an
**onboarding conversion**.
_Avoid_: import file, CSV, foreign data

**App export document**:
The schema-versioned JSON document the app writes and reads; the only
restorable backup format.
_Avoid_: JSON dump, database export, backup file

**Analysis export**:
The zip of CSV tables and Markdown summary produced by an **offboarding
conversion**; readable and analysable, not restorable.
_Avoid_: backup, export

**Converter page**:
The hosted, client-side web page that performs **onboarding conversion** and
**offboarding conversion**.
_Avoid_: importer, exporter, web app

**In-app importer**:
An import path that runs inside the app (today: the drip CSV importer).
_Avoid_: converter

**Schema floor**:
The oldest **app export document** version the **converter page** emits;
currently 6. A request below the floor is rejected.
_Avoid_: minimum version, fallback schema

**Schema ceiling**:
The newest **app export document** version the **converter page** can emit;
currently 6.
_Avoid_: maxSchema

**maxSchema**:
The query parameter by which the app tells the **converter page** the newest
**app export document** version it can read. The converter emits at most
`min(maxSchema, schema ceiling)` and never below the **schema floor**.
_Avoid_: schema version, supported version
