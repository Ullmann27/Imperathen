# IMPERATHEN – Gesamtinventar der Claude-Sitzung (02.–05.12.2026) und Auftrag zum APK-Zusammenbau

Du übernimmst IMPERATHEN (Godot 4.7.2, Android, Zielgerät Galaxy Z Fold7) von Heinz. Antworte auf Deutsch, beginne mit dem Ergebnis, ohne Floskeln. Trenne strikt zwischen implementiert, Headless getestet, im Bild geprüft und auf dem Gerät bestätigt.

Diese Übersicht stammt aus der Claude-Code-Sitzung `session_016mth9WwyYdS7hjFr7XpsS8`. Sie lief vom 02.12.2026, 20:25 UTC, bis 05.12.2026. Jeder Commit dieser Sitzung trägt die Zeile `Claude-Session: https://claude.ai/code/session_016mth9WwyYdS7hjFr7XpsS8`. Alle 153 Commits findest du mit:

`git log --all --since=2026-12-02 --grep=session_016mth9WwyYdS7hjFr7XpsS8`

## 0. Ehrliche Bilanz zuerst

- Die einzige APK aus dieser Arbeit, die Heinz auf dem Gerät getestet hat, ist **8ae4a842**. Sein Befund: Gehen extrem schlecht, Hände beim Sprechen viel zu schnell, kein sichtbarer Mund, Ruckeln, Bildfehler, kein Filmgefühl. **Gegenüber vorher hat er keine Verbesserung gesehen.**
- Viele Prüfungen der Sitzung liefen nur ohne Bildausgabe am Rechner (Headless); sie sind grün, belegen aber kein gutes Spielgefühl. Der Bewegungstest prüft zum Beispiel nur Tempo und Clipnamen und hat den kaputten Gang nicht erkannt.
- Die Ursachen sind analysiert in `docs/44_integration/handover_20261205/regression_rootcause_8ae4a842.json` (Zweig `qa/imperathen-valdora-playable-kuwojo`). Einige Rückschritte kommen **direkt aus Commits dieser Sitzung**:

| Befund | Ursache |
|---|---|
| **Gehen** | Seit dem Wechsel auf den Meshy-Jungen (a1b5d872, 41fee4d1, e188da73) hält die Fußsperre schwingende Füße am Boden und drückt das Becken 16 cm hinunter. Dazu kommt ein Sprung an der Schleifennaht von march/run (8,1 cm Fußsprung) und ein falscher Startphasenwert (`village_person.gd:1251`, `:2154`). |
| **Ruckeln** | Meshy-Bibliotheksclips werden zur Laufzeit auf dem Hauptthread übernommen; e188da73 hat Arbeits- und Winkclips für alle Meshy-Bewohner zugeschaltet. Gemessen am Desktop: Einzelbilder von 195–262 ms. Dazu kommen synchrones Nachladen der Detailstufen (260–330 ms), unkomprimierte Meshy-Texturen (762 MiB im Familienhaus) und das 3- bis 6-Fache des Draw-Budgets. |
| **Gesten** | `village_person.gd:1331` presst Sprech- und Zuhörclips in feste 1,7 s bzw. 3,6 s; `conversation_performance.gd:34-35` presst Gesten in 2,8–4 s. Ergebnis: 2- bis 7-mal zu schnell. |
| **Mund** | Die Kiefer-Form der Meshy-Figuren öffnet nur 6°, FaceDriver bildet sie 1:1 wie einen 12°-Kiefer ab: zu klein zum Sehen. Dorfgespräche haben keine Sprachaufnahme. Der Meshy-Junge hat gar keine Gesichtsformen. |
| **Bild** | I-00 zeigt ein leeres Feld: Commit 8d5545ef hat die Legion entfernt, der zugelassene Meshy-Legionär wurde nie angeschlossen. Außerdem: Becher in Eimergröße (21 cm), gelber Ring unter dem Spieler (`game_world.gd:1184`), Hinweisfeld überdeckt die Questkarte, weißer Streifen durch Desktop-Gras im Prolog. |

- Nicht auf einem Gerät gemessen ist der Ruckel-Teilfix (Clipübernahme im Hintergrund, Commit 82dedc11). Er ist noch nicht in die Dorffiguren eingebunden und in keiner APK.

## 1. Wo alles liegt

### 1a. Öffentliche Repositories (beide öffentlich, keine privaten Dateien hochladen)

- GitHub `Ullmann27/Imperathen` hat alle Zweige (471). GitLab `Ullmann27/Imperathen` (Projekt 89577832) hat 399 Zweige. Die Archiv- und Sicherungszweige aus 1c fehlen auf GitLab noch (etwa 10 GiB).
- **Hauptzweig dieser Arbeit:** `qa/imperathen-valdora-playable-kuwojo`. Er steht auf GitHub und GitLab auf `7b44e611` und enthält 82 Commits dieser Sitzung. Draft-PR #260 gehört dazu; dort nicht kommentieren.
- **GitLab-Build-Auslöser:** Zweig `claude/imperathen-valdora-playable-kuwojo` auf GitLab, Stand `8ae4a842`.
  - Ein Push dorthin startet `.gitlab/ci/valdora-qa-candidate.yml` (etwa 36 Minuten, bezahlte Minuten).
  - Diesen Zweig nie auf GitHub pushen und nur für genau einen gewollten Build pushen.

### 1b. Was andere KIs seit gestern Abend auf meiner Arbeit aufbauen (abstimmen, nicht überschreiben)

- GitLab `qa/imperathen-prolog-repair-20261206` (`cc4cc62d`, 06.12., Autor „Heinz Ullmann“) bringt 5 Commits auf `7b44e611`:
  - Valdora-Vegetation im Prolog ausgeblendet;
  - freie Meshy-Hand am Brunnen bleibt offen;
  - Auftragstext beim Krug-Hinweis bleibt sichtbar;
  - Silvanus im Frühstücksdialog frei im Bild;
  - gelbe Spielermarkierung nur in Übersichten.
- Privates GitLab-Projekt `Ullmann27/imperathen-figuren-privat`, Zweig `handoff/imperathen-reparatur-20261206` (`67cd79f`): Priscilla-Fernmodelle, Eimer- und Kruggriff, Gangmessung.
- Drive-Ordner „IMPERATHEN – Priscilla Figurenprüfung 2026-12-06“, `<Drive-ID im Chat-Prompt>`.
- `feature/copilot-ostweg-kalkhof` (`87a05795`, Copilot) baut auf meiner Arbeit auf; 2 Commits sind nicht in `qa`.
- Astras Zweige (`feature/astra-offene-welt-20261204`, `feature/astra-freispiel-sonnenuhr-20261205`, `qa/astra-save-height-test-20261205`) sind vollständig in `qa` enthalten.

### 1c. Archiv- und Sicherungszweige, die ich angelegt habe (nur auf GitHub)

- `figuren-archiv-20261204` (`f09c95ff`): Figuren-Archiv aus dem privaten GitLab-Projekt, 4 Teile, Originale der Dorfbewohner.
- `figuren-archiv-20261205` (`b79405f4`): Laufzeitdateien des Testkandidaten e188da73. Das ist das **Build-Overlay**: `MANIFEST.sha256`, 3255 Dateien mit Kampf-GLBs, Bewegungspaketen und `.import`-Dateien. Seit Heinz' Entscheidung vom 05.12. ist es öffentlich.
- 68 Zweige `meshy-sicherung-20261204/*`: alle Meshy-Rohdaten (Originale, Rigs, Clips), Arbeitsstände, Bewegungsbibliothek, Menschen- und Tierbibliothek.

### 1d. Privates GitLab-Projekt `Ullmann27/imperathen-figuren-privat` (Zweig `main`, Stand `d8a216d`)

- Enthält die Testkandidaten-APKs vom 03.12. über Git LFS:
  - d8361241 = 0.8.2-valdora-20261203.1, SHA-256 `a3e9f3c2…49d5b`;
  - afa98b3f = …20261203.2, SHA-256 `ce4e41ab…64a9c`;
  - 4b8929e0 = …20261203.3, SHA-256 `bf41c7ae…be941f`.
- Außerdem Meshy-Rohdaten (Aurelia, Decimus, Cassia, Severus), Rohclips der Bewegungsbibliothek (4 Teile), Importdateien der Story-Figuren und die Übergabe an Astra.
- Ebenfalls dort liegt der **QA-Signierschlüssel** der Testkandidaten. Er bleibt privat: nie kopieren, nie ausgeben.

### 1e. APKs

| APK | Quelle | SHA-256 | Ablage |
|---|---|---|---|
| IMPERATHEN-Valdora-TEST-d8361241.apk (03.12.) | lokal gebaut | a3e9f3c23f823a9fc66998fddc09e87a1038de3825e7adbe3c43de715ed49d5b | privates GitLab-Projekt, LFS |
| IMPERATHEN-Valdora-TEST-afa98b3f.apk (03.12.) | lokal gebaut | ce4e41abe760b828668d889e0ce14f26a602d130ff24304667c64fc421164a9c | privates GitLab-Projekt, LFS |
| IMPERATHEN-Valdora-TEST-4b8929e0.apk (03.12.) | lokal gebaut | bf41c7ae10b5f1ab04c9e66830b31b65a729585ca70aad4a37e7476e00be941f | privates GitLab-Projekt, LFS |
| IMPERATHEN-Valdora-TEST-e188da73.apk (05.12.) | lokal gebaut | 40ee66166bd931c13832875f486a5dbbf1528b39717320369b6a4028630a683b | Drive `apk_e188da73_teile_20261205` |
| **IMPERATHEN-Valdora-QA-8ae4a842.apk** (05.12., an Heinz geliefert) | GitLab-Job 18679786769 | 099463e2bac11d511bbaa75f3a8930cf34c1e3ccff464f88216a5663dc90cdfd | siehe unten |

- **8ae4a842:** 1.586.732.460 Bytes, Paket `at.heinz.imperathen.qa`.
  - Im GitLab-Paketregister unter `packages/generic/imperathen-valdora-qa-apk/8ae4a842-job18679786769/IMPERATHEN-Valdora-QA-8ae4a842.apk`.
  - Auf Drive als 227 Teile zu je 7.000.000 Bytes; jedes Teil ist SHA-geprüft. Zusammensetzen mit `cat *.apk.001 … *.apk.227`, dann den SHA-256 prüfen.
- Ältere Referenz-APK aus der Zeit vor dieser Sitzung: GitLab-Job 18493189240 (`imperathen-qa-apk/bd4b7115…`), siehe `PROJECT_APK_PROFILE.md`.

### 1f. Google Drive (privat)

Hauptablage meiner Sicherungen ist der Ordner „Nachtrag 2026-12-04 – Meshy-Rigs, Bewegungen und Modelle“, `<Drive-ID im Chat-Prompt>`. Er enthält etwa 80 Unterordner:

- `rig_story_*`: Julia, Silvanus, Aurelia, Decimus, Cassia, Severus, Marcus, Titus, Terentia, Rutilus, Philon, Malchio, Octavia, Gaius, Felix.
- `rig_combat_*`: Legionär, Held, Held 1. Ordnung, Plünderer, Bogenschütze, Speerträger, Offizier.
- `rig_town_pool_*`: 12 Stadtfiguren.
- Weitere Rigs: `rig_wolf_*`, `rig_roe_deer_*`, `rig_livia/marius/priscilla/publius/octavia_original/peasant_woman_*` sowie `rig_hero_meshy_italia_civil_01a23b37`.
- `modelle_*` nach Meshy-Auftragsart und Datum.
- `bibliothek_menschen_neu_20261204`, `bibliothek_menschen_rest_kampfeichung_20261204`, `bibliothek_tiere_wolf_20261204`, `bewegungsbibliothek_projektneutral_20261204`, `arbeitsstand_kampffiguren_20261204`, `ergaenzung_kampf_nachbestellung_20261204`.
- `stadtfiguren_gebaut_20261204` (`<Drive-ID im Chat-Prompt>`), `gebaeude_gebaut_20261204` (`<Drive-ID im Chat-Prompt>`).
- Prüfbilder:
  - `pruefbilder_nahkampf_20261204`;
  - `pruefbilder_dorf_gebaeude_20261204`, `pruefbilder_hoefe_gebaeude_20261204`, `pruefbilder_hafen_gebaeude_20261204`;
  - `kaelte-pruefbilder-20261205`;
  - `pruefbilder_20261205_e188da73` (`<Drive-ID im Chat-Prompt>`).
- Meshy-Junge: `meshy-junge-neurig-01a24579-20261205` (`<Drive-ID im Chat-Prompt>`), `meshy-junge-neu-mi3d-01a245b8-20261205` (`<Drive-ID im Chat-Prompt>`), `meshy-junge-fingerrig-bewegungen-01a245c8-20261205` (`<Drive-ID im Chat-Prompt>`), `meshy-junge-spielfigur-bau-20261205` (`<Drive-ID im Chat-Prompt>`).
- APK-Teile: `apk_e188da73_teile_20261205` (`<Drive-ID im Chat-Prompt>`) und `apk_8ae4a842_gitlab_teile_20261205` (`<Drive-ID im Chat-Prompt>`).

**Nicht von mir:** Der Ordner „IMPERATHEN – Valdora 2026-12-03“ (`<Drive-ID im Chat-Prompt>`, unter „IMPERATHEN Desktop Bridge“) enthält Pakete einer anderen KI, unter anderem Quelle-73156031, Hafen- und Schulfiguren, Capua, Julia und START-HIER-d228fe66. Ich habe ihn nur gelesen. Die Hafen- und Schulfiguren daraus sind nicht eingebaut (Pakete über 10 MB).

### 1g. Meshy-Käufe (Details in `docs/44_integration/handover_20261205/kaufinventar/`; das Inventar hat keine Schlusssynthese)

- Gesamtsicherung: 63 Gruppen, 2.858 Dateien (30,7 GB roh). 77 Dateien waren bei Meshy schon vor der Sicherung abgelaufen (Fehler 403).
- Bibliothek: 117 Menschen- und 124 Tierbewegungen, projektneutral aufbereitet zu 714 Clips; 656 davon sind im Spiel (`cefd24ff`).
- Kampf: Bogenschütze, Speerträger und Offizier sind als Kampfbesetzung zugelassen (`a6285324`), aber nicht im Bild abgenommen. Laut Commit bleibt der Kampf für die APK gesperrt, bis Heinz ihn im Bild abnimmt.
  - Dazu kommen 30 Kampfaktionen auf Kampf-Rigs (90 Credits); der Prüfrenderer liegt in `zz_meshy_duel.gd`.
  - Legionär, Held und Plünderer sind als Rigs gesichert. In der GitHub-CI fehlen sie (rote Prüfungen `sole-contact`, `signed-independent-arm64-city`).
- Stadt: 7 Stadtfiguren als Dorfbewohner eingebaut (`449f061e`), 12 als Rigs gesichert.
- Gebäude: 28 Meshy-Gebäude und -Bauten vom 03.12. Sie sind in Regionalsiedlungen und Hafenvierteln (`3da4a01b`) sowie mit 10 Bauten in der offenen Welt (`e188da73`) eingebaut. Doku: `GEBAEUDE_MESHY_20261204.md`.
- Spielerjunge: 05.12. neu geriggt mit Fingern (Meshy-Aufträge 01a24579, 01a245b8, 01a245c8). Er ist im Spiel seit `41fee4d1`/`e188da73`, und **dort ist der Gang kaputt** (siehe 0).

## 2. Chronik der Commits auf `qa/imperathen-valdora-playable-kuwojo`

### 02.12.

- `05fe043c`, `7a1ebf20`, `e9747ba3`: Sohlen am Hang, beim Bremsen und beim Landen von Marcus.
- `8b42231b`: Vexillum aus gefärbtem Leinen.
- `436a95af`: Qualitätsschranken übernommen.

### 03.12.

- **Griff, Arme und Hände:**
  - `c646e3f9`, `48d4c579`: echter Fingergriff am Brunnen.
  - `085420a5`, `c3146a6e`, `3a82e84d`: Armhaut, rechte Hand, Handschluss.
  - `d67a9805`: Hände, Handgelenke und Unterarmdrehung aller Meshy-Figuren.
  - `904d635a`, `7044fce4`: Handpflege, Korb in der Hakenhand.
- **Besetzung und Kampagne:**
  - `beb70307`: Story-Besetzung Julia, Silvanus, Aurelia, Decimus, Cassia.
  - `9bb75cfa`: Kampagne läuft von I-00 bis I-09; Wächter Severus als eigene Figur.
  - `ad918555`, `2ef19cdd`: Bewegungsbibliothek für alle Figuren; Marcus als eigene Figur.
  - `6624d006`: Sohlen aus echten Dreiecken, Übungsplätze, Ausbilder Titus.
  - `30c7ae5d`: Gesichtsformen (Lider, Kiefer, Mundwinkel, Brauen).
- **Dorfleben:**
  - `1b90d2ae`: abwesende statt unsichtbare Bewohner, Proviant bei Cassia, Begrüßung.
  - `123786b5`: Bewohner führen Absichten aus (Besuch beim Nachbarn).
- **Android-Testkandidaten:**
  - `d8361241`, `afa98b3f`, `4b8929e0`: Versionen 0.8.2-valdora-20261203.1 bis .3.
- **Übergaben und Doku:**
  - `11dab91d`, `6919b133`, `559c923e`: Übergabe an Astra mit Werkzeug-Handbuch; `tools/dev/run_godot_test.sh`.
  - `e20a340f`: Vision für die offene Welt.
  - `c2186d9e`: GitLab-Übertragung.

### 04.12.

- `a6285324`: Meshy-Soldaten als Kampfbesetzung.
- `b6dd0322`, `ba0f7d38`, `d6cb3cc8`, `b9c2665f`, `2d44aa43`: Übergabe an Astra 6.2, Speicherkarte, Figuren-Archiv auf GitHub.
- `2f60afc7`: Besetzungsprüfung schreibt alle eigenen Meshy-Figuren fest.
- `cefd24ff`: Ruheverhalten nur aus gekauften Meshy-Clips, 656 Clips.
- `449f061e`: 7 Stadtfiguren.
- `3da4a01b`: Meshy-Gebäude.
- `59c4b3f8`, `51b80f09`: Wiese ohne Schachbrettmuster, Gras im Wind auf Android.

### 05.12.

- `0ffc2e82`: Karrenwege, Pflanzen, Temperatur.
- `c4df9c17`, `bf3d34d1`, `4d251bdd`: Regen, Schnee, Laub nach Jahreszeit.
- `53c498a3`: Kältekreislauf (Wärme, Nässe, Unterschlupf, Lagerfeuer).
- `682964aa`: Astras offene Welt eingeführt.
- `a1b5d872`, `41fee4d1`, `e188da73`: **Meshy-Junge als Spielfigur** (Auslöser der Gang-Regression).
- `592872c3`, `8ae4a842`: GitLab-QA-Pipeline, daraus die APK 8ae4a842.
- `82dedc11`: Ruckel-Teilfix in `meshy_motion_library.gd` (prepare/is_ready/pending) und Hängerzähler in `runtime_display.gd`.
- `9836d0eb`, `6301a9c0`, `45471c36`, `7b44e611`: Übergabe, Patch und Architekturindex.

### Docs dieser Sitzung (`docs/44_integration/`)

- Übergaben:
  - `UEBERGABE_WEITERARBEIT_20261203.md`;
  - `UEBERGABE_ASTRA_20261203.md` (Werkzeug-Handbuch);
  - `UEBERGABE_ASTRA_20261204.md` (Speicherkarte);
  - `UEBERGABE_ASTRA_OFFENE_WELT_20261204.md`.
- Abnahme:
  - `APK_ABNAHME_MATRIX_20261203.md`;
  - `VALDORA_CHARACTER_ACCEPTANCE_20261202.md` und `VALDORA_CHARACTER_ACCEPTANCE_20261203.md`;
  - `VALDORA_GESAMTSPIEL_20261203.md`.
- Themen:
  - `GEBAEUDE_MESHY_20261204.md`, `STADTFIGUREN_20261204.md`;
  - `WIESE_BODEN_20261204.md`, `WETTER_TEMPERATUR_20261205.md`;
  - `VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md`, `VALDORA_BEWEGUNG_AUSBILDUNG_20261203.md`;
  - `OFFENE_WELT_UND_UEBERLEBEN_20261203.md`, `GITLAB_TRANSFER_20261203.md`.
- Ordner `handover_20261205/`:
  - Ursachenanalyse, Legion-Entwurf (`prologue_design.json`) und Ruckel-Patch Teil 2;
  - ungeprüfter Agenten-Patch (23 Dateien);
  - `WEITERARBEIT_PROMPT_20261205.md`.

## 3. Auftrag: die nächste APK zusammenbauen, die wirklich besser ist

1. Pflichtlektüre auf `origin/main`: `AGENTS.md`, `PROJECT_APK_PROFILE.md`, `docs/APK_PRODUCTION_AND_DELIVERY.md`. Danach `docs/44_integration/handover_20261205/WEITERARBEIT_PROMPT_20261205.md` und `regression_rootcause_8ae4a842.json`.
2. Basis klären: `qa/imperathen-valdora-playable-kuwojo` (`7b44e611`) plus die 5 Reparaturen auf GitLab `qa/imperathen-prolog-repair-20261206` (`cc4cc62d`). Vorher mit der KI abstimmen, die dort und im privaten Zweig `handoff/imperathen-reparatur-20261206` arbeitet. Nichts überschreiben.
3. Gerätebefunde in dieser Reihenfolge beheben und **jeden Punkt im bewegten Bild bei 20:9 (960×432) selbst prüfen**:
   1. Gehen: Fußsperre auf die Kontaktzeiten des Meshy-Jungen umstellen, Schleifennaht und Startphase korrigieren. Wenn das nicht sicher gelingt, Heinz die Rückkehr zum Wolltunika-Jungen für den Gang vorschlagen. Erst dann zählt der Bewegungstest; er muss den Sohlenkontakt prüfen, nicht nur das Tempo.
   2. Ruckeln:
      - `docs/44_integration/handover_20261205/stutter_patch_village_person.py` einbinden (prepare() für die Dorffiguren, Vorladen der Detailstufen).
      - Clips nur für sichtbare Figuren vorbereiten.
      - Texturkompression ASTC 4x4: das entscheidet Heinz. Sie braucht ein neues Overlay mit neuem `OVERLAY_COMMIT`.
      - Draw-Budget einhalten.
   3. Gesten: Clips mit 1,0-facher Geschwindigkeit abspielen statt in feste Fenster pressen (`village_person.gd:1331`, `conversation_performance.gd:34-35`, `opening_director.gd:677`).
   4. Mund: Kiefer-Abbildung für den 6°-Meshy-Kiefer skalieren. Gesichtsformen für den Meshy-Jungen und Sprachaufnahmen der Dorfgespräche entscheidet Heinz.
   5. Prolog I-00: lebendige Meshy-Legion nach `prologue_design.json` (77/53/102 Darsteller, sprechender Offizier, Regen); Dorfvegetation ausblenden.
   6. Bild: Becher auf Echtgröße, gelben Ring entfernen, Hinweisfeld nicht über der Questkarte.
4. Sichern: nur benannte Dateien committen, nie `git add -A` und nie `.import`.
   - `git push origin HEAD:qa/imperathen-valdora-playable-kuwojo`
   - `git push -o ci.skip gitlab HEAD:qa/imperathen-valdora-playable-kuwojo`
5. Genau ein Build: `git push gitlab <commit>:refs/heads/claude/imperathen-valdora-playable-kuwojo`.
6. Auslieferung: die APK vollständig herunterladen und SHA-256 prüfen, dann in Teilen auf Drive sichern (jedes Teil zurückgelesen). Erst dann Link oder Datei an Heinz. „Gerätegeprüft“ erst nach seinem Gerätebeleg.
7. Offen bleibt die GitLab-Spiegelung der GitHub-Archivzweige (`figuren-archiv-*`, `meshy-sicherung-20261204/*`, etwa 10 GiB). Das geht nur aus einem vollständigen Clone, nicht aus einem Partial Clone.

## 4. Feste Regeln von Heinz

- Kein Store-Release. Kein Push oder Merge auf main. Keine parallele Arbeit überschreiben. Keine Käufe und keine Meshy-Credits ohne Freigabe.
- Keine privaten Rohmodelle, Schlüssel, Zugangsdaten oder privaten Downloads in öffentliche Repos, CI-Artefakte oder Register. Figuren dürfen öffentlich sein. Den QA-Schlüssel und sein Passwort nie ausgeben.
- Sicherungen unverändert lassen; Archive nie über den Projektordner entpacken. Die Archivzweige nicht anfassen.
- Nichts erfinden. Eine LFS-Zeigerdatei ist kein Modell.
- Prüfungen und Besetzungssperre nicht abschalten, Schranken nicht senken.
- Für ein Update derselben Test-App muss die Signatur passen.
- Meshy ist ausschlaggebend für alles: Bewegungen nur aus Meshy, nie selbst animieren.
- Erst sichern (GitLab und Drive), dann einbauen.
- Bilder selbst prüfen, fertige Figuren mit Foto zeigen, nichts ungeprüft bestätigen.
- Kein Force-Push. Nach 2–3 erfolglosen Versuchen parken und melden.
- Commits auf Deutsch, ohne Modellkennung.
