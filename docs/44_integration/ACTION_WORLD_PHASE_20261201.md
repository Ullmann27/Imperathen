# Action-World: nachgewiesene Vorbereitung vor Kampfbeginn

## Ergebnis

Der gezielte native Lauf vom 1. Dezember 2026 besteht mit **538 Prüfungen, null Fehlern und Exitcode 0**. Die Laufzeit beträgt 45,56 Sekunden. Verwendet wurden die echte `main.tscn`, Godot `4.7.2.stable.official.ed1daf0bf` und der bestehende Runner mit separaten, temporären XDG-Verzeichnissen. Dessen Vorher-/Nachher-Prüfung bestätigt unveränderte Bytes aller **4.535 Eingangsdateien** während dieses Laufs.

Dieser Fix verändert ausschließlich `prototype/tests/action_world_test.gd`. Er ändert weder Kampflogik noch Angriffszeiten, Freischaltungen, Kosten, Kollisionsregeln oder Speicherverhalten. Der Test läuft mit Headless-/Dummy-Renderer; er ist kein Bild-, Geräte- oder APK-Nachweis. Die vollständige 42er-Kohorte muss anschließend auf dem gemeinsamen Stand erneut laufen.

## Ursache der ursprünglichen 13 Fehler

Die unveränderte vorige 42er-Kohorte meldete für `action_world` 60 Prüfungen und 13 Fehler: die Gesamtzahl von 14 Lernkontakten sowie die zwölf unmittelbar nach dem UI-Signal geprüften Technikstarts. Die zwölf später geprüften Einzelkontakte gehörten nicht zu den Fehlern. Originalprotokoll und vollständige damalige Quellenbindung sind verlustfrei erhalten.

Der Test erwartete einen synchronen Domainstart. Die inzwischen vorhandene Laufzeit bereitet zuerst die Jugendpose vor: `GameWorld._attack()` setzt den Pending-Auftrag; `_advance_pending_attack()` lässt erst bei Bodenkontakt, Stillstand und abgeschlossener Vorbereitung genau einen Domainbefehl zu. `VillagePerson.COMBAT_ENTRY_SECONDS` beträgt 0,12 Sekunden. Eingaben während eines noch laufenden Angriffs werden abgewiesen. Das alte Wiederholungsraster von 46 Takten ab UI-Eingabe konnte deshalb den nächsten Angriff während der vorherigen Aktion anfordern.

Der neue Lauf beobachtet diese Abfolge direkt: **alle 29 zugelassenen Angriffe benötigen acht Vorbereitungstakte**. Ein vollständiger linker Jab umfasst danach 38 Domain-Takte, ein rechter 41; das ergibt bei diesen beobachteten Starts 46 bzw. 49 Takte ab Eingabe. Schon der alte erste Folgebefehl nach insgesamt 41 Takten lag vor der tatsächlichen Idle-Grenze. Die zwölf unmittelbaren Startprüfungen lagen jeweils vor der Zulassung.

Die Vergleichsläufe unterscheiden sich außerdem in drei separat durch den kanonischen City-Generator erneuerten Stadtdateien. Diese sind in `run-provenance.json` einzeln aufgeführt. Sämtliche anderen gebundenen Eingänge, einschließlich Kampflaufzeit, stimmen mit der ursprünglichen roten Kohorte überein. Das Ergebnis wird daher nicht als isolierter Testdatei-A/B-Lauf dargestellt.

## Präziserer Testvertrag

Der bestehende Harness wartet weiterhin auf echte Engine-Physikframes und führt seine unveränderten Main-/World-Aufrufe mit `1/60` Sekunden aus. Die neuen Helfer verändern keinen Kampfzustand und treiben die Pose nicht künstlich voran.

- **Startgrenze:** höchstens 30 Frames bis zu tatsächlichem Bodenkontakt und planarem Stillstand; danach müssen Domain und Pending-Auftrag idle und die gewünschte Technik bereits verfügbar sein.
- **Vorbereitung:** der echte UI-Befehl muss dieselbe Pending-Technik und Pose setzen. Bis zur Zulassung bleiben Befehlszähler, Domainzeit und Treffer unverändert; Ausdauer darf durch reguläre Erholung steigen, aber nicht verbraucht werden. Die Wartegrenze folgt `ceil(COMBAT_ENTRY_SECONDS * 60) + 2`, hier zehn Takte.
- **Zulassung:** genau ein echter `village_unarmed_attack`-Befehl, die angeforderte Technik, Domainzeit null sowie geleerte Pending-/Vorbereitungszustände sind erforderlich. Die Zulassung darf selbst keinen Treffer verbuchen.
- **Kontakt:** die Messung verwendet nun `Combat.measured`, `strike_kit` und `strike_scale` mit dem tatsächlichen Spielzustand. Beim geprüften Kind ergibt das `youth_civil` und Maßstab `1.0`. Vor dem gemessenen Kontaktframe bleibt die Trefferzahl unverändert; genau am gemessenen Frame muss ein Treffer entstehen. Im Lauf geschieht das für den ersten Jab im elften Domain-Takt.
- **Rückkehr zu idle:** begrenztes Warten nach der unveränderten Technikdauer statt eines pauschalen zusätzlichen Puffers; Domain, Pending-Auftrag und Vorbereitung müssen leer sein. Der Befehlszähler darf dabei nicht steigen.

Die bisherigen harten Ergebnisse bleiben erhalten: **14 echte Lernkontakte**, danach **alle zwölf waffenlosen Techniken mit jeweils genau einem Kontakt**, Ablehnung der für das Kind gesperrten Waffen, null Kontakt durch die Wand und ein Kontakt nach deren Entfernung. Jeder einzelne Lernangriff wird zusätzlich auf genau einen Kontakt geprüft. Bewegung, Körperabstand, Kindalter und fehlende Erwachsenenzertifizierung bleiben Teil desselben Tests.

Pause wird jetzt an zwei wirklichen Grenzen geprüft: während der Vorbereitung ohne Domainbefehl, Ausdauerkosten oder Kontakt und nach bereits erfolgter Domainzulassung. Beide Fälle müssen die Vorbereitung und Warteschlange räumen. Die bisherigen Prüfungen für abgebrochene Bewegung, fehlende nachträgliche Treffer, validiertes Speichern und Fortsetzen bleiben bestehen. Nach dem echten Neustart sind **27 Übungstreffer** erhalten: 14 Lernkontakte, zwölf Technikprüfungen und ein freier Kontrollkick; der blockierte Kick und beide abgebrochenen Pausenangriffe liefern keinen weiteren Treffer.

## Ausführung und Quellenbindung

```bash
IMPERATHEN_ACTION_REPORT=/tmp/imperathen-native-20261201/action-world-phase-1/action-world-phase.json \
python3 -B tools/check_prototype.py \
  --godot /usr/local/bin/godot --jobs 1 \
  --report /tmp/imperathen-native-20261201/action-world-phase-1 \
  --only action_world
```

Arbeitsverzeichnis: `/tmp/imperathen-recovery-20261201`. Basis-Commit: `6818a4eb19aa1f2c7027e1d0d7bfaa988ea4b195`; der vollständige Eingangsmanifest bindet zusätzlich die noch nicht committeten Arbeitsbaumbytes.

| Bindung | SHA-256 |
| --- | --- |
| Test im erfolgreichen Lauf | `dff61cc6f505aa389ef39d69306c44959cc25196b635a6e16c089589a241917b` |
| Test im ursprünglichen roten Lauf | `831cd1843661f81d08d561f8d3e025c821df23473aa32dcb0cadd74b23f6e042` |
| Erfolgreicher gesamter Eingangs-Fingerprint | `bb47f1a611801faba88b454b099df78d84cd530bff2fdda0aa4bf7cbc63c5770` |

## Belege

Alle folgenden Dateien liegen unter `evidence/action_world_phase_20261201/`. Die Kopien wurden nach dem Schreiben vollständig auf Bytegleichheit mit den ursprünglichen Laufdateien geprüft.

- `original-final42-action-world.log` und `original-final42-validation.json`: ursprünglicher Fehlversuch samt vollständigem Eingangsmanifest.
- `action-world-phase1.log`: unverändertes erfolgreiches Engineprotokoll mit Phasenereignissen und Abschlussmarkern.
- `action-world-phase1-metrics.json`: 118 Phasenereignisse einschließlich Entry-/Recovery-Taktzahlen und der ursprünglichen Bewegungs-/Speichermetriken.
- `action-world-phase1-validation.json`: unveränderter Runnerbericht mit allen 4.535 Eingangshashes, Markerprüfung, Exitcode und Vorher-/Nachher-Bindung.
- `run-provenance.json`: exaktes Kommando, Ursprungspfade, Kopie-/Readback-Hashes und die vier tatsächlich unterschiedlichen Eingänge zwischen beiden Läufen.
- `SHA256SUMS.txt`: Integrität der Belege, dieser Dokumentation und der getesteten Testdatei.
