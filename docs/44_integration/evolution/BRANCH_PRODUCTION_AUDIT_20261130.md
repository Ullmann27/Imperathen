# IMPERATHEN: Branch- und Produktionsaudit

Stand: 30.11.2026, 21:16 Wien (20:16 UTC). Read-only: kein Build, Push, Merge, Kommentar oder Registry-Schreibzugriff ausgelöst.

## Richtige Basis und Integrationshinweise

Aktiver GitHub-Produktzweig `integration/github-gitlab-quality-local-apk-20261130` bleibt auf `bd4b711560ca798d6163f2f30682d41ebef2606a`, Tree `640953bca90846de5c4d1bcfa2d97030c7097c26`. PR #229 ist offen. Der Hauptzweig ist ein historischer Dokumentationseinstieg, keine aktuelle Spielbasis.

- Fabrica-R4 `7d2a95fca08c0210b4f5750d11ded31404199af7` ist bereits Vorfahr: 11 Commits hinter bd4.
- CharacterCore Phase1 `7ad8e47ca5bd6b7f2fb9eef078c1c85173fdee9b` und Foundation `db3153cb401963e7e54f1665b00a3efebb6358d9` sind bereits Vorfahren (172/169 Commits zurück).
- Blender-Produktion `9e707d4e9f66a41d77eeb697fc600d20ec394a7b` ist bereits 44 Commits hinter bd4.
- Checkpoint-Adapter `b6318e1d95d081820ca134b6952c2330dd1d725d` ist historisch divergiert, doch sein Dispatcher ist exakt blobgleich mit bd4; die beiden Adapterdateien bestehen im aktuellen Produkt mit weiteren Änderungen. Kein blindes Merge oder Zurückkopieren.
- Core-Recovery `cd08fca0fea4eda65b92c0f410b8b826f619ac56` enthält zusätzliche Belege, aber seine `foot_placement.gd` ist exakt blobgleich mit bd4 (`d7659ea5a51dda5700cf2ebf0beb0960a516b876`). CharacterCore und LocomotionGraph sind älter. Kein pauschales Merge.
- R4-QA-Evidence `fbc161e57ae2f545031a0b7814423c82ca431d23` ist echter 1-Commit-Nachfolger bd4, ausschließlich zehn Dokumentations-/Prüfdateien.
- PR #232 (`964678ef043406262957fa1c972e3efdda319924`) enthält vier sinnvolle APK-Standarddateien, ebenfalls keine neue Spielfunktion.

## Remote-Bestand

GitHub vier Seiten: **304 Branches**. GitLab drei Seiten: **238 Branches**. Alle Namen/SHAs und PRs ab #218 in `audit_remote_metadata.json`. Gemeinsame Ref-Namen sind teilweise historisch verschieden; keine Commitparität behaupten.

PR-Zustand: #218–224 offen, #225 merged, #226–227 offen, #228 merged, #229 offen, #230–231 merged, #232 offen.

## Tatsächlich gebaute Referenz-APK

- Quellcommit: `bd4b711560ca798d6163f2f30682d41ebef2606a`.
- VersionName: `0.8.0-cloud-20261130.4`, VersionCode `2026113004`.
- Paket: `at.heinz.imperathen.qa`, ABI `arm64-v8a`, Renderer `compatibility`.
- Job: https://gitlab.com/Ullmann27/Imperathen/-/jobs/18493189240
- Controllercommit: `f88d3b1026958920cd92715b32c705a1ba88cceb`, getrennt vom Produktcommit.
- Dateigröße: **1.158.523.435 Bytes**.
- SHA-256: `0733952b12a4facf6afea91e933f57ef80b2b24fc26d5fb472a7279297ac142e`.
- Signierzertifikat SHA-256: `bba738f28288ac4335f922e9e52f928b516478721fc74ff9a4c1068015f3e659`.
- Build-Quittung: `externally_supplied_debug_key`, `update_compatible_with_installed_imperathen=false`, Geräteprüfung nicht erfolgt.
- Technische APK-Validierung PASS im tatsächlichen Trace; strenge Bewegungs-/Coverage-Freigabe offen (540 Befunde laut vollständig gelesenem Produktionsstandard).

Der Gesamtjob endete **FAILED**, nachdem Export, Signatur-/Manifest-/ABI-Prüfung und Registry-Upload erfolgreich waren. Konkrete spätere Fehler: `Registry retention is not confirmed`; zusätzlich Job-Artefakt-ZIP **HTTP 413 Request Entity Too Large**. Kein Neubau der Referenz erforderlich.

Direkte Referenzdatei (kein neuer Build, keine neue Downloadfreigabe dieses Audits):

https://gitlab.com/api/v4/projects/89577832/packages/generic/imperathen-qa-apk/bd4b711560ca798d6163f2f30682d41ebef2606a-18493189240/IMPERATHEN-Fold7-TEST-bd4b7115.apk

Heute per HTTP200 vollständig gelesen:

| Beleg | Bytes | SHA-256 |
|---|---:|---|
| IMPERATHEN-Fold7-TEST-bd4b7115.build.json | 2276 | da66a73909a1b77e1a4b341ed7c60ff225caa367214e87036e090f84e12d95f4 |
| certificate-proof.txt | 320 | 40e39e1fb1f9e410ed3cc308b4079f33a2f1f371c5460c52df0a16dfc045f6fc |
| REGISTRY_MANIFEST.json | 2856 | f951f5680c81c97e3e3612e371d3e404d9904abef78d3c59f7a8e4bcdf86476a |

Das Manifest nennt vollständigen früheren Rückdownload. Die 1,16GB-APK wurde in diesem Audit nicht erneut vollständig heruntergeladen.

## Bestehender Buildweg

Vollständig gelesen: `docs/APK_PRODUCTION_AND_DELIVERY.md`, `PROJECT_APK_PROFILE.md` von PR #232; `docs/engineering/CLOUD_ANDROID_PRODUCTION.md`; `docs/44_integration/CANONICAL_DELIVERY_CONTINUATION_20261130.md`; die drei Toolchain-/SDK-/Retentionkonfigurationen.

`tools/ci/cloud_workflow.py` und `bootstrap_local_android.py` sind die bestehende Produktionsautorität. `canonical_source.py` führt auf GitLab frischen kanonischen GitHub-Quellstand aus. Exakte gepinnte Godot4.7.2-Templates; Temurin17.0.21.1+2; SDK35, Build-Tools35.0.1. Kein Gradle/NDK nötig.

Kein passender neuerer Produkt-APK nachgewiesen; letzte 30 Pipelinezustände enthalten keine laufenden/ausstehenden Jobs.

## Arbeitsumgebung und Schreibzugang

- `/usr/local/bin/godot`: `4.7.2.stable.official.ed1daf0bf`.
- `/usr/bin/blender`: Blender 4.3.2, ausführbar; SHA-256 `0dfe9af0f3e67643ecf15327fa5e14e7315f61d1a81afdcafe76a71b1918e2b4`. Eine frühere Vorabmeldung über fehlenden Blender war falsch und wurde anhand des ausgeführten Binaries korrigiert.
- Keine vorhandenen Android-Templates entdeckt.
- Allgemeine Android-Werkzeuge eines anderen Projekts (JDK21/BuildTools35.0.0) entsprechen nicht dem Lock; keine fremden Schlüssel oder Zugänge untersucht/benutzt.
- Erste Speicherinventur: `/workspace` ca.521MiB frei, `/tmp` ca.4,2GiB frei. Nach Materialisierung koordinierte der Integrationsagent die Verlagerung der Git-Metadaten nach `/home/agent/imperathen-evolution.git`; der Arbeitsbaum bleibt unter `/tmp/imperathen-evolution`. Zusätzlich mit reversiblen Schreibproben bestätigt: `/home` außerhalb `/home/agent` beziehungsweise `/var/cache` teilen eine weitere freie 4,9-GB-tmpfs; `/run` bietet eine separate freie 4,9-GB-tmpfs. `/opt` ist für agent nicht schreibbar. Diese Werte sind Zeitpunktbeobachtungen, keine dauerhafte Kapazitätsgarantie.
- `gh auth status`: nicht angemeldet. Native `git push --dry-run` auf unbenutzten Probe-Ref scheiterte mit fehlender Username-Authentifizierung; **kein Ref wurde geschrieben**.
- Verfügbare atomare MCP-Route: `github_create_blob` → `github_create_tree` mit bestehendem base_tree_sha → `github_create_commit` mit parent_sha → `github_update_ref` mit expected_sha und force=false; anschließend isolierter Draft-PR. Tatsächlicher Schreibzugriff wird erst beim autorisierten Save bestätigt.

## Aussagegrenzen

Ref-Inventar ist aktuell; keine vollständige inhaltliche/visuelle Abnahme aller 304 Branches. Ancestry- und Blobvergleiche oben sind tatsächlich ausgeführt. Öffentliche Metadaten/Logs sind kein Ersatz für Geräteabnahme, visuelle Bewegungsprüfung oder neuen APK-Rückdownload.
