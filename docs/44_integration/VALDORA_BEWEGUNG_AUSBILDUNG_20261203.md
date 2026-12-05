# Valdora: Bewegung aus Meshy, Bodenkontakt, Ausbildung, Reaktionen – 03.12.2026

Fortschreibung von [VALDORA_GESAMTSPIEL_20261203.md](VALDORA_GESAMTSPIEL_20261203.md). Wo sich beide widersprechen
(Bewegungsquelle, Stand der Meshy-Figuren, Guthaben), gilt dieses Dokument.

**Keine Freigabe, keine APK.** Nichts wurde von Hand gespielt, nichts lief im Emulator oder auf dem Fold7, keine
Pflichtprüfung lief in GitHub (Actions startet keinen Job: Kontosperre wegen Abrechnung). Alles Folgende ist lokal unter
Linux geprüft (Godot 4.7.2, Blender 4.3.2). Ein Headless-Messwert ist kein Bild, ein Bild unter Linux kein Gerätebeleg.

## Was dieser Abschnitt ändert

| Bereich | Stand |
|---|---|
| Bewegungsbibliothek | 470 Clips aus Meshys Animationsbereich (26 Pakete), auf jede Meshy-Figur übertragbar; Übertragung jetzt gleichmäßig mit 30 Hz abgetastet |
| Bodenkontakt | an den echten Dreiecken der Füße gemessen; je Figur und Clip ein fester Hub; Prüfung `meshy_sole_contact_test` |
| Ausbildung | zwölf Lektionen an Übungsplätzen: Ausbilder zeigt, Schüler hat begrenzte Versuche, Ringe 0–10 nach Nähe zur Mitte, gutes Ergebnis gibt die nächste, schwerer zu führende Waffe |
| Ausbilder Titus | eigene Meshy-Figur mit Fingerskelett und drei direkt bei Meshy bestellten Kampfclips |
| Rollen | neun Rollen (Ausbilder, Legionär am Pfahl, Drill, Faustkämpfer, Bogenschütze, Wache, Truppenführer, Bote/Gehilfe, Lagerknecht), die ihr Handwerk von selbst zeigen |
| Schlüsselszenen | Regelbaustein für Reaktionen auf einen Vertrauensbruch und für Tisch-/Kaminszenen, dazu ein Darsteller-Knoten |
| Prüfungen | fehlende private Modelle sind jetzt ein Fehlschlag, kein „übersprungen, bestanden" |

## Bewegungsquelle: nur Meshy

Alle 470 Bibliotheksclips stammen aus Meshys Animationsbereich und wurden auf Meshys eigenem Skelett bestellt
(Spenderfigur `story_severus`). Auf die anderen Figuren werden sie übertragen: feste Drehung je Gelenk, Beine über
Zwei-Knochen-Lösung auf die Knöchelziele der Spenderfigur, skaliert mit der Beinlänge.

Gegenprobe an Titus: drei Kampfclips wurden zusätzlich direkt für sein eigenes Skelett bei Meshy bestellt
(`right_hand_sword_slash`, `left_jab_from_guard`, `archery_shot`). Übertragene und direkt bestellte Fassung weichen an
Händen und Füßen im schlechtesten Fall 10–28 mm ab und sind im Bild nicht zu unterscheiden
(`meshy_motion_library_test`, Schranken 45 mm größter / 25 mm mittlerer Fehler, Füße 35 mm).

**Nicht aus Meshy** sind weiterhin: Gehen, Laufen und die 17 Schlagtechniken des zivilen Jungen
(`hero_meshy_italia_civil_0`). Der Umstieg braucht neu gemessene Trefferspuren (`tests/melee_strike_bake.gd`) und ist
offen. Die Bibliothek hat keine Essbewegung; Trinken, Sitzen, Reden im Sitzen und Gesten am Tisch sind vorhanden.

### Zwei Fehler in der Übertragung, behoben

1. **Standort.** Die Übertragung stellte die Hüfte jeder Figur an den Ort der Spenderfigur (× Größe). Figuren mit
   anderem Körperbau standen dadurch bis 57 mm versetzt. Jetzt behält jede Figur ihren eigenen Hüftort und den eigenen
   Abstand der Knöchel unter der Hüfte, abgelesen aus dem gemeinsamen Clip-Paar `pick_up` / `male_bend_over_pick_up`.
2. **Abtastung.** Der Importer dünnt jede Spur getrennt aus; die Übertragung tastete an den Schlüsseln der Hüftspur ab
   und interpolierte kubisch. Bei `sit_lie_bed` schwang das 18 cm durch den Boden. Jetzt gleichmäßig 30 Hz mit linearer
   Interpolation; übertragene und Quellpose stimmen an den Stichproben überein.

## Bodenkontakt

**Befund:** Meshy liefert seine Standclips mit den Sohlen etwa 3 cm unter dem Boden und das Gehen bis 3 cm darüber.
Gemessen auf zwei Wegen, die übereinstimmen: in Blender an den gelieferten Clips
(`tools/characters/scan_meshy_soles.py`) und in Godot durch Nachrechnen der Haut an den Fußdreiecken.
Gelenkhöhen zeigen das nicht: ein gekippter Fuß verdeckt eine eingesunkene Ferse. Die frühere gelenkbasierte Korrektur
war deshalb falsch und ist entfernt.

**Methode:** Je Figur und Clip wird der Hub gespeichert, der die Sohlen auf den Boden stellt (negatives
15. Perzentil des tiefsten Fußpunkts über den Clip). Die Werte stehen in
`prototype/assets/meshy/characters/ground.json` (nur Zahlen), erzeugt durch
`meshy_sole_contact_test -- --bake=…` und `tools/characters/ground_meshy_motion_library.py --bake …`.
Für Figuren ohne eigene Messung gilt der Wert der Spenderfigur aus dem Katalog (`ground_m`, 382 von 470 Clips).
Ohne Bodenbezug bleiben Klettern, freier Fall, Hängen und Schwimmen.

**Grenze der Methode:** Dieselbe Bewegung stellt nicht jeden Körper gleich hoch (Decimus steht 2,6 cm höher als die
Spenderfigur). Spenderwerte sind deshalb nicht übertragbar; jede neue Figur braucht einen eigenen Messlauf
(rund 2,5 Minuten). Gemessen wird auf Detailstufe 1; Stufe 0 und 1 stimmen auf 3 mm überein, die fernen Stufen stehen
bis 5 cm anders (Severus, Stufe 3) – dort sieht man es nicht aus der Nähe, geprüft ist es nicht.

**Schranken der Prüfung** (`meshy_sole_contact_test`, Stufe 0, alle 0,05 s): eigene Clips ±6 mm, übertragene ±15 mm.
Ergebnis siehe Prüfstand.

Im echten Renderer angesehen: Füße vor und nach dem Hub an sieben Figuren (Bildtafel liegt im privaten Arbeitsbereich,
nicht im Repo). Ein Clip mit Ortsbewegung in der Wurzel springt am Ende zurück – offen.

## Ausbildung

Regeln in `scripts/domain/move_unlocks.gd`, Daten in `assets/meshy/motions/move_sets.json`, Spielstand unter
`village.training`. Kampf-, Schieß-, Kletter- und Schwimmbewegungen sind nicht von Anfang an da.

| Lektion | Ort | Voraussetzung | Versuche | Waffe danach |
|---|---|---|---|---|
| Faustkampf: Deckung und gerade Schläge | Übungspfahl | – | 4 | – |
| Faustkampf: Haken und Aufwärtshaken | Übungspfahl | Faust-Grundlagen | 5 | – |
| Faustkampf: Schlagfolgen | Übungspfahl | Haken | 6 | – |
| Tritte und Fußfeger | Übungspfahl | Faust-Grundlagen | 4 | – |
| Holzschwert: Hieb, Stoß und Parade | Übungspfahl | Faust-Grundlagen | 5 | Schweres Übungsschwert |
| Schwert: Folgen und schwere Hiebe | Übungspfahl | Holzschwert | 6 | Gladius |
| Schild: Decken und Stoßen | Übungspfahl | Holzschwert | 3 | – |
| Bogen: Spannen und Schießen | Bogenstand | – | 6 | Jagdbogen |
| Bogen: Schießen in der Bewegung | Bogenstand | Bogen-Grundlagen | 6 | Kriegsbogen |
| Gewandtheit: Ausweichen und Abrollen | Übungsfeld | – | 4 | – |
| Klettern: Leiter, Mauer, Seil | Übungsfeld | Gewandtheit | 4 | – |
| Schwimmen im Fluss | Fluss | – | 3 | – |

Ablauf: Der Ausbilder zeigt jede Bewegung. Der Schüler hat die genannte Zahl an Versuchen; jeder Versuch zählt 0 bis 10
Ringe nach Nähe zur Mitte. Das Ziel wandert nach einer festen Regel der Weltuhr, das Weltmodell entscheidet den
Treffer, das Bild zeigt dieselbe Regel (`scripts/ui/lesson_target.gd`). Die Summe entscheidet über Bestehen; ein gutes
Ergebnis gibt die nächste Waffe der Gattung: mehr Wirkung, mehr Schwanken, kürzere Haltezeit (Bogen 6,0 → 4,5 → 3,2 s;
Schwert 6,0 → 4,5 → 3,5 s). Das schwere Übungsschwert doppelten Gewichts folgt Vegetius, Epitoma rei militaris 1,11.

**Gebaut sind zwei Orte:** Übungspfahl und Bogenstand im Dorf. Übungsfeld und Fluss sind nicht gebaut; ihre drei
Lektionen sind im Spiel nicht erreichbar. Die Stellen der Requisiten sind nicht auf Kollision geprüft.

**Im echten `Main` durchgespielt (headless):** Bogen-Grundlagen von der Interaktion über das Lektionsmenü und sechs
Schüsse bis „gelernt", Jagdbogen erhalten, Spielstand gespeichert und wieder geladen (`training_lesson_play_test`).
Die übrigen Lektionen sind nur über die Regeln geprüft (`move_unlocks_test`). Kein Bild der Lektion im echten Renderer.

## Ausbilder Titus und Rollen

| | |
|---|---|
| Modell | `story_titus_0…3` (privat, nicht im Repo), 1,76 m, 57 Gelenke mit Fingern |
| Eingabe | Textbeschreibung: entlassener Legionär um 45, kurze ärmellose Wolltunika, Ledergürtel, Sandalen, keine Waffe |
| Meshy-Aufgaben | Vorschau `01a23b61-ce6c-7390-a553-6c5d67ede53f`, Verfeinerung `01a23b63-0d47-75aa-a615-e8060f399686`, Skelett mit Fingern `01a23b69-5584-7692-b404-240624745f9b` |
| Original | SHA-256 `ed04e600805d185136fd8b634e2ae059cad31cce7ee8ea6fe936d01962bdf2fb`, im Bauwerkzeug festgeschrieben |
| Clips | Stand (Meshy-Aktion 244), Bereitschaft (Aktion 0), Gehen, Laufen, Reden, Umsehen, Aufheben, Schwerthieb, Gerade, Bogenschuss |
| Zielszene | Übungspfahl und Bogenstand in Valdora |
| Guthaben | 76 (Vorschau, Verfeinerung, zwei Skelette, elf Clips) |
| Prüfung | `meshy_motion_library_test`, `meshy_sole_contact_test`, `training_yard_test` |

**Abweichungen vom Auftrag an Meshy, nicht korrigiert:** kurzer Bart und gebräunte Haut statt glatt rasiert. Titus zeigt
die Bewegungen ohne Schwert und Bogen in der Hand. **Vom Auftraggeber noch nicht angesehen, nicht freigegeben.**
Meshys Aktion 0 ist eine geduckte Bereitschaftshaltung; als ruhiger Stand dient deshalb Aktion 244, die gebeugten Knie
sind im Bauwerkzeug zu drei Vierteln herausgenommen (`stand_tall`).

Rollen (`scripts/visuals/role_performer.gd`, Daten unter `roles`): Eine Figur, die ihr Fach beherrscht, geht ihre
Bewegungen von selbst durch und wendet sich dem Spieler zu, wenn er sie anspricht. Nur Darstellung; nichts davon zählt
Treffer oder ändert den Spielstand. Besetzt ist bisher nur der Ausbilder. Für ein Legionslager fehlen die Figuren:
jede braucht ein eigenes Meshy-Modell (rund 47–52 Guthaben mit Fingern) und einen eigenen Messlauf für den Boden.

## Schlüsselszenen: Reaktion nach Vorgeschichte

`scripts/domain/story_reactions.gd` (reine Regeln, kein Zufall) liest aus `actor_relations.gd`, was zwischen zwei
Personen stand, und gibt eine Folge getakteter Schritte zurück:

| Verhältnis | Reaktion |
|---|---|
| eng (viel Vertrauen, kaum Groll) | 2,5–6 s reglos und ohne Wort, wegdrehen, in eine Ecke sehen; erst danach das nächste Gefühl: Trauer, wo Treue oder Schuld bindet, sonst kalter leiser Zorn |
| belastet (wenig Vertrauen oder alter Groll) | sofort und laut: aufstampfen und schreien oder Finger und zorniges Reden, am Ende abwenden |
| dazwischen | kurze Pause, ungläubiger Blick, dann die Frage |
| fremd | Schulterzucken, abwartender Blick |

Dauer der Sprachlosigkeit wächst mit Vertrauen, Schwere der Täuschung und Jahren der Freundschaft. Für Tisch und Kamin:
trinken (sitzend, stehend), im Sitzen reden, ablehnen, zurücklehnen, hinsetzen, aufstehen, halb zum Feuer gedreht
weiterreden, zuhören. `scripts/visuals/story_actor.gd` spielt die Schritte an einer Figur: dreht den Körper, lenkt den
Blick, hält die Rolle solange an.

**Stand:** Regeln geprüft (`story_reactions_test`). **Noch in keiner Szene der Kampagne verwendet** – eine
Enthüllungsszene gibt es im Drehbuch bis I-09 nicht. Kein Bild einer Reaktionsszene. Gesichter bleiben starr
(kein Blinzeln, keine Mundbewegung); „ausdruckslos" ist also derzeit der einzige Gesichtsausdruck aller Figuren.

## Werkzeuge in diesem Abschnitt

| Werkzeug | Eingabe | Ausgabe | Ziel | Prüfergebnis |
|---|---|---|---|---|
| Meshy (API, vorhandenes Guthaben) | Textbeschreibung Titus; Aktionsnummern aus Meshys Animationsbereich | Original, Skelett mit Fingern, elf Clips; 26 Bewegungspakete auf der Spenderfigur | `story_titus_*`, `assets/meshy/motions/*.glb` (beides nicht im Repo) | siehe Prüfstand |
| Blender 4.3.2 | Original, Skelett, Clips | vier Detailstufen; Sohlenmessung der gelieferten Clips | `tools/characters/build_story_parent.py`, `scan_meshy_soles.py` | Messung stimmt mit Godot überein |
| Godot 4.7.2 | Projekt | Headless-Prüfungen; Standbilder im echten Renderer unter Xvfb | – | siehe Prüfstand |

Meshy-Guthaben am Ende dieses Abschnitts: **713** (445 monatlich, 268 dauerhaft). Keine Käufe und keine Abos durch den
Agenten.

Die Bewegungspakete sind Meshy-Bibliotheksclips auf einer privaten Figur und liegen **nicht im Repo**; ohne sie haben
die Figuren nur ihre eigenen Clips. Ob sie öffentlich abgelegt werden dürfen, entscheidet der Auftraggeber.

## Prüfstand (lokal, Linux, headless)

| Prüfung | Ergebnis | Was sie belegt |
|---|---|---|
| `meshy_sole_contact_test` | 550 / 0, 541 Clips gemessen | Sohlen aller acht Meshy-Figuren an den echten Dreiecken: eigene Clips höchstens 2,8 mm, übertragene höchstens 3,1 mm vom Boden (Stichprobe: 53 übertragene Clips je Figur) |
| `meshy_motion_library_test` | 135 / 0, measured=28 | Übertragung gegen Meshys eigene Fassung, Hände und Füße |
| `civil_youth_library_motion_test` | 20 / 0, measured=6 | ziviler Junge spielt sechs Bibliotheksclips; kein Bodenbeleg |
| `training_yard_test` | 276 / 0 | Übungsplatz, Ausbilder, Rollen |
| `training_lesson_play_test` | 33 / 0 | Bogenlektion durch das echte `Main` samt Speichern und Laden |
| `move_unlocks_test` | 151 / 0 | Regeln aller zwölf Lektionen |
| `story_reactions_test` | 62 / 0 | Reaktionsregeln und Darsteller |
| `action_world_test` | 538 / 0 | Weltbefehle |
| `domain_test` | 330 / 0 (12 Reihen) | Regelkern |
| `meshy_owner_story_test` | 207 / 0 | Besetzung |
| `childhood_integration_test` | 103 / 0 | Kindheit |
| `idle_fidgets_test` | 28 / 0 | Leerlauf-Gesten |
| `i01_flow_test` | 289 / 0 | I-01 |
| `i03_slice_test` | 323 / 0 | I-03, Szenenbau |

**Rot:**

| Prüfung | Stand | Einordnung |
|---|---|---|
| `i03_flow_test` | 105 / 106 | „Lane insert aims at the exact carried coin geometry": Kameraziel und getragene Münze stimmen seit dem Umbau des Dorffreunds auf `story_marcus` nicht überein. Schon im Stand `2ef19cdd` rot, nicht abgeschwächt |
| `campaign_watch_continuity_test` | bricht in I-03 ab | Folge des Befunds darüber; der durchgehende Lauf bis I-09 ist damit derzeit **nicht** belegt |
| `village_person_test` | Skriptfehler Zeile 205 | Prüfung erwartet den alten Dorffreund; nur teilweise umgestellt |
| `adult_cast_inventory_test` | rot | Besetzung unvollständig (gewollte Sperre) |

Nicht erneut gelaufen in diesem Abschnitt: die übrigen Prüfungen des Gesamtspiel-Dokuments.

Prüfungen, die private Modelle brauchen, schlagen ohne sie fehl (vorher: „übersprungen" und bestanden):
`civil_youth_library_motion_test`, `training_yard_test`, `meshy_motion_library_test`, `meshy_sole_contact_test`.
`civil_youth_library_motion_test` gilt nur als `checks=20 failures=0 measured=6`; es belegt weder Bodenkontakt noch
ein Gerät.

**Emulator:** nicht ausgeführt. **Fold7:** nicht ausgeführt.

## Offen

1. Ziviler Junge: Gehen, Laufen und Schlagtechniken noch nicht aus Meshy.
2. Titus: nicht angesehen, Bart und Hautton weichen ab, keine Waffe in der Hand.
3. Decimus: dunkle Textur am Unterschenkel. Julia: Flecken am Kleid (freigegebenes Original, nicht verändert).
   Severus: Umhang geht beim Bücken durch den Arm. Steife Standclips mit gebeugten Knien bei den übrigen Figuren.
4. Clips mit Ortsbewegung in der Wurzel springen am Ende zurück.
5. Übungsfeld und Fluss nicht gebaut; Requisiten des Übungsplatzes nicht auf Kollision geprüft.
6. Kein Bild von Übungsplatz, Lektion oder Reaktionsszene im echten Renderer.
7. Legionslager: keine Figuren.
8. `village_person_test` rot (Umbau des Dorffreunds, älterer Stand); `adult_cast_inventory_test` rot (Besetzung
   unvollständig, gewollt).
9. I-03: Kameraziel trifft die getragene Münze nicht (105/106); dadurch bricht der Gesamtdurchlauf in I-03 ab. Das Bild,
   das Kameraziel und Münzort im selben Schnitt zeigt, fehlt.
10. Alle Blocker aus dem Gesamtspiel-Dokument (I-10, leeres Dorf, Griff am Brunnen, Gesichter, APK, CI) bestehen fort.
