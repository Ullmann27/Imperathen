# CharacterCore: kontinuierlicher Aufstieg auf echte Stufen

Stand: 30.11.2026. Enger Produktfix für den nachgewiesenen vertikalen Rootsprung. Kein Bewegungs-, Kollisions- oder Motion-Grenzwert wurde erhöht. Der gemeinsame Ausgangsstand dieser lokalen Prüfung ist `94ee1523d1c0d6dd5ee9b3bcea4a3d3a0d1b795a`; die zusätzliche gemeinsame Arbeitskopie ist über die Dateihashes in [native_results.json](evidence/core_stair_continuity_20261130/native_results.json) gebunden. Sie ist noch keine abschließend auf beiden Plattformen geprüfte Release-Revision.

## Ursache

Die bisherige Treppenroutine prüft den Kapselkorridor und eine begehbare Landefläche, setzt den Körper anschließend aber in einem einzigen Tick auf die vollständige Zielhöhe. Der bestehende Phase1-Test prüfte dabei nur die horizontale Geschwindigkeit. Eine echte 18-cm-Stufe erzeugt dadurch einen direkt an der nativen Rootposition gemessenen Schritt von **0,185198262 m**. Das überschreitet die bereits bestehende 0,12-m-Grenze; eine korrekt bestandene horizontale Geschwindigkeitsprüfung deckt den vertikalen Fehler nicht ab.

## Korrektur

`character_core.gd` bewahrt die zuvor volumenvalidierte Zielhöhe und führt den Aufstieg über mehrere tatsächliche Physikticks aus. Jeder Hub ist höchstens so groß wie die normale Walk-Strecke des jeweiligen Ticks und die angeforderte horizontale Strecke. Das normale Walk-/Run-/Sprinttempo bleibt 1,45 / 3,8 / 5,4 m/s; es wird kein neuer Geschwindigkeitswert zur Umgehung einer Prüfung eingeführt.

Vor jedem weiteren Hub werden der gesamte noch benötigte Kopfraum, der verbleibende Kapselkorridor und die tatsächliche begehbare Landefläche erneut mit den vorhandenen nativen Volumenprüfungen gelesen. Horizontale Bewegung findet nur statt, wenn der Kapselkorridor auf der aktuellen Zwischenhöhe frei ist. Wegfallende Landeflächen, neue Hindernisse, Stoppen oder Richtungswechsel beenden den gespeicherten Aufstieg. Es entsteht weder eine zweite Bewegungsautorität noch ein ungeprüfter Höhenversatz.

## Tatsächlich ausgeführte Regression

Godot `4.7.2.stable.official.ed1daf0bf`, 60-Hz-Physik, tatsächliches Originalmodell `frontier_legionary_0.glb`, vorhandene Importmetadaten, CharacterCore-Szene und unveränderte übrige gemeinsame Laufzeitdateien. Der endgültige Test wurde zuerst mit dem ursprünglichen Core und danach mit dem Kandidaten ausgeführt.

| Beobachtung | Ursprünglicher Core | Korrigierter Core |
|---|---:|---:|
| Größter tatsächlicher 3D-Rootschritt | 0,185198262 m | 0,038609661 m |
| Unveränderte Grenze | 0,12 m | 0,12 m |
| Maximale erreichte Höhe auf der 18-cm-Stufe | 0,184476048 m | 0,184476048 m |
| Maximale horizontale Geschwindigkeit | 1,465498090 m/s | 1,465616107 m/s |
| Endposition vor der echten Wand, Z | 0,290316 m | 0,290654 m |
| Testresultat | 181 Prüfungen, 3 Fehler | **187 Prüfungen, 0 Fehler** |
| Engine-/Script-Fehler | Keine | Keine |

Der neue Rootnachweis liest die tatsächliche `global_position` unmittelbar bei jedem Bewegungssample. Er leitet den Weg weder aus einer behaupteten Geschwindigkeit noch aus dem gewünschten Bewegungsbetrag ab. Alle bisherigen Phase1-Prüfungen bleiben erhalten, einschließlich echter 12°-Schräge, beider Fußproben, tatsächlicher Stufenüberquerung, Wandblockade, Geh-/Lauf-/Sprinttempo, Landung und Laufzeit-Invalidierung.

Zwei zusätzliche unabhängige Eingriffe prüfen die zeitlich verlängerte Kollisionsentscheidung:

- Die Stufe wird erst nach dem ersten tatsächlichen Zwischenhub bei 0,024844270 m entfernt. Der Körper steigt danach nicht weiter, fällt auf den realen Boden zurück und bleibt mit maximal 0,033778999 m pro Tick unter der ursprünglichen Rootgrenze.
- Nach dem Zwischenhub bei 0,024838537 m wird eine echte Decke mit nur 5 mm Abstand über der Kapsel hinzugefügt. Es erfolgt kein weiterer Aufstieg und keine Durchdringung der neuen Decke; der größte anschließende Rootschritt beträgt 0,024423828 m.

Der ursprüngliche Core scheitert neben der 12-cm-Prüfung an beiden Voraussetzungen eines realen Zwischenhubs: Er springt sofort auf die volle Stufenhöhe. Die darauf aufbauenden sechs Eingriffsprüfungen werden bei dieser fehlerhaften Ausgangslage ausdrücklich nicht ausgeführt; daher 181 statt 187 Prüfungen. Der endgültige Kandidat erfüllt alle Voraussetzungen und sämtliche Folgeprüfungen.

## Exakte Dateibindung und Wiederholung

- Ursprünglicher Core SHA256: `eea4b58138f72c29c879039848ab803454df83cb1634b146f388e54481e3efaa`.
- Korrigierter Core SHA256: `45292630f1480931fc504580a017e297a4dea1532d649499be7c13be249d7516`.
- Endgültige Regression SHA256: `81f0fb31027d83387a605c2ebc172f830f8011688f13e9cf8c3bdebdc2e49964`.

Die vollständigen [ursprünglichen](evidence/core_stair_continuity_20261130/original_final.log.gz) und [korrigierten](evidence/core_stair_continuity_20261130/candidate_final.log.gz) Engineprotokolle sind verlustfrei komprimiert. Der Quellnachweis bindet zusätzlich Graph, FootPlacement, FootAlignment, Szene, Original-GLB und dessen Importdatei. Der vorhandene zentrale Runner ruft die erweiterte Phase1-Prüfung unverändert auf:

```sh
python tools/check_prototype.py --godot godot --only character_phase1 --report /tmp/imperathen-phase1
```

## Drei getrennte simulierte Reviews und Grenzen

**Godot Architect:** Eine bestehende CharacterBody3D-Autorität, unveränderte öffentliche Schnittstellen und reale Volumenprüfungen; ausschließlich privater Treppenzustand ergänzt. Der vorhandene AnimationTree und die Figurenadapter bleiben angebunden.

**Bug-Hunter/QA:** Der alte Fehler wird mit einer nativen Rootmessung reproduziert. Neue dynamische Landeflächen-/Kopfraumkontrollen verhindern eine dauerhaft geltende Kollisionsfreigabe aus einem vergangenen Tick. Beide tatsächlich ausgeführten Varianten haben keine Engine-/Script-Fehler. Architektur-Generatorregression: 14/0; Indexaktualität: 280 Runtime-Skripte bestätigt; `git diff --check` besteht.

**Lead Integrator:** Der Kandidat wurde erst nach reproduziertem Fehler und bestandenem vollständigem Phase1-Test in die gemeinsame Arbeitskopie übernommen. Der separate Adapterrecorder muss denselben endgültigen Core erneut messen. Die unabhängige physische Kontaktprüfung meldet weiterhin echte Gleitfehler in anderen Kontaktfenstern; dieser Treppenfix erklärt sie nicht als behoben. Vollständige Motion-, Equipment-, Render-, Plattform- und Geräteprüfungen sowie signierte APK-Abnahme bleiben eigenständige Pflichtnachweise.
