# Gemeinsamer lokaler und Cloud-Buildadapter

Stand: 30.11.2026. Die bevorzugte beauftragte APK-Ausführung erfolgt lokal in
der ChatGPT-Arbeitsumgebung. GitHub bleibt führende Quelle; GitLab bleibt die
unabhängige zweite Qualitätsinstanz. Render ist eine zusätzliche vorbereitete
Ausführungsoption. Keine dieser Festlegungen bedeutet eine bestandene APK-Abnahme.

## Tatsächlich implementiert

`tools/ci/cloud_workflow.py` verwendet die bestehenden Arbeits-, Spracharchiv-,
Shell- und Buildhelfer aus `gitlab_nullstand.py`. Die eigentlichen Runtime-,
APK-, Signatur- und vollständigen Freigabeprüfer werden nicht durch neue
Ersatzprüfer ausgetauscht. Die komplette Workflowdatei wird vor Ausführung
nach SHA-256 geprüft; geänderte Rezepte erfordern eine bewusste neue Prüfung.

| Rezept | Workflow | SHA-256 |
|---|---|---|
| `release` | `.github/workflows/fold7-city-apk.yml` | `7844e1b4ff7a0f1480c09e0480d17d18df22101ebf563d62871d88021857da29` |
| `playable-snapshot` | `.github/workflows/fold7-playable-snapshot.yml` | `e3e5b5d6e312e3ddd32991d4dce21ce815e7f2d8bcca78854c55edc9c144ac0d` |

Das Release-Rezept enthält unverändert 28 Bau- und 16 Grafikschritte. Der
ausdrücklich beauftragte Testkandidat verwendet die aktuelle 30-Schritt-Fassung:
Die ersten 22 Schritte sind semantisch exakt aus dem vollständigen Rezept
übernommen. Dazu gehören die gepinnten Workplace-Originale, alle 19 Modellfamilien,
Jugend/Zivil/Marcus, Bakes sowie die späteren und vier quellgebundenen Stimmen.
Die alte 24-Schritt-Fassung mit Hash
`7fad4876bd6fcebad89b2addb9f25ff8e264106608aa321317e7e2f76f4a9aad`
ist keine zulässige aktuelle Ersatzintegration.

Der aktuelle Testkandidat verlangt weiterhin alle 20 bestehenden funktionalen
Prüfungen, zusätzliche CharacterCore-Regressionsgruppen und tatsächliche aktuelle
Motionmessungen. Der unveränderte numerische Motion-Gate wird ausgeführt; echte
rote Produkt- und Abdeckungsbefunde werden im Kandidatenstatus vollständig
aufgeführt. `record_test_candidate_status.py` bindet diese Nachweise an dieselbe
Quellrevision. Der bestehende Builder erhält ausschließlich für dieses ausdrücklich
gewählte Rezept seine vorhandenen Optionen `--test-snapshot --qa-package`.
Das vollständige Release-Rezept bleibt streng. Es gibt keinen automatischen
Wechsel vom Release zum Testkandidaten.

## Herkunft bleibt getrennt

Vor jedem Lauf wird ein frischer vollständiger GitHub-Checkout verlangt. Der
vollständige erwartete Commit wird unabhängig über GitHubs Commit-API auf seinen
Root-Tree zurückgelesen. Commit, Tree, Dateimodi, tatsächlich materialisierte
Gitblobs, LFS-Nutzdaten und rekursive Submodule werden geprüft. Fremde oder
unversionierte Quellen, vorhandene Importcaches und frühere Artefakte werden
abgelehnt. Auch die ausgeführten Adapter-/Helferbytes müssen aus dieser Quelle
stammen. Externe Ressourcen werden anschließend von den vorhandenen gepinnten
Staging- und Produktprüfern verarbeitet; die anfängliche Quellquittung behauptet
noch keine vollständige externe Ressourcenabnahme.

| Ausführung | Tatsächliche Kennzeichnung |
|---|---|
| `--provider local` | `provider: local_chatgpt`; keine CI-Run-ID und kein CI-Erfolgsanspruch |
| `--provider gitlab` | Tatsächliches Projekt 89577832, Job-/Pipeline-URL und separat gelesener Steuercommit des CI-Checkouts |
| `--provider render` | Tatsächlicher IMPERATHEN-Repo-Slug, Render-Service-ID und Render-Commit |

Ein GitLab-Steuercommit kann von der frisch geklonten kanonischen Produktquelle
abweichen. Beide bleiben dann ausdrücklich im Bericht erhalten; das ist ein
ergänzender kanonischer Quelltest, keine bestandene identische Commit-Provenienz
der regulären Zweiplattform-Pipeline. `CI_*` werden nie umgeschrieben.
Die vorhandenen Shellrezepte erhalten `GITHUB_SHA` lediglich als dokumentierte
Kompatibilitätsvariable mit dem tatsächlich geprüften Produktcommit. Es wird
kein `GITHUB_ACTIONS=true` und keine erfundene GitHub-Run-ID gesetzt.

## Geprüfte Werkzeuge wiederverwenden

Mit `--toolchain-receipt` wird die Quittung des vorhandenen portablen Installers
eingelesen. Sie muss zum tatsächlichen
`config/local-android-toolchain.json` gehören. Jede deklarierte Datei wird
erneut nach Größe und SHA-256 gelesen; die kompletten installierten JDK-, SDK-
und Templatebäume müssen abgedeckt sein. Nur Starter-Skripte zu hashen reicht
nicht: `lib/modules` und `lib/apksigner.jar` gehören ausdrücklich dazu.
Aus dem Werkzeugbaum hinausführende Links werden abgelehnt.

Godot 4.7.2, die genaue JDK-Version aus der Sperrdatei, SDK 35.0.1 und die
Android-Templateversion werden geprüft. Vorhandene Hostprogramme müssen unter
den tatsächlich verwendeten Pfaden bytegebunden sein. Die direkte
`/usr/bin/python3`-Verwendung des Originals benötigt NumPy, SciPy und Pillow;
echte Grafikprüfungen benötigen Xvfb, xauth und einen funktionierenden Mesa-Kontext.
Die Prüfung dokumentiert diese Hostbedingungen, behauptet aber kein vollständig
eingefrorenes Betriebssystemabbild.

Nur bekannte reine Installationsabschnitte werden ersetzt: Die exakten zwei
apt-Kommandos weichen einer Voraussetzungskontrolle; die anschließenden echten
Blender-/Framebuffer-Kommandos bleiben erhalten. Der reine Godot-/Template-
Downloadschritt darf die frisch geprüften bereits vorhandenen Bytes verwenden.
Jede solche Übersetzung nennt den ursprünglichen Schritthash und die konkrete
Toolquittung. Nach dem Lauf werden die Werkzeugbytes erneut geprüft. Der
separate offizielle Marcus-Blender-4.3.2-Download wird nicht durch eine beliebige
Host-Blender-Version ersetzt.

## Aufruf und Ergebnisse

Der Adapter wird aus dem veröffentlichten kanonischen Quellstand aufgerufen;
der erwartete SHA kommt aus dessen tatsächlich überprüftem GitHub-Commit.
Ein Beispiel mit bereits gesetzten, überprüften Aufrufvariablen:

```sh
python3 -B tools/ci/cloud_workflow.py \
  --provider local \
  --source-root "$IMPERATHEN_SOURCE_ROOT" \
  --expected-source-sha "$IMPERATHEN_SOURCE_SHA" \
  --recipe playable-snapshot --kind build \
  --toolchain-receipt "$IMPERATHEN_TOOLCHAIN_RECEIPT" \
  --output "$IMPERATHEN_SOURCE_ROOT/artifacts/cloud"
```

`--contract-only` prüft Quelle, Rezept und gegebenenfalls Werkzeuge, führt aber
keinen Bau aus. Ein nichtleeres vorhandenes Ausgabeverzeichnis darf nicht als
frischer Nachweis wiederverwendet werden. Fehlerhafte Pflichtschritte stoppen
die nachfolgenden Exportschritte; nur bereits im Original als optional
gekennzeichnete historische Eingänge behalten ihren ursprünglichen Status.

`result.json` enthält die tatsächlichen Schritte, Exitcodes, Herkunft und
Infrastrukturübersetzungen. Eine Kandidatenquittung wird erst nach bestehendem
Buildererfolg, aktueller Quellbindung, APK-Bytevergleich, Originalvalidierung
und verifiziertem Zertifikatsnachweis erzeugt. Beim Testkandidaten muss auch das
vollständige aktuelle Register roter Motion-/Abdeckungsbefunde erhalten bleiben.
Physische Geräteprüfung und `release_approved` bleiben ausdrücklich offen.

Die kleinen Adapterregressionen prüfen echte Gitfixtures einschließlich gleicher
Trees bei verschiedenen Commits, stale/fehlende Quellen, Providertrennung,
abgebrochene Pflichtschritte, nicht gebundene Tool-JARs, fremde Sperrdateien und
falsche Versionen. Sie ersetzen keinen tatsächlichen Engine-/APK-Lauf. Es wurden
22 dieser Kontrollen erfolgreich ausgeführt; die elf ergänzenden GitLab-Transport-
und Publikationskontrollen sowie sieben Kandidatenstatuskontrollen bleiben getrennt
gezählt. Keine dieser kleinen Serien ist ein Engine- oder APK-Lauf.


## Ergänzung: manueller kanonischer GitLab-Prüfbau

Die neue .gitlab/ci/canonical-source.yml ergänzt einen ausdrücklich manuellen
Quell-/Rezeptdiagnosejob und einen getrennten ausdrücklich manuellen tatsächlichen
Snapshot-APK-Job. Die bestehende strenge Plattform-DAG bleibt erhalten. Der
Ausführungsweg, die feste GitHub-Ref, der frische Git-/Tree-Readback, die
Publikationskontrollen und die offenen Grenzen stehen in
[GITLAB_CANONICAL_SOURCE_CANDIDATE_20261130.md](GITLAB_CANONICAL_SOURCE_CANDIDATE_20261130.md).

Alle vier portablen Werkzeugkomponenten werden vor Wiederverwendung an ihre
tatsächlichen Originalpins gebunden, einschließlich der direkten Android-SDK-
Sperrdatei. Die neue Receipt muss ausdrücklich vollständig sein. Auch die
vorbereitete Render-Dockerdatei verwendet jetzt denselben portablen Installer
mit --provider render; der historische SDK-Nachdownload wird dort nicht mehr
verwendet. Dieser Dockerpfad ist weiterhin nicht gebaut oder deployt. Ein
unbekanntes Render-Kosten-/Kontingentlimit wird durch diese Textänderung nicht
überwunden.


Die manuelle GitLab-Kandidatenveröffentlichung verwendet jetzt die feste Generic-
Paketablage imperathen-qa-apk in Projekt 89577832, mit vollständigem HTTPS-
Download-Readback aller acht Dateien einschließlich des zuletzt veröffentlichten
Manifests. Die große APK ist kein Job-Artefakt. Die anschließende bewachte
Fünferrotation betrifft nur diese bestätigte QA-Kohorte; die globale Verknüpfung
mit anderen Providern bleibt offen. Der parallel erhaltene strenge
GitHub-Releasepublisher für at.heinz.imperathen und sein GitHub-Releases-Backend
werden dadurch nicht verändert oder durch eine QA-Ausnahme freigegeben.
