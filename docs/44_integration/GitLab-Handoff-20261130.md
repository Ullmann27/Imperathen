# GitLab Nullstand CI — Übergabe vom 30.11.2026

## Implementierter Umfang

Die CI führt den vollständigen vorhandenen Workflow
`.github/workflows/fold7-city-apk.yml` aus Quellrevision
`d9cad7507ecd55beb8718e42c954c8b30d295785` auf dem tatsächlichen neuen
GitLab-Commit aus. Der Workflow ist mit SHA256
`8339b488c02edfbdd1e3d9bdd4840859c5ec166a0461b4d4889b1eeab7f8ce32`
gebunden. Seine Shellblöcke bleiben unverändert. Ein anderer Workflowinhalt
wird abgewiesen, bis seine Änderung bewusst geprüft und der Pin aktualisiert ist.

`GITHUB_SHA` wird ausschließlich als Kompatibilitätsvariable auf den aktuellen
`CI_COMMIT_SHA` gesetzt. Er muss mit `git rev-parse HEAD` übereinstimmen.
Die historische GitHub-Quellrevision wird getrennt dokumentiert. Somit bindet
der vorhandene Motion-/APK-Validator seine neuen Nachweise an den tatsächlichen
integrierten GitLab-Stand einschließlich der dort ergänzten Laufzeitdateien.

Der Adapter übersetzt nur diese Infrastrukturteile:

| Original | GitLab-Ausführung |
| --- | --- |
| GitHub checkout | Vorhandener, sauberer GitLab-Checkout; Projekt-ID und Commitprüfung |
| Workplace-Download | Exakte öffentliche Payloadrevision und identische bestehende GLB-Bytevalidatoren |
| Actions-Artefaktdownload | Vollständige, SHA256-gebundene Archive aus der eigenen Generic Package Registry |
| Vier geprüfte Stimmen | Unveränderter vorhandener `stage_voices()`-Validator mit einem explizit historischen Metadaten-Backend |
| GitHub Environment-Datei | Private temporäre Datei mit begrenzter Variablenauswahl; keine Shellauswertung ihrer Werte |
| Actions-Upload | GitLab-Artefakte mit Entwicklerzugriff und getrennter Kennzeichnung eines internen APK-Kandidaten |

Andere Actions, nicht implementierte Bedingungen und Shellausdrücke scheitern
geschlossen. Der Adapter führt keine bezahlte Sprach-/Modellgenerierung aus.

## Jobs und Gates

1. **`nullstand-source-contract`** prüft Adapterregression, tatsächliche
   Quellidentität, Inputlock, die fünf erforderlichen integrierten Workplace-
   Quelldateien, vorhandene Inputtests und Architekturindex.
2. **`nullstand-apk`** führt alle 28 Originalschritte des vollständigen
   Buildworkflows aus. Dazu gehören echte Modellstaging-/Blenderarbeit,
   Workplace- und Routenbake, aktuelle Dialogstaging-/Import-/Lipsyncmessung,
   alle unabhängigen Release-Gates, echte Vegetationsdarstellung, Signatur,
   Android-Export und APK-Inhaltsprüfung.
3. **`nullstand-visual`** führt die 16 Originalschritte der unabhängigen
   Bildprüfung aus: gleiche Quellrevision und Originalfamilien, tatsächliche
   Godot-Framebuffers in `high` und `very_high` an denselben drei Standorten.
4. **`nullstand-report`** prüft beide aktuellen Jobergebnisse und den
   vollständigen APK-Bytehash erneut. Fehlende, fehlgeschlagene oder zu einem
   anderen Commit gehörende Belege führen zu einem fehlgeschlagenen Bericht.

Die 15 unveränderten unabhängigen Release-Gates sind `city_routes`,
`quarter_graph`, `quarter_buildings`, `voice_coverage`, `voice_lipsync`,
`real_assets`, `real_walk`, `youth_mocap`, `i02_props`, `city_crowd`,
`city_surface`, `portico_walk`, `native_core`, `engine_full` und
`motion_quality`. Der Originalblock versucht alle diese Gates, auch wenn
eines davon scheitert. Der vollständige Engine-Lauf wird ohne `--only`
und mit `IMPERATHEN_FULL_ASSET_ACCEPTANCE=1` ausgeführt.

Es gibt keinen Snapshot-Export, kein Abschwächen der Prüfgrenzen und keine
generierten Motion-Abnahmen. `quality/motion_reviews.json` war in der
geprüften Ausgangsrevision leer. Das bleibt eine echte Exportblockade,
bis erforderliche tatsächliche und quellengebundene Abnahmen vorliegen.

## Eingänge und Herkunft

### Workplace-Originale

Öffentliche, fest gebundene Payloadrevision:
[`0a03eabc017ae9efad03f25adec10de4c4d9f0b0`](https://github.com/Ullmann27/Imperathen/tree/0a03eabc017ae9efad03f25adec10de4c4d9f0b0/prototype/assets/architecture/workplaces).

| Datei | Bytezahl | SHA256 |
| --- | ---: | --- |
| `valdora_taberna_01.glb` | 27.904.796 | `7eeaf093535b5b2bd783a4f50f849af3fab1328ec9b2e755aaad451d8b360376` |
| `valdora_fabrica_01.glb` | 24.344.064 | `2d98af223b3797a6e4e6484161378f4d1de3b884fe80e01f2bf47f3922bac3d3` |

Bestehende abweichende Originale werden weder überschrieben noch als passend
akzeptiert. Beide Dateien werden vor dem ersten Schreibvorgang vollständig
validiert. Der vorhandene Bakevalidator prüft anschließend weiterhin die
tatsächlichen Geometrie-, Kollisions- und Ausgabebytes.

### Spracharchive und unveränderte API-Metadaten

`tools/ci/gitlab_inputs.lock.json` enthält 42 vollständig gebundene Antworten:
32 Original-ZIPs, fünf ursprüngliche Runobjekte und fünf vollständige
Artifact-Listings. Alle Einträge besitzen feste URLs, Bytezahlen und SHA256.
Nur HTTPS-URLs der Generic Package Registry in GitLab-Projekt `89577832`
sind zulässig. `latest`, abweichende Projekte, Zugangsdaten in URLs,
Queryparameter und Pfadtraversal werden abgewiesen.

Paketbasis:
`https://gitlab.com/api/v4/projects/89577832/packages/generic/imperathen-voice-inputs/20261130-d9cad750/`

Die Transportmigration wurde durch den getrennten
[Job 18473378394](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18473378394)
in [Pipeline 3130226339](https://gitlab.com/Ullmann27/Imperathen/-/pipelines/3130226339)
veröffentlicht. Dessen vollständiger Hashreadback meldete
`VOICE_INPUT_PUBLICATION_PASS 42 14155546`. Das ist ein Übertragungsnachweis,
keine aktuelle Spiel- oder APK-Abnahme.

Der Vier-Stimmen-Validator behält seine ursprünglichen Anforderungen an Run,
Branch, Workflowpfad, Quellcommit, erfolgreiche technische Laufzeitprüfung,
Artefakt-ID, vollständigen Archivhash, Produktionsskript-Closure, vier
Zeilenidentitäten, OGG-/Viseme-Hashes, Onsetableitung und Lipsyncprotokoll.
Die übergebenen Metadaten werden nicht neu erzeugt und nicht auf „success“
umgeschrieben. Drei der älteren allgemeinen Spracherzeugungsläufe hatten
tatsächlich `conclusion=failure`; ihre vorhandenen Aufnahmen bleiben nur
Kandidaten für die anschließend unverändert nötige aktuelle vollständige
Sprachvalidierung.

Der Backendbeleg heißt ausdrücklich
`sha256_pinned_historical_github_metadata` und enthält
`is_current_runtime_approval: false`. Ein früherer Erfolg wird nicht als
heutiges Engineergebnis ausgegeben. Ein GitHub-Token ist nicht erforderlich.

### Werkzeuge

Godot 4.7.2 und Android-Exporttemplates werden durch die Originalblöcke anhand
der offiziellen SHA512-Liste geprüft. Android verwendet weiterhin
`platforms;android-35`, `build-tools;35.0.1` und JDK 17.

Der ergänzte SDK-Bootstrap bindet das tatsächliche offizielle Linuxarchiv
`commandlinetools-linux-16111833_latest.zip` an 181.052.239 Bytes und SHA256
`0877a1d048fe4a24efe2eff536ca4223f7adeb58648bb81909d33c446918cfa8`.
Am 30.11.2026 wurde dessen kompletter Download zusätzlich gegen den SHA1
`e025545c62a8e64c7559119566a569fb1dec5f60` aus Googles
[`repository2-1.xml`](https://dl.google.com/android/repository/repository2-1.xml)
geprüft. Das `_latest` im ursprünglichen Dateinamen ist kein beweglicher
CI-Pin: Bytezahl und SHA256 müssen exakt übereinstimmen.

Ubuntu-Systempaketversionen werden je Job protokolliert. Die Pipeline ist
deshalb kein vollständig hermetischer Betriebssystembuild. Sie verändert
keine vorhandenen Asset- oder Qualitätsvalidatoren.

## Signatur und Artefaktgrenzen

Ohne ursprüngliche Signierdaten übernimmt die CI exakt die vorhandene
isolierte QA-Logik: eigenes Paket `at.heinz.imperathen.qa`, temporärer
QA-Schlüssel außerhalb des Repositorys und keine behauptete
Updatekompatibilität mit der installierten Originalanwendung.

Für ein originales Update müssen alle vier bereits vorgesehenen optionalen
GitLab-Variablen zusammen vorhanden sein:

- `IMPERATHEN_UPDATE_KEYSTORE_B64`
- `IMPERATHEN_UPDATE_SIGNER_SHA256`
- `IMPERATHEN_UPDATE_KEY_ALIAS`
- `IMPERATHEN_UPDATE_KEY_PASSWORD`

Teilweise vorhandene Angaben scheitern. Der bestehende APK-Validator muss
den erwarteten Originalzertifikathash bestätigen. Es werden keine
Originalschlüssel erzeugt oder ersetzt. Private temporäre Dateien werden
nach dem Job entfernt und gelangen nicht in die Artefaktpfade.

Ein APK erscheint erst nach erfolgreichen unveränderten Build-, Motion-,
Sprach-, Payload- und Signaturprüfungen atomar unter
`artifacts/gitlab/candidate/`. Entwicklerzugriff und der Name
`CANDIDATE_STATUS.json` kennzeichnen es als internen technischen Prüfbau.
Bei einem vorher gescheiterten Gate gibt es keinen Kandidaten.

Auch ein technisch erfolgreicher Pipelinebericht setzt
`release_approved: false`. Tatsächliche Android-Installation/-Ausführung
und die 20-minütige physische Fold7-Abnahme werden als offen ausgewiesen.
Diese CI erfindet keine Gerätebelege und bietet einen Zwischenkandidaten
nicht als bereits vollständig freigegebene Nutzerlieferung an.

Die GitLab-Jobartefaktgrößen- und Runnerlaufzeitgrenzen gelten weiterhin.
Die deklarierte Jobzeit lässt Vorbereitungs-/Uploadzeit zu; der Adapter
bewahrt zusätzlich die ursprünglichen 120 bzw. 65 Minuten für die
Originalworkflowausführung. Eine gesetzte Runnerobergrenze kann diese
Laufzeit weiter begrenzen. Timeouts bleiben Fehlschläge und werden nicht
durch alte Berichte ersetzt. Siehe die
[GitLab-CI-Referenz](https://docs.gitlab.com/ci/yaml/).

## Tatsächlich durchgeführte Prüfung dieses Patches

- 21 lokale Adapterregressionen erfolgreich: Korruption, Quellenwechsel,
  Registry-/Pfadgrenzen, doppelte Metadatenfelder, fehlende oder doppelte
  Gates, fehlender APK-Kandidat, falsche Quellen in Berichten,
  Prozessfehlerweitergabe und unveränderter vollständiger Workflow.
- Alle 42 tatsächlich vorhandenen Originaldateien gegen das Inputlock
  vollständig gelesen und geprüft; 30 allgemeine Archive sicher entpackt.
- Den echten vorhandenen `stage_voices()`-Validator auf den beiden
  Original-Reviewed-Archiven und dem aktuellen Produktionsskriptbestand
  ausgeführt: alle vier technischen Inputnachweise bestanden.
- Dieselbe Vier-Stimmen-Prüfung anschließend mit frischem Cache über die
  tatsächlich veröffentlichte GitLab-Registry ohne Token wiederholt:
  vier gebundene Antworten erfolgreich übertragen und validiert.
- Pythonkompilierung, Bashsyntax und YAML-Struktur geprüft.

Diese Prüfungen validieren die neue CI-Anbindung und wiedergewonnene
historische Eingänge. Ein vollständiger neuer Godot-/Android-Lauf,
Motion-Abnahme, installierte APK oder physischer Fold7-Test wurde durch
diese lokalen Prüfungen nicht ausgeführt oder behauptet.

## Einspielen

Nur diese sieben Dateien in den isolierten vollständigen GitLab-Zweig
übernehmen: `.gitlab-ci.yml`, die vier `tools/ci/gitlab_*`-Dateien,
`tests/gitlab_nullstand_test.py` und dieses Dokument. Die vier rekonstruierten Workplace-Laufzeitdateien, der bereits vorhandene
und ergänzte Routen-Baker sowie der aktualisierte Architekturindex werden
getrennt integriert. Der gemeinsame Quellstand muss anschließend committed
sein; nachträgliche nicht versionierte Quelländerungen werden abgewiesen.

Der Adapter verändert keinen Branch, startet keine Remote-Pipeline und
führt keinen Merge aus. Die GitLab-Regeln lassen `main` ausgeschlossen.
Migrationsteilcommits können weiterhin `[skip ci]` tragen. Erst der
vollständige gemeinsame Stand soll die tatsächliche Pipeline starten.
