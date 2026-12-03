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
| 4 | Einkaufen nach Mission und Verdienst | **gelb** | Kauf, Preis, Geldabzug und Ausrüstung über die Regeln geprüft (Tests aus #3) | Der Stadtmarkt der Kampagne bleibt geschlossen, solange die Händler und Stadtbewohner keine eigenen Figuren haben (`campaign_market_visit_test` rot: „Für den Kampagnenmarkt fehlen die individuellen Händler und Stadtbewohner“). Der Test wurde bewusst nicht angepasst: sein Bestehen ist der Beleg für den Kauf im Lieferweg |
| 5 | Man kommt weiter | **gelb** | `i01_flow_test` 289/0, `i04_flow_test` 44/0, `village_childhood_test` 632/0, Ausbildung im echten `Main` gespielt (`training_lesson_play_test` 33/0) | `i03_flow_test` 106/0 und `campaign_watch_continuity_test` 235/0 seit der Reparatur der Münz-Kamera (siehe „Nullstand“ unten). `opening_flow_test` läuft wieder und meldet fünf benannte Fehler, alle im alten Sechs-Jahres-Spielstand, den die Besetzungssperre anhält. Kein durchgehender Lauf vom Vorspann bis I-09 |
| 6 | Die Geschichte hat einen Schluss | **rot** | Kampagne bis vor I-10 | I-10 bis I-14 sind nicht gebaut; für I-10 fehlen Reiter, Pferde und Angreifer. Es gibt kein Ende |
| 7 | Grafik auf höchstem Niveau | **rot** | Nahaufnahmen aller Hände im echten Renderer unter Linux; Finger, Beugung und Unterarmdrehung überarbeitet (#13); alle elf Meshy-Figuren blinzeln und bewegen beim Reden den Mund (`face_shapes_test` 297/0, Bilder im echten Renderer) | Hinter den Lippen ist kein Mundraum modelliert (voll geöffnet zeigt der Mund gestreckte Lippenfarbe); der zivile Junge blinzelt noch nicht (seine Datei ist in zwei Prüfschranken per Prüfsumme festgeschrieben, Freigabe nötig); Severus' Umhang reißt beim Reden in Splitter; Bemalungsfehler an einzelnen Händen; der Junge taucht am Brunnen 10–19 mm in Kurbel und Eimer ein; kein Bild auf dem Gerät |
| 8 | Alles läuft flüssig | **rot** | – | Keine Messung der Bildrate, weder im Emulator noch auf dem Fold7 |
| 9 | Gehen funktioniert | **gelb** | Sohlenkontakt der elf Meshy-Figuren neu gemessen und im Spiel ausgeglichen (4 722 Clips), `meshy_motion_library_test` 135/0, `frontier_population_test` 1 081 Prüfungen | Der zivile Junge fällt in GitHub in seiner eigenen Sohlenprüfung durch (Rückmeldung zu PR #260); kein Gerätetest |
| 10 | Sprechen mit NPCs funktioniert | **gelb** | `npc_behavior_ui_test` 20/0, `npc_physical_conversation_test` 14/0, `party_conversations_test` 92/0, `story_reactions_test` 62/0; `live_npc_voice_test` 19/0: Julias aufgenommene Zeilen spielen im Dorfgespräch, ihre Lippenspur öffnet den Mund am neuen Modell (die Prüfung startet jetzt über das echte neue Leben statt über den angehaltenen alten Spielstand und sucht Julias Fläche nicht mehr unter dem Namen des alten Baukasten-Körpers) | Stimmen und Lippenspuren fehlen für die neuen Texte (dort bewegt sich der Mund nur im stummen Rederhythmus); kein Gerätetest |
| 11 | NPCs führen ein eigenes Leben | **gelb** | Tagesabläufe, Arbeit, Handelswege, Gesellschaft: `valdora_trade_routines_test`, `frontier_population_test` | `npc_behavior_world_test` 60/0 (an Bremsweg und Wendezeit der Fußgänger vom 02.12. angepasst); mit 3 von 26 sichtbaren Bewohnern ist davon im Bild wenig zu sehen |
| 12 | NPCs reden untereinander, der Spieler kann sich einmischen | **gelb** | Neu: acht Themen, Sprechzeilen über den Köpfen, „E · Mitreden“, drei Antworten, im echten Dorf und im Spieldialog geprüft (`village_talks_test` 52/0) | Kein Bild im echten Renderer, kein Gerätetest; Antworten haben noch keine Folgen |
| 13 | Finger, Handgelenke, Handdrehung bei jeder Figur, Pfoten bei Tieren | **rot** | Elf Meshy-Figuren bestehen `hand_posture_test` (Fingergelenke, Handfläche, Beugung ≤ 80°, Unterarmdrehung je Gelenk ≤ 60°), auch als Figur im Spiel; Nahaufnahmen jeder Hand vorher/nachher; dieselben Grenzen gelten seit der Laufzeit-Handpflege (`hand_care.gd`) auch in Bibliotheksclips, Übergängen und Greifposen (398 Clips gemessen, vorher bis 131° Beugung und 170° am Fingergelenk) | Sextus und Vibius ohne Fingergelenke; der Junge greift am Brunnen durch (`i01_well_grip_test` 62 von 65: Krughenkel 9 mm, Eimerbügel 9 mm, Dauben 13 mm, Kurbel 19 mm – Ursache siehe „Nullstand“); verbleibende Bildmängel einzelner Hände; noch kein Tier mit Skelett im Spiel |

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
- Die zunächst nicht erneut gelaufenen roten Abläufe sind im Abschnitt „Nullstand“ aufgearbeitet.
- Nicht ausgeführt: der volle Testbestand (352 Dateien), jede Bild-, Leistungs- und Geräteprüfung.

## Nullstand: Reparatur der roten Prüfungen ohne Guthaben (03.12.2026, zweiter Durchgang)

Auftrag von Heinz: alles reparieren, was ohne Meshy-Guthaben geht. Jede Prüfung bekam höchstens zwei bis drei
Versuche; was darüber hinausgeht, ist unten als geparkt benannt.

| Prüfung | Vorher | Jetzt | Ursache und Änderung |
|---|---|---|---|
| `i03_flow_test` | 105/106 | **106/0** | Marcus hob die Hände erst ein Bild nach dem Auflegen der Münzen; das erste Bild der Großaufnahme zielte 25° daneben. `present_hands()` hebt sie im selben Bild (`village_person.gd`, `i03_props.gd`). Der Test nimmt zusätzlich die eine Kameraabtastung, die das laufende Spiel in jedem Bild macht (er hält `Main` an) |
| `campaign_watch_continuity_test` | rot | **235/0** | scheiterte an derselben Münz-Kamera |
| `village_person_test` | Skriptfehler | **218/0** | prüfte den erwachsenen Helden und die Soldaten als alte Baukasten-Figur. Jetzt: ohne eigene Figur ist niemand zu sehen und kein Modell benannt; Aussehen und Klinge werden nur an einer vorhandenen Figur geprüft |
| `npc_behavior_world_test` | Skriptfehler + 5 | **60/0** | Angreifer ohne eigene Figur wie oben. Vier Zeitmaße stammten von vor dem 02.12.: Ein Bewohner bremst seither in höchstens 8,1 cm aus (statt im Schritt einzufrieren) und dreht sich mit 3,5 rad/s, bevor er ausweicht |
| `resident_activity_test` | 2 rot (auch in GitHub) | **grün** | Der Korb wird an einem Bewohner mit eigener Figur geprüft (Gaius, wo er installiert ist); ohne Träger darf kein Korb in der Luft hängen |
| Python `android_*_test.py` (367) | 7 Fehler, 4 Abbrüche | **367 grün** | Drei Testaufbauten kannten die Weltqualitätssperre vom 02.12. (`03981409`) nicht und scheiterten an ihr statt am geprüften Punkt. Sie bekommen denselben Stellvertreter wie `android_motion_build_test.py`; die Sperre selbst ist unverändert |
| `opening_flow_test` | Absturz, Zeitgrenze | 5 benannte Fehler | Drei Verweise auf ein entferntes Feld ersetzt. Die fünf Fehler liegen im alten Sechs-Jahres-Spielstand, den die Besetzungssperre anhält – gewollt, bis die Figuren da sind |

**Geparkt und benannt (nicht behoben):**

- **Griff des Jungen am Brunnen** (`i01_well_grip_test` 62/65, Sperrkriterium, Grenze 2 mm unverändert). Gemessen: Jeder
  Griff taucht ein – Krughenkel 9,2 mm, Eimerbügel 8,5/8,9 mm, Dauben 12,8 mm, Kurbel 19,0 mm. Ursache ist kein
  Versatz: Die Hand des Jungen hat für alle vier Finger **ein** gemeinsames Beugegelenk (`FingerCurl`), dazu `Palm`
  und `Thumb`. Eine so geschlossene Hand bildet keine Höhlung; die Eichhilfe `--calibrate-wrap` findet für Stäbe von
  10 bis 20,5 mm Radius bei keiner Schließung Platz in der Fingerbeuge. Der Kurbelgriff ist außerdem ein 3,8 cm
  dicker Vierkant, den eine Kinderhand mit 5,5 cm langen Fingern nicht umschließt. Nötig: gegliederte Finger am
  Original des Jungen (mindestens Grund-, Mittel- und Endglied, Daumen zweigliedrig), Griffwinkel je Stabdicke aus
  der Eichung und ein runder, dünnerer Kurbelgriff. Kostet kein Guthaben, ist aber ein eigener Arbeitsblock.
- **`live_npc_voice_test`**: braucht Gesichtsformen an den neuen Figuren (Block „Gesichter“).
- **`campaign_market_visit_test`**, **`adult_cast_inventory_test`**, alter Spielstand in `opening_flow_test`: rot, weil
  Figuren fehlen. Das ist die gewollte Sperre und verlangt Guthaben.
- **Vier Python-Prüfungen der alten Einheiten** (`attack_lead_foot_test`, `death_ground_contact_test`,
  `meshy_body_seam_test`, `meshy_gait_reach_test`): scheitern nur lokal an den privaten Dateien von Sextus und Vibius
  (`unit_legacy_*`, Importeinstellungen und Kennzahlen passen nicht zum hinterlegten Stand). In GitHub liegen diese
  Dateien nicht. Beide Figuren brauchen ohnehin ein neues Skelett mit Fingern.

GitHub-Prüfungen auf `d67a9805` (vor diesem Durchgang): fünf rot – `headless-regressions` (Korb, behoben),
`physics-contacts` (NPC-Verhalten, behoben), `regression` und `signed-independent-arm64-city` (Python-Aufbauten,
behoben), `render` (I-01 ohne private Figuren: dort beginnt kein Spiel, weil Julia und Silvanus fehlen). Der neue
Lauf nach dem Hochladen ist noch nicht ausgewertet.

### GitHub-Lauf auf `904d635a` ausgewertet (03.12.2026)

- **`headless-regressions`**: die Korb-Prüfung läuft durch; `resident_activity_test` misst jetzt zusätzlich den Abstand
  zwischen linker Hand und Korb (24,6 cm, auf 1 cm), vor und nach dem Wechsel der Detailstufe. Der Lauf bricht danach an
  `LOCOMOTION_FAIL … fehlen Julias und Silvanus' individuelle Figuren` ab: die privaten Figuren liegen im öffentlichen
  Lauf nicht vor.
- **`physics-contacts`**: scheiterte an den fehlenden Werkstatt-Szenen (`IMPERATHEN_WORKPLACE_BAKE_MISSING`). Beide
  NPC-Abläufe holen und backen Taberna und Fabrica jetzt mit dem vorhandenen Werkzeug
  `tools/integration/prepare_local_workplaces.py` (festgeschriebene Prüfsumme, Leserecht auf Actions). Lokal mit den
  echten Werkstätten: 13 Dorf- und Kampagnenprüfungen ohne Fehlerzeile. Das Ergebnis im GitHub-Lauf steht aus.
- **`signed-independent-arm64-city`**: die 367 Python-Prüfungen laufen durch. Danach bricht der Tritt-Abgleich
  (`tools/rebake_melee_kicks.py`) am ersten Import ab: 73 Importdateien für eingebettete Texturen sind seit `995e2411`
  (01.12.) ohne das zugehörige Bild eingecheckt; der erste Import meldet deshalb 146 Fehlerzeilen, der zweite keine
  (Protokolle `import-before.log` / `import-after.log` des APK-Ablaufs).
- **`real-city-arm64-qa-apk`** und **`actual-city-visual-review`** (Bauweg der APK): Import sauber, dann
  `MELEE_TRACKS_INPUT_BLOCKED count=4` – für `adult_scale_reference`, `legionary` und `raider` wird keine zugelassene
  Figur aufgebaut, `axe_fighter` weist die Besetzungsprüfung ab. Lokal identisch. Das ist die gewollte Sperre gegen alte
  Figuren; der Tritt-Abgleich und damit der APK-Bau brauchen zugelassene Kampffiguren (Guthaben).
- Befund ohne Änderung: in den APK-Abläufen prüft `! grep -Eq '…ERROR:' import-before.log` nichts, weil eine verneinte
  Zeile unter `set -e` den Schritt nicht abbricht; dort stehen 146 Fehlerzeilen in einem grünen Schritt.
- **`valdora_solid_world_test`** lokal: mit 1500 s Zeitgrenze bestanden (3729 Prüfungen, 0 Fehler, 682 s); die
  400-s-Grenze des Sammellaufs war zu kurz.
- **Korb am Henkel** (Abnahmehinweis zu `66c15e54`): echter Hakengriff eingebaut, `resident_basket_grip_test` misst
  an der Henkelgeometrie – 13 von 17 Punkten, das 2-mm-Maß ist an der verwachsenen Hand offen (Einzelheiten in
  [VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md](VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md)).

## Offene Welt ab Spielbeginn: Bestandsaufnahme und Reparaturen ohne Guthaben (03.12.2026)

Aufgenommen am echten Startweg (Neues Leben → Vorspann → Dorf) mit einer Sonde durch `main.tscn`, ohne Bildabnahme.

| Punkt | Befund | Stand |
|---|---|---|
| Gehen | 1,97 m in 1,5 s über den Berührungsstick, Tafeln (Übersicht, Arbeit, Menschen, Karte) öffnen | funktioniert, gemessen |
| Sichtbare Bewohner | 11 von 43 haben eine eigene Figur (Julia, Silvanus, Cassia, Aurelia, Severus, Decimus, Gaius, Octavia, Felix, Sextus, Vibius) | 32 warten auf Figuren (Guthaben) |
| Unsichtbare Bewohner | 32 Bewohner ohne Figur standen unsichtbar im Dorf: Kollisionskörper im Weg, Namensschild über leerem Boden, Hinweis „Mit Aelia sprechen“, danach nur die Meldung „Figuren in Arbeit“ | behoben: im gespielten Dorf sind sie abwesend (kein Körper, kein Schild, kein Gespräch, kein Gesprächspartner für andere); Haushalt und Arbeit laufen in den Büchern weiter. Entwicklungs- und Testwelten behalten alle |
| Begrüßung | Fast jeder begann mit „Ich bin gerade bei meiner Arbeit“, auch beim Essen, bei Besorgungen und die Eltern am Frühstückstisch | behoben: Satz richtet sich nach Tätigkeit (Essen, Besorgung) und nach dem, womit die Person beschäftigt ist (Haus, Handwerk, Stand, Kräuter, Amt, Wache) |
| Anwerben | Aurelia bot dem Zwölfjährigen ohne Geld „Als Heilerin anwerben“ als freie Schaltfläche an, die dann scheiterte | behoben: das Angebot zeigt vorher, ob der Vertrag möglich ist, und nennt den Grund (Lohn, Vater muss vor Ort zustimmen) |
| Verdienen | Aufträge der Kindheit zahlen zusammen bis zu 5 Denare | vorhanden |
| Kaufen | Der Junge konnte sein Geld nirgends ausgeben: Stadtmarkt wartet auf Händlerfiguren, Ausrüstungsläden verkaufen erst ab 18 | behoben für das Dorf: Cassia verkauft an ihrem Stand 2 Rationen für 1 Denar (`village_buy_provisions`), gebucht über die Dorfbücher; `village_provisions_test` 24/0 inklusive Speichern und Laden |
| Stadtmarkt | Brot, Oliven, Käse, Tonwaren, Kleidung sind als Daten und Stände vorhanden | gesperrt, bis Händler und Stadtbewohner eigene Figuren haben (Guthaben) |
| Eigenes Leben der Bewohner | Gemessen über 5 Spielminuten ab 9 Uhr im echten Startweg: Gaius geht mit dem Korb auf Besorgung (18 m), Felix verlässt den Platz und kehrt zurück (13,6 m). Die neun namentlichen Figuren (Julia, Silvanus, Cassia, Aurelia, Severus, Decimus, Sextus, Octavia, Vibius) bewegen sich 0,0 m | offen: Die namentlichen Figuren haben feste Posten aus dem Auftragsstand, keinen Tageslauf. Ein Tageslauf für sie berührt die Auftragsorte I-01 bis I-14 und ist ein eigener Arbeitsblock ohne Guthaben |
| Gespräche unter Bewohnern | Regelwerk und Mitreden sind vorhanden (`village_talks_test` 52/0) | in derselben Messung kein einziges Gespräch und kein Mitrede-Angebot: Die elf Figuren stehen zu weit auseinander, die Bewohner mit Tageslauf sind überwiegend abwesend (Figuren fehlen) |
| Schaltflächen des Jungen | Städtebau öffnet die Ansicht, Bauen wird mit Begründung abgelehnt („Deine Familie hat ein Zuhause …“); Landkarte, Gefolge, Atlas, Pause öffnen | funktioniert, gemessen |

Im echten Bild geprüft (Software-Renderer, nicht auf dem Gerät): Cassia an ihrem Stand, das Kaufangebot erscheint ohne Geld gesperrt mit Begründung. Nicht geprüft: ein ganzer Spieltag (3600 s), der abgeschlossene Kauf im Bild, das Gerät.

## Reihenfolge bis zur APK

1. Figuren für Dorf, Händler, Wache und I-10 (größter Block; Guthaben siehe
   [VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md](VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md)).
2. I-10 bis I-14 mit Schluss.
3. Hände von Sextus und Vibius, Griff des Jungen am Brunnen, Gesichter.
4. Rote Abläufe (I-03-Kamera, Wachkontinuität, Marktbesuch, Vorspann-Test) und durchgehender Lauf.
5. Bauweg mit Zugriff auf die privaten Figuren, GitHub-Prüfungen grün.
6. Bildrate und Abnahme auf dem Fold7. Erst danach die APK.

## Nachtrag 03.12.2026 abends: Besuche, Weltbilder, I-01-Vorprüfung, lokaler Testkandidat

| Punkt | Stand | Beleg |
|---|---|---|
| Eigenleben der namentlichen Bewohner | implementiert und getestet: wer Gesellschaft sucht, geht zum nächsten Nachbarn und kehrt zum Posten zurück (`resident_rounds.gd`) | `resident_rounds_test` 14/0; Messung über 5 Spielminuten: Aurelia 54,9 m, Sextus 28,4 m, Decimus 20,0 m, Gesprächspaar Aurelia–Decimus |
| Rundgang des Wächters Severus | offen: 0,0 m, der Weg des Rundgangs wird nicht gefunden | geparkt |
| Rote `import`-Zeile der Prüfläufe | Ursache behoben: 73 Weltbilder zu ihren Importdateien nachgetragen | erster Import 146 → 0 Fehlerzeilen |
| I-01-Renderlauf | bricht früh und benannt an der Besetzungs-Vorprüfung ab, wenn Julia oder Silvanus fehlen | `i01_cast_preflight_test` lokal 28/0; im öffentlichen Lauf gesperrt, weil die privaten Figuren fehlen |
| Lokaler Testkandidat | gebaut und statisch geprüft: `at.heinz.imperathen.qa`, `0.8.2-valdora-20261203.1` (`2026120301`), 1 229 282 876 Bytes, SHA-256 `a3e9f3c23f823a9fc66998fddc09e87a1038de3825e7adbe3c43de715ed49d5b` | Validator 60/60, `apksigner verify` gültig, `zipalign` in Ordnung; private Ablage zurückgelesen |

Der Testkandidat ist auf ausdrückliche Anordnung vom 03.12.2026 entstanden. Er ersetzt keinen Punkt der „Reihenfolge
bis zur APK“: die Schranken des regulären Bauwegs (Schnappschuss-Nachweis, Weltqualität, `melee_tracks`) sind nicht
durchlaufen, auf einem Gerät ist nichts bestätigt. Einzelheiten, Neubau und Übergabe an die nächste Bearbeitung:
[UEBERGABE_WEITERARBEIT_20261203.md](UEBERGABE_WEITERARBEIT_20261203.md).
