# IMPERATHEN – Figma Pro → Godot UI-Produktionsplan (01.12.2026)

## Verifiziertes Figma-Artefakt
**Datei:** [IMPERATHEN – Tabula & Velum | HUD · Dialog · Inventar · Fold7](https://www.figma.com/design/O9MFO7CjTVmAaJsrv7skqp)
**Besitzerteam:** Figma Pro / Full seat. Bearbeitbare Figma-Frames (kein Videos/Bildmaterial-Ersatz):
1. `2:10` Gameplay HUD / 1280 × 720
2. `2:41` NPC-Dialog und Entscheidungen / 1280 × 720
3. `2:64` Inventar & Ausrüstung / 1280 × 720
4. `2:106` Grafik & Touch / 1280 × 720
5. `2:144` Fold7 Cover / 390 × 844
6. `3:2` Missionskarte & Kodex / 1280 × 720
7. `3:30` Handel & Dorfausbau / 1280 × 720
8. `3:66` Fold7 Innendisplay / 1440 × 900

Diese Screens sind **Designreferenzen**. Sie sind derzeit nicht automatisch in Godot integriert und keine Aussage über aktuelle GUI-Bugs oder das Spielbild. Screens zeigen illustrative Beispielwerte wie Vitalitas 86 %, nicht tatsächliche Runtime-Werte.

## Herkunft der Designparameter
- `prototype/scripts/ui/roman_style.gd`: Cinzel, goldene Schrift, Pergament, Bronze, tabula-ansata-Button-Design.
- `prototype/scripts/ui/roman_hud/hud_style.gd`: AURUM #e3c27a, CHARTA #efe4cc, CHARTA_MUTED #c8bda5, MINIUM #c0493a, AERUGO #86bdaa; Ziel 48 dp Touchminimum und 56 dp Komfort; 10/12/15/17/20/30 dp Typografiestufen.
- `prototype/scripts/ui/roman_hud/hud_director.gd`: HUD-Sichtbarkeit situationsabhängig, Mission bei neuen Aufträgen, Ausdauer bei Veränderungen, Kampf/Schild-Zustände beim Gefahrenmodus. Nicht durch statische Figma-Mockwerte ersetzen.
- `prototype/assets/quality_profiles.json`: `low`, `balanced`, `high`, `very_high`, Compatibility-Renderer. UI-Buttons dürfen Grafikprofile nicht umbenennen oder ungesicherte Leistungsversprechen machen.
- Eigenständige Figma-Palette für dunkle Panel-Füllungen ist ein UI-Vorschlag, noch keine Änderung an den bestehenden Godot-Styles.

## Pflichtaufgaben für Work/Codex: Reihenfolge und Abnahme
### P0 – UI-Schutz und sichere Integration
1. GitHub führend, PR #235 als Entwicklungslinie; GitLab zweiter, unabhängiger Teststand. Schon bestehende Canonical-APK-Builds nicht überschreiben.
2. Bestehende UI-/HUD-Skripte, Touchkoordinaten, Safe Areas, HUD-Präsenzregeln, Eingabepfade, Eröffnungsmission und save/load zuerst gegen die Figma-Screens prüfen.
3. **Kein Figma-Bild als Vollbild-UI** in die APK kleben. Mit Godot-`Control`/`Container`, StyleBox, Texturen/Vektoren und echten Signals/Domain-Modellen umsetzen. Figma bleibt editierbare UX-Spezifikation.
4. Eine kleine `ui_design_contract`-Prüfung für Farbtokens, Schrift-/Touchgrößen, Android-Fold7-Insets/Orientierung und `focus`/`hover`/`pressed`/`disabled` implementieren und an den Testläufer binden.
### P1 – Spiel-HUD und Touch
5. `2:10` und `3:66`: vorhandene Vitals, Missionshinweis, Kompass, Kontextinteraktion und Kampfbuttons mit besserer Informationshierarchie präsentieren; HUD bei ruhiger Erkundung nicht dauerhaft vor die Spielwelt hängen.
6. `2:144`: schmales Cover-Display mit Touch-Targets ≥48 dp, Abstand zu Displayscharnier und Kameraaussparungen, HUD-Scaling ohne abgeschnittene Icons.
7. Eingabemodi: Touch, Gamepad und Tastatur; rechte Hand soll Angriffe ausführen können, ohne linke Bewegung zu blockieren.
### P2 – Missionsdialog und Inventar
8. `2:41`: vorhandenes dialogisches NPC-System inkl. tatsächlichem Sprecher, aktiven Auswahlmöglichkeiten, korrekter Sprecher-Lip-Sync, Abbruch/Zurück. Kein UI-Klick darf Questzustände fälschlich ändern.
9. `2:64`: vorhandenes Inventar und Ausrüstung mit den echten Artikel-IDs; Eimerfüllung bleibt missionseigene Autorität. UI zeigt nur Werte, die das Spielmodell bereitstellt.
10. `3:2`: geerdete Karte und tatsächliche Marker/Questziele, keine generierte Fantasie-Geografie.
11. `3:30`: Markt/Produktion/Bauplanung ausschließlich an vorhandene Wirtschaftsdaten und Ressourcenregeln koppeln. Für nicht implementierte Menüs sichtbare inaktive Zustände statt Dummy-Käufe.
### P3 – Grafikeinstellungen/Performance
12. `2:106`: echte Godot-Profile einbinden. Auf Fold7 pro Profil reale Bildzeiten, Speicherverbrauch, Touch-Funktionen und Textlesbarkeit messen.
13. Bei `Ausgewogen` LOD2 für die neuen Runway-Objekte, `Hoch` LOD1, `Sehr hoch` nur nahes LOD0 gemäß `runway3d_quality_loader.gd`; die genannten Presets sind erst nach tatsächlichem GLB-Import zu aktivieren.
### P4 – Release-Gates
14. Screenshots der `Control`-Layouts auf echtem Godot-Renderer in Desktop- und Android-Auflösungen, inklusive Dropdown geöffnet, Untertitel über Overlay, Kampf gleichzeitig mit Dialog, Inventar mit 20+ Objekten, sehr langer deutscher Lokalisierung, großer Schrift und Fold-Resize.
15. Unveränderte Missionen, Stimmen, Kopf-/Armanimationen, NPC-Unterscheidbarkeit, Statuslogik. Original-GLBs brauchen Import/Collider/LOD-Prüfungen; Figma löst diese nicht.
16. Erst erfolgreicher GitLab-Import/QA/Signierung inklusive SHA-256 und Releaseprovenienz berechtigt zur Bereitstellung einer neuen **QA-APK**; ein Figma-Entwurf alleine nie.

## Bestehende Werkzeuge und sinnvolle Neuanschaffungen
**Bereits bestätigt:** Figma Pro Full, Runway Pro (39 Credits nach dem 3D-Auftrag), GitHub/GitLab, Blender/Godot als Projektwerkzeuge. Meshy verbunden, zuletzt 1 Credit. ElevenLabs ist verfügbar, Audiobestand des Spiels unvollständig; Pro-Abo dort nicht nachgewiesen.
**Kostenlos zunächst:** Rokoko Studio Starter als Bewegungsprototyping; Mixamo zur befristeten/zu lizenzprüfenden Animationsergänzung; Blender zum Rigging/Retargeting. 
**Derzeit wichtigster optionale Abo-Kandidat:** Rokoko Studio Basic: laut offizieller Preisliste USD 12/Monat monatlich oder USD 10/Monat bei jährlicher Abrechnung; bietet Import/Retargeting eigener Charaktere und 600 s/Monat Vision-AI-Verarbeitung. Die Problemstellen Marcus-Kopf, Ellbogen, Gewichtsverlagerung und NPC-Gangarten brauchen vor allem echte Rig- und Animationsqualitätsprüfungen, nicht noch ein Video-Abo. Quelle: https://www.rokoko.com/pricing (01.12.2026).
**Für Band-1–4-Missionsverzweigung:** articy:draft X kostenlos bis 700 Objekte, sonst laut offizieller Seite EUR 6,99/Monat. Einführung erst nach überprüfbarer Mapping-/Exportintegration in die existierende Godot-Missions-Domäne. Quelle: https://www.articy.com/en/pricing/.
**Alternative zu Rokoko:** DeepMotion Animate 3D, Starter ab USD 9/Monat bei Jahreszahlung, unterstützt FBX/BVH/GLB. Eignet sich für referenzbasierte Personenbewegung; nicht zusätzlich abonnieren, bevor Rokoko/Original-Rig-Tests einen technischen Bedarf nachweisen. Quelle: https://www.deepmotion.com/pricing-animate3d.

## Aktueller Go/No-Go
- Figma UI-Frames existieren, aber noch nicht als Godot-UI übernommen.
- Runway Original-GLBs noch nicht materialisiert/integriert.
- Original-Marcus-Kopf- und Ellbogen-Sichtabnahme und vollständiger Android-Test am exakten Produktcommit noch ausstehend.
- Sieben benannte Sprecher ohne versionierte Audiozeilen, 48 NPC-Poolaufnahmen fehlen in geprüftem Manifest.
- **Keine neue APK freigegeben.** UI-Arbeit kann parallel zu den noch blockierten 3D-Binärdateien stattfinden.
