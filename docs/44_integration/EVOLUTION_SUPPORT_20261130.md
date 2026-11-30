# AETERNA EVOLUTION – parallele Kamera- und Bauunterstützung

## Anlass und belegte Basis

Heinz hat den Unterstützungs-Chat beauftragt, den vorherigen Chat
„Imperathen Fehlerkorrektur 1“ in getrennten Bereichen zu unterstützen und
an einer gemeinsamen APK mitzuwirken. Gemeinsame gelesene Produktbasis:
`bd4b711560ca798d6163f2f30682d41ebef2606a`, Tree
`640953bca90846de5c4d1bcfa2d97030c7097c26`, GitHub-PR #229.

Der vollständige neue EVOLUTION-Prompt war diesem Unterstützungs-Chat trotz
Verlaufssuche und Repositoryprüfung nicht zugänglich. Die tatsächlich bekannten
Beschwerden sind deshalb keine behauptete vollständige Anforderungsliste.
Dieser Beitrag löst die nachgewiesenen Kamerafehler und dokumentiert die
Bauvorbereitung; er behauptet keinen vollständig abgearbeiteten Masterauftrag.

Die Unterstützung arbeitet auf `fix/evolution-well-interaction-support-20261130`.
Der andere lokal beobachtete Entwicklungszweig heißt
`feature/aeterna-evolution-p0-20261130`. Dessen Spieländerungen wurden nicht
verändert. GitHub-PR #229 enthält die Abstimmungsnachricht des Support-Teams.
Bis zur Rückmeldung ist die schriftliche Abgrenzung ein übermittelter Vorschlag,
keine behauptete persönliche Bestätigung des anderen Chats.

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

Die Eingriffe wurden zusätzlich aus drei Perspektiven geprüft: **Godot Architect**
(bestehende Kamera-/Figurenverträge), **Bug-Hunter/QA** (reproduzierte alte Fehler,
native Negativkontrollen und Ressourcenclosure), **Lead Integrator** (kleiner
GameWorld-Anschluss, getrennte Dateizuständigkeiten, Index und Git-Diff). Diese
Perspektiven ersetzen keine tatsächliche Geräte- oder vollständige Spielabnahme.
Eine unabhängige Unteragentenprüfung bestätigte außerdem den Schulterfehler und
die korrigierte Projektion direkt mit Godot.

### Verbindliche Ausführung vor dem nächsten QA-Export

Die beiden neuen Regressionen sind im bestehenden `tools/check_prototype.py`
registriert. Das tatsächlich vom Cloud-Adapter verwendete Rezept
`.github/workflows/fold7-playable-snapshot.yml` hatte jedoch eine eingeschränkte
`--only`-Auswahl. Deshalb sind dort zusätzlich alle vier betroffenen Gruppen
verpflichtend: `opening_director`, `opening_well_camera`, `camera_collision`
und `camera_shoulder_framing`. Die bisherigen 22 Gruppen bleiben erhalten;
der funktionale Pflichtlauf umfasst jetzt 26 Gruppen.

Die strenge Evidenzprüfung in `android_test_snapshot_evidence.py` verlangt
dieselben zusätzlichen Gruppen und deren Erfolgsmarker. Fehlende Gruppen oder
ein Log mit Erfolgsmarker und gleichzeitigem `SCRIPT ERROR` sperren den Export.
Der bestehende Workflow-Hash wurde nach Prüfung dieser alleinigen
Smoke-Erweiterung auf
`2627b0701db39b00bd753d65abc38695b5e9c3b4d53bdd8c8f6538a5575b6282`
aktualisiert. Alle übrigen Rezeptschritte und Prüfschwellen bleiben erhalten.

Tatsächlich bestanden: 35 vorhandene Cloud-Workflow-Tests, 7 Snapshot-Evidenztests
einschließlich der neuen negativen Fälle und 14 Build-Eingangstests. Diese
Python-Fixtures prüfen den Bauvertrag; sie sind keine zusätzlichen nativen
Spielkontrollen und keine APK-Abnahme.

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

Offen sind der vollständige Masterprompt-Abgleich, die gemeinsamen Missions- und
Animationsprüfungen, die verbleibende SDK-Bereitstellung und grafische Bauumgebung,
die gebaute und tatsächlich zurückgelesene gemeinsame APK sowie die physische
Fold7-Abnahme. Kein Main-Merge, kein Store-Release und keine Gesamtfreigabe.
