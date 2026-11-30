# World-Smoke: belegte Fixture-Ursache und enger Fix

Stand: 2026-11-30T05:57:23.752065+00:00. Arbeitsbasis: `9eec9d9a05191fee65881306d1ff0853911ba3da`.

## Ergebnis

Die vollständige unveränderte Produktionswelt reproduziert den CI-Fehler. Die alte Testposition `(12, 1, 16.8)` liegt in den vorhandenen Kollisionskörpern von `cooper_home`. Die Spielerkapsel bleibt dort während sämtlicher 90 beobachteter Frames fest und erreicht die Palisade nicht. Es handelt sich um einen ungültigen Teststart; ein vorzeitiger Abbruch bei bloßem Bodenkontakt ist in dieser Testrevision nicht vorhanden.

Der gezielte Patch verändert ausschließlich `prototype/scripts/world/world_smoke.gd`. Er verlegt den Anlauf auf `(8, 1, 16.8)`, prüft die echte Kapsel vor dem Start auf Überschneidungen und bindet den vorhandenen Wandkontakt an den tatsächlichen Palisadenkollisionskörper. Der vollständige native Welt-Test mit diesem Patch besteht: **Exit 0 / WORLD_SMOKE_PASS**. Start-Overlap: **0**. Reale Kontaktfläche: **z = 17,75 m**. Kontakt-Normale: **(0, 0, −1)**.

Dies ist die Reparatur und native Verifikation der Gruppe `world`. Die Freigabe des gesamten Spiels oder einer APK wird damit nicht behauptet.

## Ursprünglicher CI-Befund

Pipeline `3130493428`, Build-Job `18474714739`, Gruppe `world`, Zeit `2026-11-30T05:28:39.450128Z`: Exit 1, Fehler „Palisade test must actually reach a blocking wall rather than only touch the ground“. Der Backtrace zeigt auf die zentrale Fehlerausgabe des Tests, ursprüngliche Zeile 194.

Der originale Ausschnitt ist unter `../gitlab/pipeline-3130493428-world-first-failure.log` und der zugehörigen JSON-Datei erhalten. Die laufende GitLab-Pipeline wurde für diese Diagnose weder verändert noch neu gestartet oder abgebrochen.

## Tatsächliche Geometrie und Testablauf

| Bestandteil | Geprüfter Produktionsvertrag |
|---|---|
| Spielerkörper | `CharacterBody3D`; direkte `CollisionShape3D` mit Kapselradius 0,28 m und Höhe 1,8 m; Maske `1 | 4 | 8` |
| Alter Start | `(12, 1, 16.8)` nach dem echten W-Bewegungstest; Geschwindigkeit wird auf null gesetzt |
| Eingabe | Echte physische Taste S, unverändert 1,5 Sekunden bei 60 Physikframes/s; dieselbe Kameradrehung 0,62 rad |
| Rechte südliche Palisade | Vorhandene `InnerLegacyPalisade`, aktiver Layer 1; Boxzentrum `(15.5, 1.25, 18)`, Größe `(25, 2.5, 0.5)` |
| Erwartete Kontaktfläche | Vorderfläche der Box bei z = 17,75 m; Kapselzentrum davor |
| Fassbinderhaus | `cooper_home` bei `(15, 0, 19)`, Variante `valdora_t2_eave`, Originalgeometrie und vorhandene Familienkollision |
| Überlappte Hauswand | `WallWest`: Welt-x 12,00 bis 12,32 m, Welt-z 16,50 bis 21,50 m |
| Weitere Konflikte | Westlicher `SocleSkirt` und `WalkableFloor`; auch die rückwärtige Wand liegt in Reichweite der ursprünglichen Startkapsel |

Die vorhandene Figur wird nicht ersetzt. Kapsel, Bewegungscontroller, Beschleunigung, Kamera, Häuser und Palisaden bleiben für diesen Patch unverändert. Der Test bewegt weiterhin den tatsächlichen Produktions-Player durch dessen normale Physik.

## Vollständige native Reproduktion

`world_smoke_diagnostic.gd` erbt den unveränderten Originaltest. Die einzige Überschreibung beobachtet die vorhandene Kontaktfunktion, protokolliert deren echte Slide-Kontakte und gibt exakt das Ergebnis der Basismethode zurück. Sie verschiebt keine Geometrie und verändert keine Eingabe oder Physik.

Nach belegter Speicherentlastung lief diese vollständige Beobachtungsprobe regulär bis zum gleichen Testfehler durch:

- Exit **1**, Prüfblock **9,422 s**, Peak-RSS **785.264 KiB**.
- Originaler Test-SHA256 vorher und nachher identisch: `95147208c33c5fe40fea2031cfb6f83698a5bcbd435c814b94b42698418e4b0b`.
- Alle **90** beobachteten Frames haben dieselbe Position `(12.09652, 1.0, 17.11094)`.
- In allen 90 Frames werden reale Kontakte zu `cooper_home/FamilyCollision/WallWest`, `cooper_home/FamilyCollision/SocleSkirt` und `cooper_home/WalkableFloor` protokolliert.
- **0** Frames mit dem verlangten südlichen Wandkontakt; die Palisade selbst ist vorhanden und aktiv.
- Der Rest des Testablaufs einschließlich W- und Touch-Bewegung führt zu denselben protokollierten Werten wie im CI-Ausschnitt. Am Ende erscheint genau die ursprüngliche Palisadenfehlermeldung.

Belege: `recovered-baseline-diagnostic.log`, `recovered-baseline-diagnostic-receipt.json` und die kompakte Auswertung `baseline-failure-summary.json`.

Die vorherige kleine isolierte native Geometrieprobe erreichte mit beiden Starts die Palisade. Sie bewies deshalb lediglich die geometrische Startüberschneidung; sie wurde ausdrücklich nicht als vollständige Fehlerreproduktion ausgegeben. Erst der Lauf mit der vollständigen Produktionswelt belegt das tatsächliche Feststecken.

## Enger Patch und erhaltene Prüfstrenge

Der Teststart wird vier Meter seitlich auf die freie Anlaufspur versetzt. Vor dem S-Eingabeblock fragt `_player_overlap_paths()` die realen aktiven direkten `CollisionShape3D`-Kinder des Spielers ab. Die Abfrage verwendet genau deren Shape und globalen Transform, die unveränderte Kollisionsmaske sowie `player.safe_margin`. Ausschließlich der eigene Player-RID wird ausgeschlossen. Fehlt eine aktive Shape vollständig, erzeugt dies einen eigenen Testfehler; eine leere Schleife kann daher keinen Erfolg vortäuschen.

`_has_south_wall_contact()` akzeptiert weiterhin nur die ursprüngliche Normalenbedingung `normal.dot(Vector3.FORWARD) > 0.7`. Zusätzlich muss der aus dem realen Slide-Kontakt gelesene Collider tatsächlich unter dem vorhandenen `InnerLegacyPalisade`-Knoten liegen. Ein Boden oder eine fremde Hauswand kann den Nachweis nicht erfüllen. Der Vergleich erfolgt über die reale Knotenhierarchie des Kontaktobjekts; ein bloß ähnlich benannter Collider genügt nicht.

Die ursprüngliche Endpositionsgrenze `z < 17.6`, die tatsächliche Kontaktpflicht, die Eingabedauer 1,5 s und die realen Körpermaße bleiben erhalten. Es wurde keine Assertion entfernt und keine Grenze gelockert. Der Patch erzeugt keine weiteren Controller oder Assets. Keine `.uid`-Datei und kein Projektcache wurde manuell verändert.

Quellpatch: `world-smoke.patch`. Exakte Vorher-/Nachher-Snapshots: `world_smoke.before.gd`, `world_smoke.after.gd`.

## Kandidatenlauf auf gemeinsamem Stand

Der Lauf startet direkt den regulären `res://scripts/world/world_smoke.gd`, ohne Diagnose-Unterklasse. Er enthält zusätzlich die separat geprüften zwei Landscape-Korrekturen. Die drei beim Bericht vorhandenen Projektänderungen sind:

- `prototype/scripts/world/village/valdora_land.gd`
- `prototype/scripts/world/village/valdora_land.gdshaderinc`
- `prototype/scripts/world/world_smoke.gd`

| Messung | Native Beobachtung |
|---|---|
| Beginn | `2026-11-30T05:54:49.090366+00:00` |
| Ende einschließlich Fingerprint-Sicherung | `2026-11-30T05:55:00.769099+00:00` |
| Engine | Godot 4.7.2 stable, `ed1daf0bf` |
| Exit / Marker | **0 / WORLD_SMOKE_PASS** |
| Prüfblock inklusive Settings-Rücklese | **9.162 s** |
| Peak-RSS der Kindprozesse | **784,116 KiB** |
| Start | `(8.0, 1.0, 16.8)` |
| Startüberschneidungen | **0**, reale Shape-Abfrage |
| Kontakt-Playerposition | `(8.478846, 0.890936, 17.45709)` |
| Kontaktpunkt | `(8.47838, 1.51084, 17.75)` |
| Kontaktnormale | `(0.0, 0.0, -1.0)` |
| Tatsächlicher Collider | `/root/@Node3D@4/@Node3D@5/FrontierVillage/InnerLegacyPalisade/@StaticBody3D@129` |
| Quell-Fingerprint vorher / nachher | `33865f87792551a913927d03f7a50a973732683d57aa4e15b984cb32a22f5016` — identisch |
| Testdatei vorher / nachher | `36c0f925cd884865fbc7803b58fa34b29e359513f1b5059ae65e8e33ccb48ccc` — identisch |

Die vollständigen Daten und Befehle stehen in `candidate-world-smoke-receipt.json`, der unveränderte Output in `candidate-world-smoke.log`. `run_candidate.py` hält den genauen Ablauf reproduzierbar fest.

## Begrenzte Engine-Konfiguration und erfolglose Vorläufe

Vor jeder begrenzten Vollprobe wird ein temporärer `prototype/override.cfg` nur bei zuvor nicht vorhandenem Pfad angelegt. Native Rücklese belegt `editor/import/use_multiple_threads=false` und `threading/worker_pool/max_threads=1`. Diese Einstellungen ändern keine physikalischen Testbedingungen. Nach dem Lauf wird der Override ausschließlich nach identischem Bytevergleich entfernt. Beim erfolgreichen Kandidaten sind beide Nachweise im Receipt `true`.

Die frühen vollständigen beziehungsweise Komponentenversuche endeten mit Signal 9, bevor verwertbare Assertions erreicht wurden. Diese Läufe gelten weder als bestandene Tests noch als Beleg einer gesicherten Engine-Ursache. Ihre Prozessbelege bleiben separat erhalten. Die spätere tatsächliche Reproduktion und der Kandidatenlauf sind hiervon zu unterscheiden.

## Prüfung und Freigabeumfang

**Godot-Architect-Prüfschritt, simuliert:** Bestehende Produktionsschnittstellen und reale CollisionShapes werden benutzt. Neue Hilfsmethoden sind privat und typisiert; der öffentliche Architekturvertrag bleibt gleich.

**Bug-Hunter/QA-Prüfschritt:** Der ursprüngliche Fehler wurde mit 90 tatsächlichen Kontaktbeobachtungen in der vollständigen Welt reproduziert. Ein unabhängiger reiner Quellreview durch `/root/gitlab_build_audit` fand am exakt gehashten Kandidaten keinen konkreten Blocker. Er bestätigte die Vorbedingung, die Behandlung fehlender Shapes, die tatsächliche Palisadenidentität und sämtliche erhaltenen Grenzen. Sein Scope ist Quellprüfung; der spätere native Kandidatenlauf liefert den Laufzeitnachweis. `git diff --check` ist sauber.

**Lead-Integrator-Prüfschritt, simuliert:** Nur die belegbar ungültige Fixture und deren Schutzprüfungen wurden korrigiert. Der vollständige native Welt-Test besteht auf dem im Receipt gebundenen gemeinsamen Quellstand. Die zuvor laufende GitLab-Gesamtsuite bleibt ein eigener historischer Lauf; ein nachfolgender gemeinsamer CI-Stand muss diesen Patch und die übrigen Korrekturen regulär aufnehmen. Es ist kein Merge nach main und keine APK-Freigabe erfolgt.

Der ursprüngliche vollständige Produktions-Fingerprint wurde beim Baselinelauf nicht aufgenommen; dessen Testdatei ist vor/nach bytegebunden, die relevanten Geometriequellen sind separat gehasht. Der Kandidatenlauf bindet den vollständigen Produktions-Fingerprint vor und nach der Ausführung. Zwischen den Vergleichsläufen kamen die ausdrücklich benannten Landscape-Korrekturen hinzu; dies wird nicht als identischer Gesamtquellstand ausgegeben.

## Dateiintegrität

Das maschinenlesbare `world-smoke-repair-inventory.json` enthält die genauen SHA256-Werte aller relevanten Quell- und Belegdateien, lokale Quellstellen, CI-IDs, Native-Receipt-Verweise, erhaltene Grenzwerte und den getrennten Gesamtauslieferungsstatus. Historische Logs wurden nicht umgeschrieben.
