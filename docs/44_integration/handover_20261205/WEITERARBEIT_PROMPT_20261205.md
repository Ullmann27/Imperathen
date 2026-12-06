# Weiterarbeit IMPERATHEN – Übergabe vom 05.12.2026

Du übernimmst die Arbeit am Godot-4.7.2-Spiel IMPERATHEN von Heinz. Antworte auf Deutsch, beginne mit dem Ergebnis, ohne Floskeln. Arbeite selbstständig, frag nur bei echten Eigentümerentscheidungen. Bestätige nichts ohne Nachweis: Implementiert, getestet, integriert und auf dem Gerät bestätigt sind vier verschiedene Stände.

## 1. Ziel von Heinz

- Am Ende steht eine vollständige APK, in der alle gekauften Arbeiten funktionieren. Der spielbare Anfang muss flüssig laufen, auf hohem Android-Niveau, filmisch (Maßstab „wie RDR“) und lebendig. Zitat: „wenn das nicht lebendig ist, brauchst du es mir gar nicht auswerfen.“
- Prolog I-00: die echte Meshy-Legion, vervielfacht, unterschiedlich bewegt, mit sprechendem Offizier und Regen. Sie soll wirken wie ein Film, nicht wie Statuen.
- Diese Gerätebefunde von Heinz zur APK aus 8ae4a842 beheben: Ruckeln, Gehen, Hände zu schnell (Gesten), kein Mund, kein Filmgefühl, Bildfehler. Der weiße Streifen in I-00 kommt von den Desktop-GrassBlades der Dorfvegetation.
- Ergebnisse und Bilder immer im Chat zeigen („bitte immer hier auswerfen“). Bilder selbst prüfen. Fertige Figuren mit Foto zeigen.
- Danach genau **ein** GitLab-Build, erst wenn alle Fixes drin und im bewegten Bild geprüft sind.

## 2. Repository und Stand

- GitHub `Ullmann27/Imperathen` und GitLab `Ullmann27/Imperathen` (Projekt 89577832). **Beide sind öffentlich.**
- Arbeitszweig: `qa/imperathen-valdora-playable-kuwojo`. Er steht auf beiden Remotes mindestens auf `6301a9c0` (aktuellen Kopf mit `git ls-remote` prüfen). Der Draft-PR #260 ist offen; nicht kommentieren.
- Pflichtlektüre vor jedem Build oder jeder Auslieferung (liegt auf `origin/main`): `AGENTS.md`, `PROJECT_APK_PROFILE.md`, `docs/APK_PRODUCTION_AND_DELIVERY.md`. Das Profil ist vom 30.11. Aktueller als das Profil sind dieser Zweig und die QA-Pipeline in `.gitlab/ci/valdora-qa-candidate.yml`.
- Frühere Übergaben: `docs/44_integration/UEBERGABE_ASTRA_20261204.md` und `docs/44_integration/UEBERGABE_ASTRA_OFFENE_WELT_20261204.md`.
- **Diese Übergabe:** `docs/44_integration/handover_20261205/`
  - `regression_rootcause_8ae4a842.json`: Ursachen der Gerätebefunde. Index 0 Gesten, 1 Mund, 2 Gehen, 3 Ruckeln, 4 Bildfehler, dazu der Abschnitt „critic“.
  - `prologue_design.json`: fertiger Entwurf der lebendigen Legion I-00 (Schlüssel „maps“ und „design“), dazu `prolog/` mit Entwurfstext, Karten und Digestvergleich.
  - `stutter_patch_village_person.py`: vorbereiteter, **nicht angewendeter** Ruckel-Patch Teil 2.
  - `proof_carry_*.gd`: Prüfskripte zur Clipübernahme im Hintergrund.
  - `wip_agenten_stand_ungeprueft.patch` und `wip_agenten_stand_dateien.txt`: **ungeprüfter** Zwischenstand von drei abgebrochenen Agentenabläufen, nicht angewendet. Er umfasst 23 Dateien unter `prototype/scripts` und `prototype/tests`.
  - `agenten_ergebnisse_*.json` und `kaufinventar/`: Teilergebnisse dieser Abläufe (Gesten, Gehen, Mund, Bild; Kaufinventar ohne Schlusssynthese; Prolog-Vorprüfung).
- Godot 4.7.2-stable (Linux) besorgen, wie es `tools/ci/gitlab_bootstrap.sh` tut. Tests laufen mit `GODOT=<pfad> tools/dev/run_godot_test.sh <testname>`.
- Bildaufnahme unter xvfb wie in `.github/workflows/aeterna-i00-terrain-clearance.yml` (um Zeile 99), mit `IMPERATHEN_ISOLATED_TEST=1`. Für den Android-Vegetationspfad zusätzlich `IMPERATHEN_VEGETATION_SAFE=1` setzen.
- Das Repository ist sehr groß; ein Partial Clone mit `--filter=blob:none` ist sinnvoll. `git cat-file` auf fehlende Blobs kann hängen bleiben.

## 3. Erledigt und geprüft (Headless, kein Gerätebeleg)

- **`meshy_motion_library.gd` (Commit 82dedc11):** Die Clipübernahme ist geteilt.
  - `_carry_inputs` läuft auf dem Hauptthread. `_carry_from` rechnet nur aus diesen Eingaben und ist threadsicher.
  - Neu sind `prepare(animator, skeleton, asset_id, keys, urgent)` (WorkerThreadPool, Mutex), `is_ready()` und `pending()`. `ensure()` holt fertige Ergebnisse ab oder übernimmt eine wartende Aufgabe selbst.
  - Nachweis: Hintergrund und synchron sind identisch (0 Abweichungen). Alter und neuer Code liefern für 25 Clips dasselbe. `prepare` kostet 1,4–2,0 ms auf dem Hauptthread.
  - `meshy_motion_library_test` meldet 199 Prüfungen und 7 Fehler. Diese 7 Fehler gab es schon vorher (unter anderem fehlende Hafenfiguren).
- **`runtime_display.gd`:** Die Leistungsdiagnose (Einstellungen > „Leistungsdiagnose anzeigen“) zeigt jetzt:
  - Hänger über 50 ms: Anzahl, Zeitraum und längster Hänger;
  - sichtbare Figuren (Gruppe `village_people`);
  - Meshy-Clips in Arbeit.
  - Das JSON enthält `hitches_over_50ms` und `worst_frame_ms`.

## 4. Nächste Schritte in dieser Reihenfolge

1. **Zwischenstand der Agenten bewerten:**
   - Mit `git apply --check` prüfen und den Diff Datei für Datei lesen.
   - Nur Gutes übernehmen; die betroffenen Tests laufen lassen.
   - Nebenwirkungen nie committen: `vegetation/manifest.json`, `city_catalog.json`, `valdora_walk_grid.json`, ausgepackte Textur-PNG/JPG und `.import`-Dateien.
2. **Ruckel-Patch Teil 2 anwenden:** `stutter_patch_village_person.py`; den Pfad in Zeile 3 anpassen.
   - Er lädt die nächste Detailstufe mit `load_threaded_request` vor. Die Umschaltung bleibt synchron, weil die Tests das erwarten.
   - Er wärmt die Gesprächsclips dringend vor (`listening_gesture`, `agree_gesture`, `talk_with_*` sowie die Varianten von talk und wave). Die Varianten von idle, work, march und run werden später gewärmt; CIVIL_YOUTH_LIBRARY wird ausgelassen.
   - Der Patch ersetzt exakte Textstellen. Schlägt eine Ersetzung fehl, `village_person.gd` an dieser Stelle von Hand anpassen.
3. **Gesten:** Laut Ursachenanalyse soll die Becherlinie der Bewohner in `village_person.gd` (um Zeile 1595) von 0,82 auf 0,45. Erst in `regression_rootcause_8ae4a842.json` (Index 0) nachlesen, dann im Bild prüfen.
4. **Gehen, Mund, Bildfehler:** nach Index 1, 2 und 4 der Ursachenanalyse umsetzen. I-00: die Dorfvegetation auf allen Plattformen ausblenden.
5. **Lebendige Legion I-00** nach `prologue_design.json`:
   - Besetzung: 77/53/102 Darsteller (ausgewogen/niedrig/hoch); Offiziere O_R, O_C, O_L, K_lead; Wache S_L.
   - Cue-Tabelle mit talk_passionately, sword_shout, signal, cheer_with_one_hand_up und march.
   - Uhr-Fix: `main.gd` (um Zeile 2081) klemmt die Beat-Zeit. Dadurch erstarrt das Lager beim Lesen; das ist zu beheben.
   - Zulassung `SCENE_CAST` in `adult_cast.gd` mit den 16 festgeschriebenen SHA-256-Werten.
   - Neue Dateien: `i00_legion_schedule.gd`, `i00_film_extra.gd`, `i00_legion_cast.gd` und `tests/i00_legion_cast_test.gd`.
   - Die Tests zum leeren Lager werden zu strikten Positivlisten umgeschrieben.
6. **Messen:**
   - Die Ruckelmessung vorher/nachher mit der Leistungsdiagnose und der xvfb-Aufnahme neu erstellen; die alte Baseline lag im verlorenen Scratchpad.
   - Bewegte Bilder (Bildfolgen) von I-00 und vom Dorf selbst prüfen und Heinz vorher/nachher im Chat zeigen, dazu Prüfbögen der Figuren.
7. **Sichern:** nur benannte Dateien committen (nie `git add -A`, nie `.import`).
   - `git push origin HEAD:qa/imperathen-valdora-playable-kuwojo` (ohne Push-Optionen).
   - `git push -o ci.skip gitlab HEAD:qa/imperathen-valdora-playable-kuwojo`.
   - Danach zusätzlich auf Drive sichern (siehe Abschnitt 6).
8. **Genau ein Build**, erst nach Schritt 1–7:
   - Auslösen mit `git push gitlab <commit>:refs/heads/claude/imperathen-valdora-playable-kuwojo`, **ohne** `ci.skip`. Das startet `.gitlab/ci/valdora-qa-candidate.yml` (etwa 36 Minuten, bezahlte GitLab-Minuten).
   - **Nie sonst auf diesen GitLab-Zweig pushen, und diesen Zweig nie auf GitHub pushen.**
   - Overlay: Die öffentlichen Laufzeitdateien kommen aus GitHub-Commit `b79405f4` (`MANIFEST.sha256`, 3255 Dateien). Enthalten sind Kampf-GLBs, Bewegungspakete und `.import`-Dateien, außerdem 7 JSON, 2 tscn und 2 tres. Skripte, `ground.json` und `catalog.json` sind nicht enthalten.
   - Das Overlay überschreibt `.import`-Dateien. Neue Assets oder eine geänderte Texturkompression brauchen deshalb einen neuen Overlay-Commit, und die Variable `OVERLAY_COMMIT` in der CI-Datei muss angepasst werden.
   - Der Validator `tools/validate_android_apk.py` prüft keine Besetzungsfreigaben; diese gesondert prüfen.
9. **Auslieferung:**
   - Die vollständigen APK-Bytes zurücklesen und SHA-256 prüfen, dann privat auf Drive sichern (in Teilen, jedes Teil zurückgelesen und SHA-geprüft).
   - Erst danach Link oder Datei hier liefern. Den Stand nicht „gerätegeprüft“ nennen, bevor Heinz ihn auf dem Gerät bestätigt hat.
   - Die letzte gelieferte APK ist 8ae4a842 (SHA-256 beginnt mit 099463e2, 1.586.732.460 Bytes, Drive 227/227 Teile geprüft).

## 5. Weitere offene Punkte

- Physik-Interpolation einschalten, mit Ausnahmen (Modus OFF für die Regiekamera und die Handrequisiten in `i01_props`).
- Filmübergabe 1400 ms.
- Untertitelfeld verdeckt Gesten.
- Leerlaufrate der Träger in `i01_props`.
- Blickführung mit festem Delta.
- Bodenhaftung des Jungen am Hang.
- Draw-Call-Budget und Verdeckung.
- Kamera in I-01: Die Rückführung fährt etwa 0,9 s durch den Kopf des Vaters; der Marcus-Dialog liegt hinter einer Hauswand.
- Tests, die vorher schon rot waren: `action_adapter` (3), `meshy_motion_library` (7), `adult_cast_inventory`, `roman_city_routes` (28).
- CI auf PR #260: `headless-regressions` ist seit 8ae4a842 unverändert rot mit `NATURAL_MOTION_FIXTURE_FAIL: the historical generic youth has no admitted animator`. Abhilfe: natural_motion_test auf den Meshy-Jungen umstellen (ohne hero_quality-Bezug), Schranken nicht senken. `verify` und `source-identity` sind ab 45471c36 wieder grün.

## 6. Eigentümerentscheidungen (Heinz fragen, nicht selbst entscheiden)

- Texturkompression ASTC 4x4 hohe Qualität. Empfehlung: ja. Kosten: etwa +10–30 min Bauzeit und ein neuer Overlay-Commit.
- Gesichtsformen für `story_player_youth`.
- Sprachaufnahmen der Dorfbewohner.
- Jubel ist derzeit stumm (kein Menschenmengen-Ton).
- Rokoko-Bewegungen erlaubt? Wo liegen die Rokoko-Szenen? Die Studio-Plus-Testphase verlängert sich am 08.12. automatisch.
- Antwort auf das Runway-Ticket 275664.
- Drive-Sicherungsordner: ID bei Heinz bzw. im Chat-Prompt (nicht im öffentlichen Repository).

## 7. Feste Regeln von Heinz (wörtlich bzw. verbindlich)

- „Kein Play-Store- oder Samsung-Store-Release. Kein Merge oder Push auf main. Keine parallele Arbeit überschreiben. Keine neuen Käufe oder kostenpflichtigen Läufe ohne meine Freigabe.“ Keine Meshy-Credits ohne Freigabe.
- „Lade keine privaten Rohmodelle, Signierschlüssel, Zugangsdaten oder privaten Downloads in das öffentliche Repository, öffentliche CI-Artefakte oder öffentliche Paketregister.“ Figuren dürfen inzwischen öffentlich sein.
- „Lass die Sicherungen unverändert … Entpacke Archive dort und niemals direkt über den laufenden Projektordner.“ Die Archivzweige `figuren-archiv-20261204` und `figuren-archiv-20261205` nicht anfassen.
- „Erfinde keine Ordnernamen, Dateinamen oder Inhalte.“ „Eine LFS-Zeigerdatei zählt nicht als vorhandenes Modell.“
- „Fehlende Originale nicht mit abgeschalteten Prüfungen verdecken.“ „Schalte die Besetzungssperre nicht ab.“ „Vorhandene Prüfschranken für die gemessenen Tracks nicht senken.“
- „Für ein Update derselben Test-App muss die Signatur passen.“ Das Passwort des QA-Schlüssels nie ausgeben oder speichern.
- „Nenne den Stand erst nach tatsächlichem Gerätebeleg gerätegeprüft.“ „Behaupte keine fertige APK, wenn du nur einen Lauf gestartet hast.“
- „Meshy ist ausschlaggebend für alles.“ Bewegungen nur aus Meshy, nie selbst animieren.
- „Immer, nachdem du was gemacht hast, wird zuerst gesichert, dann implementiert“: GitLab plus Drive.
- „Bitte bestätig du gar nichts.“ Bilder selbst prüfen. „Immer wenn du Figuren fertig hast, zeigst du mir mal die Figuren.“
- „Frag nicht pauschal nach Zugangsdaten.“
- Kein Force-Push. Nach 2–3 erfolglosen Versuchen eine Sache parken und melden.
- Commit-Nachrichten auf Deutsch, sachlich, mit Prüfergebnissen. Keine Modellkennung in Commits oder Code.
