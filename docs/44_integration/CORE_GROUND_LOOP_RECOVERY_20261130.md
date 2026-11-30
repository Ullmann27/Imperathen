# Verifizierte Core-Wiederherstellung – 30.11.2026

Diese additive Sicherung basiert auf GitHub `d680784f82e721242ed079dd3d9e6c80c18232c1`. Sie bewahrt exakt die tatsächlich getesteten Runtime-/Recorder-/Testbytes. Jede rekonstruierte Datei wurde vor dem Schreiben gegen ihren beim nativen Lauf aufgezeichneten SHA-256 geprüft; die ältere komprimierte Belegmappe zusätzlich gegen CRC und SHA-256.

Die Sicherung allein ist keine neue vollständige Integrations- oder Releasefreigabe. Der tatsächlich geprüfte gemeinsame Stand enthielt außerdem das separat gesicherte FootPlacement `9e25ea712a245554a3a8bc778a960ebc8601acde4f6be11dd5d978885d36409c` und FootAlignment `b4a06a02f496cbaaeb5bf95012a936d22bcbea2b84dd23f59aab1c6df3460547`. Diese Dateien dürfen bei der Zusammenführung nicht durch die ältere Elternrevision ersetzt werden.

## Belegte Bodenursache und enge Korrektur

Der tatsächliche vollständige Neun-Kommandos-Aufrufer mit Original-Gladiator LOD0 ergab eine Runnaht von **41,8970175 mm > 30 mm**. Der betroffene Shin_R sprang, während sein tatsächlicher Weltfußanker korrekt feststand. Die CharacterBody-Höhe sank auf dem ebenen Kollisionsboden beim Wrap von +0,8397 mm auf −6,6922 mm und kehrte einen Tick später auf +0,8405 mm zurück. Bodenstatus und Normale blieben gültig, keine Treppenbewegung war aktiv.

Die Ursache war die erneut erzwungene Abwärtsgeschwindigkeit von −0,5 m/s auch bei gültigem Bodenkontakt. Die einzige zusätzliche Coreänderung verwendet dort 0,0; Schwerkraft im freien Fall, vorhandener nativer Bodensnap und sämtliche horizontalen Geschwindigkeits-/Beschleunigungswerte bleiben erhalten. Der reale Körper bleibt danach in dieser Serie konstant bei +0,106768683 mm. Die Runnaht sinkt auf **28,5574831 mm**, die Looprotation auf **5,880233°**. Originalassets und Messalgorithmus bleiben unverändert.

Die neue Loopprüfung verwendet vollständig denselben echten Produktionsrecorder: alte Quelle **69 Prüfungen / 1 Fehler**, korrigierte Quelle **69 / 0**. Getrennt markierte Rechenkontrollen auf Kopien der vier tatsächlich erfassten Posen erkennen +7 cm, −7 cm und +20° weiterhin oberhalb der ursprünglichen Grenzen. Diese Kontrollkopien werden nie als neue Engineframes ausgegeben. Alle übrigen numerischen Anforderungen des unveränderten menschlichen Motion-Gates bestanden für diesen einen vollständigen neunfachen Original-Lauf; Frontier und andere Familien bleiben separat offen.

## Tatsächliche weitere Läufe

Mit dem korrigierten Core wurden die vorhandenen Gruppen wiederholt: Phase1 einschließlich echter Treppe, Wand, 12°-Slope und dynamischer Hindernisse **187/0**; Frontier-Equipment **117/0**; Meshy-Core **1821/0**; Upper-Übergänge aller zwölf Militär-LODs **141398/0**, 8508 finale Posen; drei militärische Equipmentvarianten je **117/0**; unabhängige Originalkalibrierung und echte Walk/Run/Sprint-Phasen **8584/0**.

Davor bestand die unveränderte gemeinsame Elf-Gruppen-Baseline auch den vollständigen neunfachen History-Aufrufer **123/0**, den Übergangsrecorder **30/0** und den geometrischen Adapter-Produzenten **46/0**. Dessen tatsächliche Produktwerte blieben ausdrücklich rot: Frontier-Kontakt, Rotations- und Equipmentfehler. Erfolgreiche Produzentenchecks sind keine Produktfreigabe.

**Beleggrenze nach dem Executorreset:** Die jüngsten lokalen All11-/Boden-Roharchive konnten in der zurückgekehrten älteren Dateisystem-Snapshotumgebung nicht wiedergefunden werden. Die tatsächlich beobachteten Werte, Originalhashes und exakt geprüften Quelldateien sind gesichert. Es wird keine Verfügbarkeit der verlorenen vollständigen neuen Rohberichte behauptet. Die älteren Quellen-/Gait-/Transition-/Stair-Belege in diesem Commit sind dagegen vollständig aus erhaltenen Bytes wiederhergestellt. Für die finale gemeinsame Revision müssen die nativen Läufe mit neuen dauerhaft gesicherten Receipts erneut stattfinden.

## Wiederholbare dauerhafte Prüfer

- `res://tests/motion_core_history_test.gd`: Marker `CORE_HISTORY_WIRING_PASS`; kompletter unveränderter Produktionsaufruf, echte konsekutive Historie über alle neun Kommandos; keine Produktfreigabe.
- `res://tests/motion_core_loop_test.gd`: Marker `CORE_LOOP_PASS`; derselbe vollständige Produktionsaufruf, ursprüngliche 0,03-m-/12°-Loopgrenzen und ausdrücklich getrennte arithmetische Störkontrollen.
- Beide erhalten nach `--` optional `--receipt=/absoluter/pfad.json`.

Aufruf nach vollständigem Originalimport: `IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --fixed-fps 60 --script res://tests/motion_core_loop_test.gd -- --receipt=/tmp/core-loop.json`.

[Exakte Daten und Source-Hashes](evidence/core_ground_recovery_20261130/observed-results.json) bewahren die beobachteten Ergebnisse; [Dateimanifest](evidence/core_ground_recovery_20261130/files.json) bindet die wiederhergestellten Bytes.

## Drei getrennte Reviews

Godot Architect: dieselbe einzige CharacterBody-/AnimationTree-Autorität, vorhandener nativer Snap und Fall bleiben zuständig. Versionsgebundene Primärquelle: https://docs.godotengine.org/en/4.7/classes/class_characterbody3d.html .

Bug-Hunter/QA: echter reproduzierter Fehler, kausaler Ein-Zeilenvergleich, unveränderte Qualitätsgrenzen; Recorder, tatsächliche Produktionsbeobachtungen und getrennte Rechenkontrollen klar unterschieden.

Lead Integrator: gesicherte Einzeldateien auf älterer gemeinsamer Elternrevision, noch keine vollständig neu geprüfte Kombination. Keine APK-/Signatur-/Gerätefreigabe, keine Überschreibung separat entstandener Reparaturen.
