# APK-Abnahmematrix – Stand 03.12.2026

**Ergebnis: Es wird keine APK gebaut.** Von den Kriterien, die Heinz am 03.12.2026 vor jeder APK verlangt hat, ist
keines vollständig erfüllt und auf dem Gerät bestätigt; fünf sind rot. Seine Regel vom selben Tag gilt: Eine APK
gibt es erst, wenn ausnahmslos alles eingearbeitet ist – keine Zwischenstände.

Maßstab: Jede Zeile nennt, was **eingebaut**, was **headless geprüft**, was **im Bild gesehen** und was **auf dem Gerät
bestätigt** ist. Ein grüner Headless-Test ist kein Bild, ein Bild unter Linux kein Gerätebeleg. Auf dem Fold7 oder im
Emulator lief in diesem Abschnitt nichts.

Ampel: **rot** = Pflichtpunkt nicht erfüllt, **gelb** = eingebaut und headless geprüft, aber ohne Bild- oder
Gerätebeleg oder mit benanntem Rest, **grün** = erfüllt und auf dem Gerät bestätigt (kommt noch nicht vor).

## Kriterien des Auftraggebers

| # | Kriterium (Heinz, 03.12.2026) | Ampel | Eingebaut und geprüft | Was fehlt |
|---|---|---|---|---|
| 1 | Alle Charaktere erstellt, ausnahmslos | **rot** | Eigene Figuren haben: der zivile Junge, Marcus, Julia, Silvanus, Aurelia, Decimus, Cassia, Severus, Ausbilder Titus, Gaius, Felix, Octavia; dazu die älteren Originale Sextus und Vibius | 23 von 26 Dorfbewohnern und 7 von 14 Leuten der Dorfwirtschaft ohne Figur (auch der Wagenführer Titus); Händler der Stadt (18), Marktwache (6), Wegstation (1), Stadtbild (12), Stadtbevölkerung (1 396); Reiter, Pferde und Angreifer für I-10. `adult_cast_inventory_test`: 1 476 verlangt, 1 474 offen |
| 2 | Dorfbewohner alle menschlich | **gelb** | Ein benannter Erwachsener wird nur als seine eigene Figur gezeigt oder gar nicht; alte Baukasten-Figuren springen nicht ein (`adult_cast.gd`, Besetzungssperre). Die gezeigten Figuren sind realistische Meshy-Modelle | Das Dorf ist dadurch fast leer. Keine der Figuren ist vom Auftraggeber angesehen und freigegeben. Sextus und Vibius fallen bei den Händen durch (#13) |
| 3 | Shops passen | **gelb** | Regeln und Bestand: `village_economy_test` 191/0, `gear_market_test` 445/0, `city_trade_test` 169/0, `valdora_trade_routines_test` 0 Fehler | Hinter den Ständen der Stadt steht niemand (Händlerfiguren fehlen, #1). Kein Bild eines Kaufs, kein Gerätetest |
| 4 | Einkaufen nach Mission und Verdienst | **gelb** | Kauf, Preis, Geldabzug und Ausrüstung über die Regeln geprüft (Tests aus #3) | Durchgespielt vom verdienten Lohn bis zum Kauf nicht belegt: `campaign_market_visit_test` war zuletzt rot (heute nicht erneut gelaufen) |
| 5 | Man kommt weiter | **gelb** | `i01_flow_test` 289/0, `i04_flow_test` 44/0, `village_childhood_test` 632/0, Ausbildung im echten `Main` gespielt (`training_lesson_play_test` 33/0) | `i03_flow_test` 105 von 106 (Münz-Kamera, geparkt); `campaign_watch_continuity_test` zuletzt rot; `opening_flow_test` läuft nicht (der Test greift auf ein Feld zu, das es nicht mehr gibt). Kein durchgehender Lauf vom Vorspann bis I-09 |
| 6 | Die Geschichte hat einen Schluss | **rot** | Kampagne bis vor I-10 | I-10 bis I-14 sind nicht gebaut; für I-10 fehlen Reiter, Pferde und Angreifer. Es gibt kein Ende |
| 7 | Grafik auf höchstem Niveau | **rot** | Nahaufnahmen aller Hände im echten Renderer unter Linux; Finger, Beugung und Unterarmdrehung überarbeitet (#13) | Gesichter starr (kein Blinzeln, keine Mundbewegung); Severus' Umhang reißt beim Reden in Splitter; Bemalungsfehler an einzelnen Händen; der Junge taucht am Brunnen 10–19 mm in Kurbel und Eimer ein; kein Bild auf dem Gerät |
| 8 | Alles läuft flüssig | **rot** | – | Keine Messung der Bildrate, weder im Emulator noch auf dem Fold7 |
| 9 | Gehen funktioniert | **gelb** | Sohlenkontakt der elf Meshy-Figuren neu gemessen und im Spiel ausgeglichen (4 722 Clips), `meshy_motion_library_test` 135/0, `frontier_population_test` 1 081 Prüfungen | Der zivile Junge fällt in GitHub in seiner eigenen Sohlenprüfung durch (Rückmeldung zu PR #260); kein Gerätetest |
| 10 | Sprechen mit NPCs funktioniert | **gelb** | `npc_behavior_ui_test` 20/0, `npc_physical_conversation_test` 14/0, `party_conversations_test` 92/0, `story_reactions_test` 62/0 | `live_npc_voice_test` lief zuletzt in die Zeitgrenze; Stimmen und Lippen fehlen für die neuen Texte; kein Gerätetest |
| 11 | NPCs führen ein eigenes Leben | **gelb** | Tagesabläufe, Arbeit, Handelswege, Gesellschaft: `valdora_trade_routines_test`, `frontier_population_test` | `npc_behavior_world_test` zuletzt rot; mit 3 von 26 sichtbaren Bewohnern ist davon im Bild wenig zu sehen |
| 12 | NPCs reden untereinander, der Spieler kann sich einmischen | **gelb** | Neu: acht Themen, Sprechzeilen über den Köpfen, „E · Mitreden“, drei Antworten, im echten Dorf und im Spieldialog geprüft (`village_talks_test` 52/0) | Kein Bild im echten Renderer, kein Gerätetest; Antworten haben noch keine Folgen |
| 13 | Finger, Handgelenke, Handdrehung bei jeder Figur, Pfoten bei Tieren | **rot** | Elf Meshy-Figuren bestehen `hand_posture_test` (Fingergelenke, Handfläche, Beugung ≤ 80°, Unterarmdrehung je Gelenk ≤ 60°), auch als Figur im Spiel; Nahaufnahmen jeder Hand vorher/nachher | Sextus und Vibius ohne Fingergelenke; der Junge greift am Brunnen durch (`i01_well_grip_test` 62 von 65: bis 19 mm in der Kurbel); verbleibende Bildmängel einzelner Hände; noch kein Tier mit Skelett im Spiel |

## Technische Voraussetzungen für einen Bau

| Punkt | Stand |
|---|---|
| GitHub-Prüfungen des Arbeitszweigs | Auf `c2186d9e` 13 von 21 rot, darunter Sohlenlauf, Besetzung und Griff des Jungen sowie der Fold7-Kandidat |
| GitLab-Pipelines | Starten nicht: Rechenminuten erschöpft (`ci_quota_exceeded`) |
| Private Figuren im Bau | Die Figuren liegen nicht im öffentlichen Repo; die Bauwege haben keinen Zugriff darauf. Ohne sie wäre eine APK ohne Besetzung |
| Gerät | Keine Abnahme auf dem Fold7, kein Emulatorlauf in diesem Abschnitt |
| Letzte nachgewiesene QA-APK | GitLab-Job 18493189240, Paket `at.heinz.imperathen.qa`, Commit `bd4b7115` – älterer Stand, keine Freigabe |

## Begrenzte Prüfung

Heinz hat verlangt, streng zu prüfen und trotzdem keine Dauerschleife zu fahren. Deshalb:

- Heute neu gelaufen sind die Prüfungen, deren Gegenstand sich geändert hat (Hände, Besetzung, Ausbilder,
  Dorfgespräche, Sohlen) und je ein Lauf für Handel, Gespräch, Bevölkerung und Ablauf.
- **Nicht erneut gelaufen**, weil seit dem letzten roten Ergebnis vom selben Tag nichts daran geändert wurde:
  `campaign_watch_continuity_test`, `campaign_market_visit_test`, `npc_behavior_world_test`, `live_npc_voice_test`.
  Sie gelten als rot. `village_person_test` bricht mit Skriptfehler ab (Zeile 205: erwartet einen erwachsenen Helden,
  den die Besetzungssperre nicht mehr zeigt).
- Nicht ausgeführt: der volle Testbestand (352 Dateien), jede Bild-, Leistungs- und Geräteprüfung.

## Reihenfolge bis zur APK

1. Figuren für Dorf, Händler, Wache und I-10 (größter Block; Guthaben siehe
   [VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md](VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md)).
2. I-10 bis I-14 mit Schluss.
3. Hände von Sextus und Vibius, Griff des Jungen am Brunnen, Gesichter.
4. Rote Abläufe (I-03-Kamera, Wachkontinuität, Marktbesuch, Vorspann-Test) und durchgehender Lauf.
5. Bauweg mit Zugriff auf die privaten Figuren, GitHub-Prüfungen grün.
6. Bildrate und Abnahme auf dem Fold7. Erst danach die APK.
