# AETERNA EVOLUTION – parallele Kamera- und Bauunterstützung

## Anlass und belegte Basis

Heinz hat den Unterstützungs-Chat beauftragt, den vorherigen Chat
„Imperathen Fehlerkorrektur 1“ in getrennten Bereichen zu unterstützen und
an einer gemeinsamen APK mitzuwirken. Gemeinsame gelesene Produktbasis:
`bd4b711560ca798d6163f2f30682d41ebef2606a`, Tree
`640953bca90846de5c4d1bcfa2d97030c7097c26`, GitHub-PR #229.

Die gezielte Verlaufssuche erschloss die Anforderungen aus allen 28 Abschnitten
des neuen EVOLUTION-Prompts. Der vollständige unveränderte Originaltext war
diesem Unterstützungs-Chat jedoch nicht zugänglich. Das daraus erstellte
[Arbeitsregister](EVOLUTION_REQUIREMENTS_COVERAGE_SUPPORT_20261130.md) ist deshalb
keine behauptete wortgetreue oder abschließend vollständige Promptkopie.
Dieser Beitrag löst nachgewiesene Kamerafehler, bindet ihre Regressionen in den
APK-Pflichtlauf ein und dokumentiert die Bauvorbereitung; er erklärt keinen
Abschnitt des gesamten Masterauftrags pauschal für abgeschlossen.

Die Unterstützung arbeitet auf `fix/evolution-well-interaction-support-20261130`.
Der andere lokal beobachtete Entwicklungszweig heißt
`feature/aeterna-evolution-p0-20261130`. Dessen Spieländerungen wurden nicht
verändert. GitHub-PR #229 und die gemeinsame lokale Übergabedatei enthalten
die Nachrichten des Support-Teams. Ein lesender Dateiabgleich bestätigt die
tatsächliche Übernahme der ersten beiden Supportcommits bis
`3a8dabceaf6a14831fb5303f9ffc25237be5e493` in diese Arbeitskopie. Das ist eine
beobachtete Quellenintegration, keine persönliche Rückmeldung. Inzwischen ist
der gemeinsame Arbeitsstand als
`92cf09078d54e28a2310851b0d3dbf7a48272c1d` gesichert; er führt `3a8dabce` als
zweiten Elterncommit. Dieser ausdrücklich als WIP bezeichnete Stand ist noch
keine vollständige gemeinsame Abnahme und enthält die anschließende
Dialogkamerakorrektur noch nicht.

## Spieländerungen

### Spieler beim Ausweichen der Kamera im Bild halten

Der vorhandene Kollisionslöser wählt bei einer nahen Rückwand beispielsweise
eine 75-Grad-Alternative. Bisher blieb das Blickziel 3,6 Meter vor dem ursprünglichen
Schulterblick bestehen. In der nativen Regression lagen dadurch Kopf und Rumpf
außerhalb des Bilds, obwohl die Kamera selbst kollisionsfrei platziert war.

`CameraObstruction.shoulder_target()` richtet den Blickoffset an der tatsächlichen
Boomrichtung aus. Wird der Boom verkürzt, nimmt ein kontinuierlicher Übergang
den weit vorausliegenden Blickpunkt zum Figurenanker zurück. Der tatsächlich
erreichbare unveränderte Wunschstand behält sein exaktes altes Blickziel. Der
vorhandene Kollisionslöser, Kameraradius und seine Schwellen bleiben erhalten.

`GameWorld._update_camera()` nutzt den Helfer ausschließlich für den normalen
Personenblick. Gesprächs-, Treffer-, Stadt- und Kartenansichten behalten ihre
eigenen Zuständigkeiten. Auch während normaler Kameraglättung können tatsächlicher
und gewünschter Stand verschieden sein; dann erfolgt dieselbe Nachführung.

Die Korrektur garantiert keine vollständige Fußsicht in extrem engen Räumen.
Die vorhandene Kameraposition, Sichtmaske und Kameraeigentümerschaft werden durch
den Zielhelfer nicht verändert.

### Brunnen-Einstellung an der tatsächlichen Figur ausrichten

Die `well`-Einstellung des OpeningDirector war von den vorhandenen Prüfungen
für Kulisse, Kameravolumen und Figurenabstand ausgenommen. Marcus erhielt auch
keinen Detail-Lock und konnte trotz ausgeblendeter Figur weiter als Sprecher
animiert werden.

Der korrigierte Shot verwendet die sichtbare Figur aus der gemeinsamen
Besetzungsabfrage, bindet den vorhandenen Detail-Lock und richtet sich nach der
tatsächlichen Augenlinie. Die vorhandene begrenzte Suche nach freien
Kamerapositionen gilt jetzt auch hier. Zusätzlich wird die freie Augenlinie
geprüft, damit ein Vordach nicht bloß den Rumpf freilässt. Ende und Abbruch geben
die bestehenden Zustände wieder frei. Es werden keine Figuren ersetzt,
eingeblendet oder versetzt und keine Missionsdaten verändert.

Einzelheiten: [WELL_CAMERA_CORRECTION_20261130.md](WELL_CAMERA_CORRECTION_20261130.md).

### Marcus im gewöhnlichen Gespräch oberhalb der Dialogbox zeigen

Der tatsächliche I-01-Interaktionspfad öffnete bereits „Marcus · am Brunnen“,
behielt aber die vom Sprecher abgewandte normale Schulterkamera bei.
`focus_companion_gaze()` aktiviert jetzt den bestehenden Gesprächs-/Blickfokus
und richtet die vorhandene temporäre Kameraachse seitlich zur Verbindung der
Figuren aus. Der pausierte Personendialog verwendet den tatsächlichen Augenanker
von Marcus und weiterhin denselben Kamera- und Kollisionsverantwortlichen.

Die anschließende Prüfung der echten Dialog-Control-Rechtecke wies eine zweite
Überdeckung nach: Eine mittig komponierte Figur verschwand bei den vorhandenen
Fold-Dichtefällen mit vergrößerter Schrift hinter der Dialogbox. Die Korrektur
berechnet deshalb nach der tatsächlichen Kollisionsplatzierung eine Augenlinie
bei 14 Prozent Bildhöhe. Sie verwendet die aktuelle Projektionsmatrix und
berücksichtigt dadurch Seitenverhältnis und Sichtfeld. Auch der geprüfte
Wandfall mit verkürztem Kameraabstand und 125 Prozent UI-Skalierung lässt
Augen- und Rumpfanker oberhalb der echten Dialogfläche.

Die bestehende „Weitergehen“-Aktion gibt den Fokus frei und stellt die vorherige
freie Kameratransformation wieder her. Spielereingaben, Menüwechsel und die
vorhandene Zurück-Regel behalten ihre bestehenden Zuständigkeiten. Das Gespräch
versetzt weder Spieler noch Marcus, verändert keine Begegnungs-/Missionsdaten
und schreibt keinen neuen Save-Zustand. Text und Schriftgröße werden nicht
verkleinert. Die feste Bildkomposition wird für die geprüften Layoutfälle belegt;
sie garantiert keine vollständige Figurensicht in jeder denkbaren Geometrie.

Originalbelege und genaue Prüfgrenzen:
[Dialogkamera-Nachweis](evidence/companion_dialog_camera_20261130/README.md).

## Tatsächliche native Prüfung

Engine: `4.7.2.stable.official.ed1daf0bf`. Originalschwellen bleiben erhalten.

| Prüfung | Unveränderte Basis mit neuer Regression | Reparierte Quelle |
|---|---:|---:|
| Bestehender echter GameWorld-Kameratest, ergänzt um Kopf/Rumpf | 57 Kontrollen, 2 Fehler | 57 Kontrollen, 0 Fehler |
| Zusätzliche Physik-/Projektionsregression, 75/105 Grad und drei Seitenverhältnisse | alte Komposition als Negativkontrolle im Test | 52 Kontrollen, 0 Fehler |
| Brunnen-Director, Kulisse, Linse, Detailbindung, unsichtbarer Marcus | 40 Kontrollen, 6 Fehler | 40 Kontrollen, 0 Fehler |
| Bestehende OpeningDirector-Regression | erhaltene Testbedingungen | 455 Kontrollen, 0 Fehler |

Zusammen: **604 erfolgreiche gezielte Kontrollen**. Die beiden neuen Prüfungen
verwenden echte native Physik und Projektion mit ausdrücklich definierten
Figurenmesspunkten beziehungsweise den bestehenden Figurenschnittstellen.

Die vollständigen Produktionsskripte wurden in getrennten kleinen Prüfprojekten
ausgeführt. Ihre benötigten originalen Quellen und Ressourcen sind in den
Eingangsinventuren belegt; es gibt keine Ersatzimplementierung des Produkts.
Explorative Läufe mit unvollständigen dynamischen Ressourcen wurden verworfen.
Die übernommenen finalen Import- und Laufzeitlogs sind sauber.

Belege und Dateihashes:

- [evidence/shoulder_camera_20261130/receipt.json](evidence/shoulder_camera_20261130/receipt.json)
- [evidence/well_camera_20261130/receipt.json](evidence/well_camera_20261130/receipt.json)

Für die gewöhnliche Dialogkamera im Supportstand `001d6715` wurde ein neuer privater
Rohressourcensatz eingefroren und regulär mit Godot importiert. Es wurden keine
vorbereiteten Importcaches übernommen. Derselbe unveränderte Rohsatz und dieselben
Testbytes liefen gegen die vorherige und die korrigierte GameWorld-Datei:

| Schlussprüfung des Dialogbeitrags | Vorherige Quelle | Endgültige Korrektur |
|---|---:|---:|
| Echter Dialog-/UI-Pfad einschließlich 13 Layout-/Wandkombinationen | 140 Kontrollen, 37 Fehler | 140 Kontrollen, 0 Fehler |
| Bestehende Kamera-Kollisionsregression erneut auf finaler Datei | bereits im ersten Beitrag reproduziert | 57 Kontrollen, 0 Fehler |
| Bestehende Schulterregression erneut auf finaler Datei | Negativkontrollen im Test | 52 Kontrollen, 0 Fehler |

Die 249 erfolgreichen Kontrollen dieser Schlussrunde enthalten die erneuten
109 Kamera-Kontrollen; sie werden nicht als 249 zusätzliche unabhängige
Prüffälle zum ersten Beitrag addiert. Die zusätzlichen Layoutbedingungen
verlangen sowohl Frustum und vier Prozent Bildrand als auch Freiheit von der
tatsächlichen Dialogbox. Dadurch kann eine ganz außerhalb des Bildes liegende
Figur die Überdeckungsprüfung nicht versehentlich bestehen.

Der unveränderte Rohsatz ist vor und nach den Läufen belegt, ebenso die
einzelnen Quellen und Logs:
[fresh-native-runs.json](evidence/companion_dialog_camera_20261130/fresh-native-runs.json).
Frühere Erkundungen mit übernommenen, während paralleler Rohmodelländerungen
stabil gebliebenen Importen sind gesondert als Historie erhalten. Nur die neue
regulär importierte Schlussrunde belegt diese Fassung der Dialogkorrektur.

### Zusätzliche Integrationsvorprüfung gegen den gemeinsamen WIP

Anschließend wurden die vollständigen Produktionsskripte aus dem unveränderlichen
WIP `92cf09078d54e28a2310851b0d3dbf7a48272c1d` mit den Dialogkamerahunks
zusammengesetzt. Der bisherige Supportstand verwendete 16 Prozent Augenhöhe.
Auf dieser gemeinsamen Quelle scheiterte genau eine der unveränderten
140 Erwartungen: Im Wand-/Cover-Portraitfall mit 125 Prozent UI lag der
festgelegte Rumpf-Messpunkt 21,87 Pixel innerhalb der echten Dialogbox.
Der tatsächliche Augenanker blieb frei. Die normale Engine-Importprüfung war
sauber; die Rohressourcen blieben unverändert.

Dieser Rumpfpunkt ist ausdrücklich `companion.global_position + UP * 0.95`.
Er ist ein stabiler Kompositionspunkt auf ungefährer Rumpfhöhe, kein abgefragter
Brustknochen und kein gemessener Hautvertex. Die neue Modellausrichtung im WIP
hebt das sichtbare Marcus-Modell um vier Zentimeter; dadurch wird der unveränderte
Punkt relativ zum Modell etwas strenger. Der Befund beweist keine Überdeckung
der gesamten sichtbaren Körperkontur.

Die anschließende Kamerakorrektur setzt die Augenlinie auf 14 Prozent
(`0.68` auf `0.72` im bestehenden Projektionsausdruck). Test, Messpunkte,
Panel, Kameraplatzierung und Zuständigkeiten bleiben unverändert.

| Integrationsvorprüfung | Tatsächliches Ergebnis |
|---|---:|
| WIP `92cf0907` plus ursprüngliche 16-Prozent-Kamerahunks | 140 Kontrollen, 1 Fehler |
| Derselbe WIP plus 14-Prozent-Anpassung | 140 Kontrollen, 0 Fehler |
| Support `001d6715` plus identische 14-Prozent-Anpassung | 140 Kontrollen, 0 Fehler |

Im zuvor roten WIP-Fall liegt der Rumpf-Messpunkt jetzt bei y = 1218,899 Pixel,
die unveränderte Paneloberkante bei y = 1250,387 Pixel: 31,488 Pixel Abstand.
Beide positiven Läufe und ihre normalen Importläufe sind fehlerfrei.
Die endgültige Support-GameWorld-Datei trägt SHA-256
`40f4c4f55f13f16eb1daa84f61c9a8a596d138db214034f909f937b81af4bd00`.
Das unveränderte Testskript trägt weiterhin
`e49cfa88a2368bb4fa72c9597fe82dba39b75efa05343fc8b2ae9e3bccc1ea60`.

Quellenzusammensetzung, Originalbefund und beide Gegenläufe:
[Integrationsvorprüfung](evidence/companion_dialog_integration_20261130/README.md).
Diese Vorprüfung ist noch kein vollständiger Missionslauf und keine neue
gemeinsame Git-/APK-Abnahme. Der zusätzliche Vollwelttest
`unmet_companion_ground_test.gd` wurde im kleinen Prüfprojekt wegen konkret
fehlender Atrium-, Brunnen-, Becher- und weiterer Hausressourcen nicht gestartet.
Der vollständige gemeinsame Projekt-/CI-Lauf muss diesen Gravity-Pfad prüfen.

Die Eingriffe wurden zusätzlich aus drei Perspektiven geprüft: **Godot Architect**
(bestehende Kamera-/Figurenverträge), **Bug-Hunter/QA** (reproduzierte alte Fehler,
native Negativkontrollen und Ressourcenclosure), **Lead Integrator** (kleiner
GameWorld-Anschluss, getrennte Dateizuständigkeiten, Index und Git-Diff). Diese
Perspektiven ersetzen keine tatsächliche Geräte- oder vollständige Spielabnahme.
Eine unabhängige Unteragentenprüfung bestätigte außerdem den Schulterfehler und
die korrigierte Projektion direkt mit Godot.

Die Diffprüfung des Beitrags `001d6715` enthält keine Whitespacefehler in Produktcode,
Tests, Konfiguration oder eigener Dokumentation. Der vollständige
`git diff --cached --check` meldet vier überlieferte Zeilenend-Leerzeichen in
den zwei bytegleich erhaltenen Kopien des ursprünglichen Xvfb-Fehlerlogs.
Die Originalprotokolle bleiben bytegleich;
der auf die übrigen Dateien begrenzte Check besteht. Es wurde keine Prüfregel
oder Git-Whitespacekonfiguration gelockert.
Der zusätzliche Integrationsbeitrag enthält außerdem unveränderte Git-Patchdateien.
Deren reguläre Kontextpräfixe erzeugen formatbedingte Whitespacehinweise, wenn
sie selbst als neue Textdateien geprüft werden. Der Check sämtlicher übriger
Dateien dieses Folgebeitrags besteht; Produktcode und Prüfbedingungen bleiben
unverändert streng.

### Verbindliche Ausführung vor dem nächsten QA-Export

Die drei neuen Regressionen sind im bestehenden `tools/check_prototype.py`
registriert. Das tatsächlich vom Cloud-Adapter verwendete Rezept
`.github/workflows/fold7-playable-snapshot.yml` hatte jedoch eine eingeschränkte
`--only`-Auswahl. Deshalb sind dort zusätzlich alle fünf betroffenen Gruppen
verpflichtend: `opening_director`, `opening_well_camera`, `camera_collision`
und `camera_shoulder_framing` sowie `companion_dialog_camera`. Die bisherigen
22 Gruppen bleiben erhalten; der funktionale Pflichtlauf umfasst jetzt 27 Gruppen.

Die strenge Evidenzprüfung in `android_test_snapshot_evidence.py` verlangt
dieselben zusätzlichen Gruppen und deren Erfolgsmarker. Fehlende Gruppen oder
ein Log mit Erfolgsmarker und gleichzeitigem `SCRIPT ERROR` sperren den Export.
Der bestehende Workflow-Hash wurde nach Prüfung dieser alleinigen
Smoke-Erweiterung auf
`565c68f8800570a4324e72089eab9940a27f01ed8f85cb482887f2075559cd1f`
aktualisiert. Alle übrigen Rezeptschritte und Prüfschwellen bleiben erhalten.

Dieser Hash gilt ausschließlich für den Supportzweig. Der Hauptchat hat eigene
Änderungen an weiteren Rezeptschritten. Bei der Übernahme müssen diese erhalten
und der Hash der tatsächlich zusammengeführten YAML-Datei in Adapter und Test
neu berechnet werden. Der isolierte Support-Pin darf den gemeinsamen Workflow
nicht ungeprüft ersetzen.

Tatsächlich bestanden: 35 vorhandene Cloud-Workflow-Tests, 7 Snapshot-Evidenztests
einschließlich der neuen negativen Fälle und 14 Build-Eingangstests. Diese
Python-Fixtures prüfen den Bauvertrag; sie sind keine zusätzlichen nativen
Spielkontrollen und keine APK-Abnahme. Die erneuten 42 Workflow-/Evidenztests mit
der fünften Kameragruppe sind im
[aktuellen Originalprotokoll](evidence/companion_dialog_camera_20261130/pipeline-tests.log)
festgehalten; auch deren neue negativen Fälle bestehen.

## Gemeinsame Android-Bauvorbereitung

Der unveränderte bestehende Bootstrap hat Godot 4.7.2, Temurin 17.0.21.1+2 und
die offiziellen Androidtemplates vollständig anhand der gepinnten Archive
installiert und erneut bytegeprüft: **458 Dateien, 712.760.990 Bytes**.
Gemeinsamer temporärer Werkzeugpfad: `/tmp/imperathen-android-toolchain`.

Der anschließende SDK-Schritt wurde vom Ausführungswerkzeug mit
`network approval was cancelled before a decision was returned` abgebrochen.
Es wurde kein Ablehnungsgrund mitgeliefert und keine konkrete betroffene
HTTP-Anfrage protokolliert. Keine Wiederholung und keine Ersatzroute wurden
ausgeführt. Der Gesamtbeleg bleibt korrekt `complete: false`; das SDK ist nicht
installiert. Die vier noch fehlenden gepinnten SDK-Archive umfassen zusammen
316.856.348 Bytes.

[Genauer Teilbeleg und Abbruch](evidence/evolution_support_build_20261130/provisioning-status.json).
Es wurde keine neue APK und kein Signaturschlüssel erzeugt.

Der bestehende getrennte QA-Modus erzeugt ausdrücklich eine ephemere
Testsignatur und verspricht keine Updatekompatibilität zur bisherigen QA-App.
Das ist eine dokumentierte Grenze, kein durch diesen Beitrag geänderter Vertrag.
Eine reguläre Produktionssignatur wird nicht ersetzt.

Die weiter eingegrenzte Verlaufssuche bestätigt für Abschnitt 22 des aktuellen
Nutzerauftrags ausdrücklich GitLab-Kompilierung und GitLab-Paketregistrierung
als bestehenden Produktionsweg. Die lokalen Werkzeuge dienen der Zwischen-QA.
Das lokal fehlende SDK belegt keine Sperre des gesonderten GitLab-Runners.

### Tatsächlicher GitHub-CI-Status des Supportstands

Die PR-Abfrage für `001d6715` lieferte 14 fehlgeschlagene GitHub-Läufe. Drei
repräsentative Jobs wurden bis zu ihren Original-Check-Annotations untersucht:
Architekturindex (Run `46515566740`, Job `142190089315`), Foundation
(`46515566483` / `142190090020`) und ARM64-QA-APK
(`46515566313` / `142190088414`). Alle drei melden:

> The job was not started because your account is locked due to a billing issue.

Die tatsächlichen Jobdatensätze enthalten jeweils keine Schritte und keinen
zugewiesenen Runner. In diesen drei Jobs lief weder Produktcode noch ein Bau;
der rote Status ist deshalb ein belegter Start-/Kontobefund. Die übrigen elf
Läufe wurden nicht einzeln bis zu ihren Annotationen geprüft.
[Originale Jobmetadaten und Anbieterantworten](evidence/github_ci_001d6715_20261130/summary.json).
Es gab keinen Neustart und keine Änderung von Abrechnung oder Berechtigungen.
Dieser GitHub-Befund bleibt von der vorgesehenen gesonderten GitLab-Ausführung
und von den tatsächlich bestandenen lokalen Prüfungen getrennt.

### Grafische Prüfumgebung

Ein einmaliger normaler Xvfb-Probelauf mit bereits vorhandenem, erneut bytegeprüftem
Werkzeug scheiterte vor dem Start von Godot: Der Server konnte seine lokalen
und Unix-Sockets nicht öffnen und beendete sich mit Exitcode 1. Das Protokoll
enthält keine numerische `errno`; eine konkretere Ursache ist damit nicht
nachgewiesen. Es wurde kein Rendererwert und kein Bild erzeugt. Es folgte keine
Wiederholung mit anderen Transporten oder Rechten.

[Originalstatus, Kommando und Protokolle](evidence/evolution_support_framebuffer_20261130/capability-status.json).
Die nativen Headless-Prüfungen bleiben gültige gezielte Funktionsbelege; sie
ersetzten keine gerenderten Bewegungssequenzen, visuelle Gesamtprüfung oder
Fold7-Abnahme.

Die bislang extrahierten Anforderungen und ihre tatsächliche Abdeckung sind in
[EVOLUTION_REQUIREMENTS_COVERAGE_SUPPORT_20261130.md](EVOLUTION_REQUIREMENTS_COVERAGE_SUPPORT_20261130.md)
festgehalten. Dieses Arbeitsregister ersetzt den noch fehlenden vollständigen
Originaltext nicht.

## Integration und offene Abnahme

Die Quelländerungen betreffen drei Laufzeitdateien: `camera_obstruction.gd`,
den kleinen Anschluss in `game_world.gd` und `opening_director.gd`.
CharacterCore, Bewegung, Kampf, Weltzustand und Save-Autorität bleiben in ihren
bestehenden Komponenten. Der Architekturindex wird vor dem PR regeneriert und
mit seinen 14 Generatorprüfungen sowie `--check` bestätigt.

Der Hauptchat kann diesen isolierten Beitrag auf seinen fertig geprüften
Entwicklungsstand übernehmen. Danach den Index erneut auf der gemeinsamen
Revision erzeugen und die betreffenden Kameratests wieder ausführen. Erst diese
gemeinsame unveränderliche Revision ist Eingabe für den vorhandenen APK-Bauweg.
Eine laufende fremde Arbeitskopie wird durch diesen Support nicht überschrieben.

Offen sind der abschließende Abgleich mit dem unveränderten Masterprompt, die
gemeinsamen Missions- und Animationsprüfungen, gerenderte Bewegungsnachweise,
die gebaute und tatsächlich zurückgelesene gemeinsame APK sowie die physische
Fold7-Abnahme. Die zusätzlichen lokalen SDK-/Grafikgrenzen sind getrennte
Umgebungsbefunde und keine belegte Sperre des vorgegebenen GitLab-Bauwegs.
Kein Main-Merge, kein Store-Release und keine Gesamtfreigabe.
