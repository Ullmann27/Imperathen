# IMPERATHEN – SESSION HANDOFF

Stand: 29.11.2026. Dies ist der laufende technische Staffelstab; Belege stehen in `AETERNA_PRODUCTION_20261129.md` und `evidence/aeterna_20261129/`.

## Arbeitsgrundlage

- Repository: `https://github.com/Ullmann27/Imperathen`
- Basis: `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01` (PR #219), einschließlich Integrationsbasis #218 `fec7bcbdb46213b1b0ab4b9e6e10edb353891441`.
- Arbeitsbranch: `feature/aeterna-production-foundation-20261129`.
- Aktueller Workspace: `/mnt/data/imperathen_workspace/aeterna_20261129/`. Dieser Alias zeigt auf die laufende Git-Arbeitskopie; es gibt keine zweite auseinanderlaufende Codebasis.
- Zwei separate Fixbranches für Jugend-Bodenkontakt und Marktbestände wurden erkannt, sind hier nicht integriert. Exakte Heads stehen im Produktionsbericht.
- Drei echte Agents arbeiten mit getrenntem Dateibesitz. Keine bezahlte Generierung, kein Main-Merge, keine private Originalfigur im öffentlichen Repository.

## Abgeschlossene Module und tatsächliche Ergebnisse

| Modul | Dateien / Ergebnis | Tatsächliche Prüfung |
| --- | --- | --- |
| Backup-Wiederherstellung | `tools/art/restore_meshy_backup.py`, `tools/art/tests/test_restore_meshy_backup.py` | 29 Regressionen; reales Archiv aus 25 Teilen, 34 GLBs mit Teil-/ZIP-/Modell-SHA256 und CRC wiederhergestellt |
| Cleanup | `tools/art/cleanup_imperial_asset.py`, `tools/art/cleanup_tests/`, `ASSET_CLEANUP_CONTRACT.md` | 26 echte Blender-Regressionen; Isolation, Pivots, Material-/UV-/LOD-Gates und Schutz vor Gewichtsverlust |
| PBR / Cycles | `tools/art/asset_materials/` | 27 Python-Tests, 8 echte Blender/Cycles-Regressionen, 13 Godot-Import-/PBR-Prüfungen |
| Taberna | `tools/art/valdora_taberna01/` | 605/605 echte Godot-Prüfungen; 116 Baugruppen, 75.818 Dreiecke, sechs neutrale Ansichten |
| Fabrica Produktionsrevision 1, lokaler Lauf r3 | `tools/art/valdora_fabrica01/` | 24 Blender-Checks, 8 Ausgabeprüfungen, 426 Godot-Checks; acht getrennte Werkzeuge und animierter Doppelblasebalg |
| Zehn Prioritätsfamilien | `PRIORITY_ASSET_PROMPTS.md`, `tools/art/priority_asset_prompts.json` | Vollständige eigenständige Prompts; keine angeblich generierten Figuren |
| Engine-Prüfstand | `prototype/scripts/tests/valdora_asset_pipeline_test.gd`, `valdora_asset_render_test.gd`, `run_engine_gate.py` | Unveränderter CharacterCore; echte Mesh-Kollisionen; Dummy-Renderer wird abgewiesen |
| CI | `.github/workflows/aeterna-asset-production-gates.yml` | Lokale Syntaxprüfungen; tatsächlicher GitHub-Lauf noch ausstehend |

## Verträge, Signale und Pfade

Keine neuen Gameplay-Signale und keine neuen Autoloads. WorldModel, CharacterCore, EquipmentComponent, MeleeCore und CombatFormula bleiben autoritativ. Maßgebliche tatsächliche Signaturen stehen im regenerierten `ARCHITEKTUR_INDEX.md`.

- CharacterCore-Szene: `prototype/scenes/character_core/imperathen_character.tscn`. Der Engine-Gate instanziiert diese tatsächliche Szene und benutzt ihre Bewegungsbefehle, kein paralleles Bewegungsmodell.
- Ausrüstung: bestehende `SOCKET_RIGHT_HAND`, `SOCKET_LEFT_HAND`, `SOCKET_HIP`, `SOCKET_BACK`. Die Werkzeugexporte enthalten zusätzlich den geprüften `Handle_Grip`; Zweihand-Blasebalg hat `Secondary_Grip`. Kein neu erfundener Animationskontakt löst Besitz oder Schaden aus.
- Die Fabrica besitzt vorbereitete Objekt-/Arbeitsanker; noch keine autoritative Smart-Object-Reservierung, NPC-Arbeitsabläufe oder Inventartransaktion im Spiel.
- Der Blender-/GLB-Export erhält die vorhandene Achsenkonvention; keine blinde Rotation vorhandener Rigs von +Z auf −Z.

## Aktive Befunde – nicht erneut als erledigt ausgeben

1. **Adult-Cleanup zurückgezogen:** Blender verwirft positive Gewichte bis 0,0001 und reduziert standardmäßig mehr als vier Einflüsse. Die vorhandene Tunika ist betroffen. Der neue Cleanup sperrt dies vor Export; Original-GLB unverändert. Frühere Derived-Ordner sind `REVOKED`. Keine Finger-/Twist-/Deformationsfreigabe.
2. **Adult-Materialien:** Direkter Rohimport hat 150/150 Skin-/Morph-/Clip-Ressourcenprüfungen bestanden; der unveränderte PBR-Gate scheitert jedoch mit zehn Materialbefunden. Nicht miteinander verwechseln.
3. **Grafiklauf lokal blockiert:** Unix-Sockets/X11 nicht verfügbar. Headless-Godot bestätigt Physik und Import, keine Shaderkompilierung. Tatsächliches Compatibility-Rendering soll auf GitHub unter Xvfb laufen.
4. **Visuelle Endabnahme offen:** Taberna braucht weitere individuelle Oberflächendetails. Fabrica bekommt jetzt Produktionsrevision 2 mit funktionsbezogener Ruß-/Gebrauchsveredelung; r3 bleibt als unveränderter technischer Nachweis erhalten.
5. Android/Fold7/Mali-/Adreno-, Temperatur-, Installations- und APK-Abnahme nicht erfolgt. Keine erfundenen FPS oder Laufzeitfreigaben.

## Unmittelbarer nächster Abschnitt

Agent 2 veredelt Fabrica in einer neuen Produktionsrevision. Agent 3 ergänzt den angeforderten Python-Workspace-Audit mit nachgewiesenen Grenzen und echten Gegenproben. Agent 1 entfernt nur einen legitimen Python-`pass`-Zweig durch äquivalente bedingte Bildbehandlung und aktualisiert die vorhandenen Regressionen/Hashes.

Root hält den bereits gestagten Fabrica-r3-Stand getrennt vom laufenden r4-Polish, ergänzt Dokumentation und Freigaberegister, prüft den exakten Git-Diff, sichert den isolierten Commit und führt den CI-Lauf aus. Danach folgen geprüfte ZIP-Ausgabe mit exakter Repositorystruktur, exakter Patch, Dateihashes und endgültiges Modul-Handoff. Ein vorbereiteter Workflow oder ein lokaler ZIP-Link gilt nicht als GitHub-Push-Nachweis.

## Dauerhafte Artefakte

- Projektproduktion: `https://drive.google.com/drive/folders/1GU_hg9Fda37OF58rSJ9jiJ4FQV-INRh2`
- Rendergalerie: `https://drive.google.com/drive/folders/19xmbr7XsrU794roIvENZxRjLgv0A3J_l`
- Taberna-GLB SHA256: `7eeaf093535b5b2bd783a4f50f849af3fab1328ec9b2e755aaad451d8b360376`.
- Taberna-BLEND SHA256: `2c7b266a0bd7c9a6c97892914e1b6375462881d5aca31d63c522c5054890de1f`.
- Beide hochgeladenen Produktionsdateien wurden erneut vollständig heruntergeladen und per SHA256 bestätigt. Unveränderte Atelieroriginale sind separat gesichert; private Charakterquellen bleiben getrennt.

Nach jedem weiteren abgeschlossenen Modul diesen Staffelstab mit tatsächlicher Revision, Ergebnis, offenen Befunden und nächstem konkreten Modul aktualisieren.
