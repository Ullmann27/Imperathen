# Grok · OPERATION AETERNA CONTINUITY – Paketzuordnung und Arbeitsstand 01.12.2026

Branch `grok/aeterna-continuity-20261201`, Basis PR #235 `ede93ee7`, danach
PR-#236-Kopf `2f504baf` konfliktfrei hineingemergt. Kein Main-Merge, kein Force-Push,
keine APK, keine CI-Behauptung. IMPERATHEN getrennt von LUMO.

## Zuordnung der 30 Pakete

| Bot | Rolle | Pakete |
|---|---|---|
| A – Narrative & Cinematics | articy, Story-Graph, Dialoge, Missionsregie, Stimme, Previs, Godot-Cinematics | 2, 3, 4, 5, 6, 7, 8, 9 |
| B – Motion & Combat | Rokoko, Blender, Rigging, Retargeting, Locomotion, Kampf, Interaktion | 10, 11, 12, 13, 14, 15, 16, 17, 18 |
| C – World, UI & QA | Figma, Assets, Dorf/NPC, Gebäude, Weltgrafik, UI, Integration, Gates, Android, APK | 1, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30 |

Gemeinsam genutzte Controller-, Save- und Exportdateien (u. a. `prototype/scripts/main.gd`)
ändert nur der Integrator (Bot C). Dieser Branch ändert `main.gd` um genau fünf Zeilen
in `_play_live_dialogue()` (siehe unten).

## Umgesetzt und tatsächlich geprüft (Godot 4.7.2.stable.official.ed1daf0bf)

1. **Paket 9/24 – Sprechzeilen-Inszenierung** (`scripts/ui/roman_hud/dialogue_stage.gd`):
   Der Dialogtext erscheint nicht mehr schlagartig, sondern im Sprechtempo mit kurzer
   Pause nach Komma/Gedankenstrich und längerer nach Satzende (max. 4,2 s). Tippen/Klicken
   oder Bestätigen zeigt sofort alles (Skip); die erste Bestätigen-/Abbrechen-Taste wählt
   keine ungelesene Antwort. „Weniger Bewegung“ zeigt den Text sofort. Läuft bei
   pausierter Welt. Text, Knotennamen und Antworten bleiben unverändert.
2. **Untertitel folgt der Stimme** (`game_ui.gd` `pace_dialogue_line()`, `main.gd` +5 Zeilen):
   Gibt es eine exakte Aufnahme der ganzen Zeile, endet die Einblendung mit der Aufnahme.
3. **Tests**: `tests/roman_hud_test.gd` 384/0 (374 bestehende + 10 neue Prüfungen inkl.
   Pausenplan, Teilanzeige nach 20 Frames, Skip per `ui_accept`, Reduced Motion, Stimmlänge).
4. **Visueller Beleg** (Xvfb + llvmpipe, OpenGL 3 Compatibility – also lokal grafisch
   lauffähig): `prototype/tests/dialogue_reveal_capture.gd`, Frames nach 0,4 s (14/102
   Zeichen), 1,0 s (31/102, Satzpause sichtbar) und vollständig. Nur UI vor neutralem
   Hintergrund, keine Weltaufnahme.
5. **Paket 2 – Storyquellen**: `tools/story/verify_combined_fdx.py` (+5 Regressionstests)
   vergleicht die Gesamt-FDX textfrei mit den vier Original-DOCX: 113 Szenen,
   1.130 Character, 1.130 Dialogue, 1.251 Action = 3.624; alle 113 Szenen und
   **1.130/1.130 Dialogzeilen exakt identisch**, 0 Befunde. FDX-SHA-256
   `b985ee46…2614a`. Beleg: `evidence/fdx_docx_verify_20261201.json`.
6. **Paket 4 – Befunde markiert, nichts umgeschrieben** (`tools/story/audit_screenplays.py`):
   nur 78 verschiedene Sprecherzeilen bei 1.130 Hauptdialogen, 291 Wiederholungen innerhalb
   von Szenen, 142 gesprochene Zeilen mit Produktionssprache (z. B. Save/NPC), 1 Alters-/
   Kalenderprüfung. Die Laufzeitdaten `assets/story/missions/band1/*.json` enthalten keine
   solchen Begriffe. Entscheidung über Überarbeitung liegt beim Autor.
   Beleg: `evidence/screenplay_audit_summary_20261201.json`.
7. **Import**: vollständiger `--import` des Prototyps mit 4.7.2 headless: Exit 0 in 2 min 20 s
   (frühere Läufe endeten mit SIGKILL).

## Ausgangsbefund der Gesamtsuite (nicht durch diesen Branch verursacht)

Teilweiser Lauf `tools/check_prototype.py` auf frischem Klon: 22 von 26 Gruppen bestanden;
`melee_tracks`, `melee_weapons`, `campaign_market_visit`, `political_reference_playthrough`
rot, weil gitignorierte Originalableitungen (`hero_meshy_italia_*`, `marcus_quality_*`,
Stadt-GLBs u. a.) erst durch den Workflow `fold7-playable-snapshot.yml` gestaged werden.
`stage_original_youth.py` lief lokal hashgeprüft (35 Knochen, 11 Clips, 4 LODs); der zivile
Retarget-Schritt wurde abgebrochen. Die 42er-Quittung ist damit hier **nicht** wiederholt.

## Zugänge

| Werkzeug | Stand |
|---|---|
| GitHub | funktioniert (gh als Ullmann27). **Actions gesperrt: „account is locked due to a billing issue“** – Jobs starten nicht |
| GitLab | anonym API 404, kein Token auf der Box; laut Übergabe Konto HTTP 403 gesperrt. https://gitlab.com/users/sign_in |
| Figma | Connector verbunden als heinzullmann2212@gmail.com (Pro-Team). Datei „Tabula & Velum“ noch nicht geöffnet (URL unbelegt) |
| Google Drive | Connector funktioniert; FDX, articy-ZIPs, Blender-/Fabrica-Archive gefunden |
| Godot 4.7.2 | offiziell nach /tmp geladen, headless + Xvfb lauffähig |
| Blender 4.3.2 | offiziell nach /tmp geladen, `--background` lauffähig |
| articy:draft X, Rokoko Studio | Desktop nur Windows/macOS; Box ist Linux – blockiert. https://www.articy.com/en/downloads/ · https://www.rokoko.com/products/studio/download · https://create.rokoko.com/jobs |
| Runway / Runway Dev, Higgsfield, Meshy, ElevenLabs, TinyFish, Codex | kein Connector; Anmeldung durch Heinz: https://app.runwayml.com/ · https://dev.runwayml.com/ · https://higgsfield.ai/ · https://www.meshy.ai/ · https://elevenlabs.io/ · https://tinyfish.ai/ · https://chatgpt.com/codex |

## Offen / nächste Schritte

- APK: blockiert (GitHub Actions Billing, GitLab gesperrt); lokaler Bau bräuchte den
  QA-Schlüssel – nicht ohne Heinz.
- Asset-Staging nach `fold7-playable-snapshot.yml` lokal vollständig ausführen, dann die
  42 Pflichtgruppen und echte Xvfb-Aufnahmen für `capture-manifest.json` (Paket 27).
- Pakete 3, 6, 10, 11: native articy/Rokoko-Exporte brauchen einen Windows/macOS-Desktop.
