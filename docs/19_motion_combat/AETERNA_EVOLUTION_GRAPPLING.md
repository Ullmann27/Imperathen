# AETERNA Evolution: Clinch-/Grappling-Befund

Stand: 30. November 2026; Arbeitszweig `feature/aeterna-evolution-p0-20261130`, Basis `bd4b711560ca798d6163f2f30682d41ebef2606a`.

## Status: im untersuchten spielbaren Stand noch nicht entwickelt

Die Arena besitzt aktuell kein synchronisiertes Zweifiguren-Grappling. Es gibt keinen gefundenen Paarcontroller, keine gemeinsame Greifphase und keinen Satz aufeinander abgestimmter Angreifer-/Opferclips. Die Prüfung rechtfertigt weder „integriert“ noch „visuell bestanden“. Nicht zugängliche historische Blobs und externe Produktionsarchive bleiben ausdrücklich unbewertet.

## Tatsächliche Laufzeitkette

- `prototype/scripts/domain/combat_actions.gd`: vorhandener Aktionskatalog; keine Clinch-/Wurfaktionen oder Paarregistrierung. Die parallel ergänzten Ellbogen sind einzelne autoritative Nahkampfaktionen.
- `prototype/scripts/domain/unarmed_combat.gd`: bestehende Fassade; keine zusätzliche Paar- oder Schadensautorität.
- `prototype/scripts/domain/melee/melee_core.gd`: vorhandene 60-Hz-Nahkampfautorität für Einzelakteure, Angriffsphasen, Abwehr, Poise und Reaktionen. Kein gemeinsamer Griffzustand.
- `prototype/scripts/world/city_training.gd`: Übung gegen den bestehenden Trainingskörper, kein zweiter gesteuerter humanoider Greifpartner.
- `prototype/scripts/world/player_action_world.gd` und `prototype/scripts/domain/melee/melee_feedback.gd`: Übergabe beziehungsweise Präsentation der vorhandenen Treffer, kein versteckter Paarcontroller.
- `docs/44_integration/AETERNA_PRODUCTION_20261129.md` dokumentiert ausdrücklich, dass `paired_finisher_controller.gd` und `motion_warper.gd` an seiner Basis fehlen.

Die Dateipfade oben wurden gegen den aktuellen Baum geprüft; die Autorität bleibt MeleeCore/CombatActions. Es wurde keine isolierte Greifdemo und keine zweite Trefferberechnung eingebaut.

## Geprüfte Zweige und Grenzen

Die gezielte historische Prüfung las pro Ref den Aktionskatalog, CharacterMotion und den CC0-Retarget-Bericht, soweit die Datei beziehungsweise ihr Blob lokal zugänglich war. `GIT_NO_LAZY_FETCH=1` verhinderte unkontrolliertes Nachladen. Der vollständige maschinenlesbare Befund mit Dateihashes, Suchtreffern und Git-Fehlermeldungen steht unter `evidence/evolution_grappling_20261130/refs.json`. Ein vorheriger breiter Objektscan wurde abgebrochen und zählt nicht als vollständiger Nachweis.

| Ref | Gelesene Zieldateien | Nicht zugängliche Zieldateien | Grappling-Namensfund |
|---|---:|---:|---|
| `origin/feat/melee-combat-core-20261126` | 1 | 2 | 0 |
| `origin/feature/chat-a-movement-combat-20261123` | 0 | 3 | 0 |
| `origin/feature/combat-weapon-tests-20261122` | 0 | 3 | 0 |
| `origin/integration/motion-combat-cc0-20261124` | 1 | 2 | 0 |
| `origin/fix/aeterna-measured-combat-targets-20261127` | 2 | 1 | 0 |
| `origin/feature/team-a-character-gameplay-20261124` | 1 | 2 | 0 |
| `origin/feature/aeterna-character-core-phase1-20261128` | 2 | 1 | 0 |
| `origin/feature/aeterna-character-equipment-phase2-20261128` | 2 | 1 | 0 |
| `origin/feature/aeterna-production-foundation-20261129` | 3 | 0 | 0 |
| `origin/feature/hoplite-operation-prima-i01` | 2 | 1 | 0 |
| `origin/integration/aeterna-final-20261128` | 3 | 0 | 0 |

Ein fehlender Suchbegriff beweist für sich allein keine fehlende Funktion; entscheidend sind zusätzlich der gelesene Laufzeitkatalog, die fehlende Paarzustandsführung und die vorhandenen Clipnamen. „bad object“ wurde als nicht zugänglich dokumentiert, nicht als Beweis einer leeren Datei oder eines nicht vorhandenen Zweigs.

## Tatsächlich vorhandene CC0-Clipnamen

Quelle: `prototype/assets/animations/hero_cc0_retarget_report.json`, 36 akzeptierte Datensätze. Die dortige technische Freigabe ist keine visuelle Grappling-Abnahme.

- `Action_dance`
- `Action_interact`
- `Action_pick_up_from_a_table`
- `Action_sit_down`
- `Action_stand_up_from_sitting`
- `Block_with_the_sword`
- `Death_fall_backwards`
- `Dodge_roll`
- `Hit_knockback`
- `Hit_to_the_chest`
- `Hit_to_the_head`
- `Idle_arms_folded_waiting`
- `Idle_crouching`
- `Idle_relaxed`
- `Idle_sitting`
- `Idle_talking`
- `Idle_with_a_sword`
- `Idle_zombie`
- `Jump_in_the_air`
- `Jump_landing`
- `Jump_take_off`
- `KinemIQ_Mannequin`
- `Move_climb_up_1_m`
- `Move_get_up_from_the_ground`
- `Punch_cross_right_2`
- `Punch_hook_right_2`
- `Punch_jab_left_2`
- `Run_jog_forwards`
- `Run_sprint`
- `Strike_zombie_scratch`
- `Sword_slash`
- `Walk_carrying`
- `Walk_crouched_forwards`
- `Walk_formal`
- `Walk_forwards`
- `Walk_zombie_forwards`

## Erforderliche nächste echte Entwicklung

Vor einer produktiven Integration werden ein geeignetes, alters- und trainingsgerechtes Animationspaar, vermessene Kontaktpunkte und eine Paarzustandsführung innerhalb der vorhandenen Nahkampfautorität benötigt. Diese muss beide Akteure räumlich ausrichten, dieselbe Phase führen, Hände an nachgewiesenen Kontaktpunkten halten, Kollision und Abbruch behandeln und Freigabe/Schaden ausschließlich an die bestehende Autorität zurückgeben. Die vorhandenen Einzelclips dürfen nicht durch Umbenennung als Clinch oder Wurf ausgegeben werden.

Keine Godot-, Android- oder visuelle Paarprüfung wurde als bestanden gemeldet. Dieser Befund bleibt ein offener P0-Qualitätspunkt.
